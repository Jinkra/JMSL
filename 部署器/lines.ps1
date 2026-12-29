# 多线路下载：官方、国内外镜像和 GitHub 加速线路一起测速，用最快的几条分段下载。由 core.ps1 和 setup-server.ps1 加载。
# 校验值只认官方给的，镜像只负责传文件：对不上就逐条换线路，官方排第一，全都不对才报错。

# 第一次下载时才编译。几个后台线程可能同时用到，排队来，免得各编译一份
function Initialize-Net {
    if ('Jmsl.Net' -as [type]) { return }
    $lock = New-Object Threading.Mutex $false, "JMSL-Net-$PID"; [void]$lock.WaitOne()
    try { if (-not ('Jmsl.Net' -as [type])) { Add-Type -TypeDefinition $NetCode; [Jmsl.Net]::Agent = 'JMSL (github.com/Jinkra/JMSL)' } } finally { $lock.ReleaseMutex(); $lock.Dispose() }
}
$NetCode = @'
using System; using System.Collections.Generic; using System.IO; using System.Net; using System.Threading;
namespace Jmsl {
    public class Line { public string Name, Url, Error; public long Total = -1; public bool Ranges, Direct; public double Speed; public int Fails; public long Bytes; public volatile bool Ready; }
    public class Net {
        const int Sample = 1048576, Block = 4194304;
        public static string Agent = "JMSL";
        public long Got, Kept, Total = -1; public volatile bool Done, Stop; public string Error, Using = "";
        readonly object gate = new object();

        static HttpWebRequest Ask(Line l, int wait) {
            var q = (HttpWebRequest)WebRequest.Create(l.Url); if (l.Direct) q.Proxy = null;
            q.UserAgent = Agent; q.Timeout = wait; q.ReadWriteTimeout = wait; q.AllowAutoRedirect = true; q.KeepAlive = false; q.ServicePoint.ConnectionLimit = 32;
            return q;
        }
        // 镜像出错时常常返回一个网页，不能当成文件
        static bool Page(HttpWebResponse a) { return (a.ContentType ?? "").StartsWith("text/html", StringComparison.OrdinalIgnoreCase); }

        // 同时向每条线路要开头 1 MB，按实际速度排好返回；连不上的不返回
        public static Line[] Probe(Line[] lines, int most) {
            var clock = System.Diagnostics.Stopwatch.StartNew(); var asks = new HttpWebRequest[lines.Length]; bool[] over = new bool[lines.Length];
            for (int i = 0; i < lines.Length; i++) {
                int n = i; Line l = lines[n];
                var t = new Thread(delegate() {
                    long got = 0; double began = clock.Elapsed.TotalSeconds;
                    try {
                        var q = asks[n] = Ask(l, most); q.AddRange(0, Sample - 1);
                        using (var a = (HttpWebResponse)q.GetResponse()) {
                            if (Page(a)) throw new Exception("返回的是网页");
                            if (a.StatusCode == HttpStatusCode.PartialContent) {
                                string r = a.Headers["Content-Range"] ?? ""; long all; int k = r.LastIndexOf('/');
                                if (k > 0 && long.TryParse(r.Substring(k + 1), out all)) { l.Total = all; l.Ranges = true; }
                            } else l.Total = a.ContentLength;
                            using (var s = a.GetResponseStream()) {
                                var buf = new byte[32768]; int c;
                                while (got < Sample && (c = s.Read(buf, 0, buf.Length)) > 0) { got += c; l.Speed = got / Math.Max(0.05, clock.Elapsed.TotalSeconds - began); if (got >= 32768) l.Ready = true; }
                                if (got > 0 && (got >= Sample || got == l.Total)) l.Ready = true;
                            }
                            q.Abort();
                        }
                    } catch (Exception e) { l.Error = e.Message; }
                    over[n] = true;
                }); t.IsBackground = true; t.Start();
            }
            // 有线路测完了就再等一小会；4 秒还没有任何线路出数据，就一直等到上限
            while (clock.ElapsedMilliseconds < most) {
                Thread.Sleep(50); bool all = true, any = false, ready = false;
                for (int i = 0; i < lines.Length; i++) { if (!over[i]) all = false; else if (lines[i].Ready) any = true; if (lines[i].Ready) ready = true; }
                if (all || (any && clock.ElapsedMilliseconds > 2000) || (ready && clock.ElapsedMilliseconds > 4000)) break;
            }
            var good = new List<Line>();
            for (int i = 0; i < lines.Length; i++) { if (lines[i].Ready) good.Add(lines[i]); if (!over[i] && asks[i] != null) try { asks[i].Abort(); } catch { } }
            good.Sort(delegate(Line a, Line b) { return b.Speed.CompareTo(a.Speed); });
            return good.ToArray();
        }

        // 后台下载到 file。lines 已按速度排好。single 为真时只用第一条、一个连接
        public void Start(Line[] lines, string file, bool single) {
            var t = new Thread(delegate() { try { if (!single && Split(lines, file)) { } else One(lines, file); } catch (Exception e) { Error = e.Message; } Done = true; });
            t.IsBackground = true; t.Start();
        }
        // 大文件切成 4 MB 一块，最快的三条线路各开两到六个连接；块失败了交给别的连接重下。
        // 第二条再慢也带上：有的线路只有开头快，后面会限速
        bool Split(Line[] lines, string file) {
            Line top = lines[0]; if (!top.Ranges || top.Total < Block * 2) return false;
            var use = new List<Line>();
            foreach (var l in lines) if (l.Ranges && l.Total == top.Total && use.Count < 3 && (use.Count < 2 || l.Speed >= top.Speed * 0.25)) use.Add(l);
            long size = top.Total; Total = size;
            Using = string.Join("、", use.ConvertAll(delegate(Line l) { return l.Name; }).ToArray());
            var todo = new Queue<long>(); for (long p = 0; p < size; p += Block) todo.Enqueue(p);
            int left = todo.Count, each = use.Count == 1 ? 6 : use.Count == 2 ? 3 : 2; string last = null; var crew = new List<Thread>();
            // 下好的块记在 .map 里，关掉再打开能接着下。整个文件最后还要核对校验值
            string map = file + ".map"; var had = new HashSet<string>();
            if (File.Exists(map) && File.Exists(file) && new FileInfo(file).Length == size) had.UnionWith(File.ReadAllLines(map));
            if (had.Contains("size " + size)) {
                var rest = new Queue<long>(); foreach (long p in todo) if (had.Contains(p.ToString())) Got += Math.Min(Block, size - p); else rest.Enqueue(p);
                todo = rest; left = rest.Count;
            } else File.WriteAllText(map, "size " + size + "\n");
            Kept = Got;
            using (var f = new FileStream(file, FileMode.OpenOrCreate, FileAccess.Write, FileShare.Read)) {
                f.SetLength(size);
                foreach (var one in use) for (int w = 0; w < each; w++) {
                    Line l = one;
                    var t = new Thread(delegate() {
                        while (!Stop) {
                            long at;
                            lock (gate) { if (left == 0 || l.Fails >= 4) return; if (todo.Count == 0) at = -1; else at = todo.Dequeue(); }
                            if (at < 0) { Thread.Sleep(100); continue; }
                            long mine = 0, len = Math.Min(Block, size - at);
                            try {
                                var q = Ask(l, 15000); q.AddRange(at, at + len - 1); var clock = System.Diagnostics.Stopwatch.StartNew();
                                try {
                                    using (var a = (HttpWebResponse)q.GetResponse()) {
                                        if (a.StatusCode != HttpStatusCode.PartialContent || Page(a)) throw new Exception("线路不再支持分段");
                                        using (var s = a.GetResponseStream()) {
                                            var buf = new byte[65536]; int c;
                                            while (mine < len && (c = s.Read(buf, 0, (int)Math.Min(buf.Length, len - mine))) > 0) {
                                                if (Stop) return;
                                                lock (gate) { f.Position = at + mine; f.Write(buf, 0, c); Got += c; l.Bytes += c; }
                                                mine += c;
                                                if (clock.Elapsed.TotalSeconds > 12 && mine / clock.Elapsed.TotalSeconds < 8192) throw new Exception("线路太慢");
                                                // 只剩最后几块时，慢线路让给快的，免得都等它
                                                if (clock.Elapsed.TotalSeconds > 6 && (len - mine) / (mine / clock.Elapsed.TotalSeconds) > 8) lock (gate) {
                                                    if (todo.Count == 0) foreach (var o in use) if (o != l && o.Fails < 4 && o.Bytes > l.Bytes * 2) { l.Fails = 9; throw new Exception("让给更快的线路"); }
                                                }
                                            }
                                        }
                                        if (mine != len) throw new Exception("连接中断");
                                    }
                                } finally { q.Abort(); }
                                lock (gate) { f.Flush(); File.AppendAllText(map, at + "\n"); left--; l.Fails = 0; }
                            } catch (Exception e) { lock (gate) { Got -= mine; todo.Enqueue(at); l.Fails++; last = l.Name + "：" + e.Message; } Thread.Sleep(300); }
                        }
                    }); t.IsBackground = true; crew.Add(t); t.Start();
                }
                foreach (var t in crew) t.Join();
            }
            if (Stop) throw new Exception("已取消");
            if (left > 0) { Got = 0; Kept = 0; return false; }
            File.Delete(map);
            return true;
        }
        // 小文件或不支持分段的线路：一条一条试
        void One(Line[] lines, string file) {
            string last = "没有能用的线路"; Kept = 0; File.Delete(file + ".map");
            foreach (var l in lines) {
                if (Stop) throw new Exception("已取消");
                Using = l.Name; Got = 0;
                try {
                    var q = Ask(l, 20000);
                    try {
                        using (var a = (HttpWebResponse)q.GetResponse()) {
                            if (Page(a)) throw new Exception("返回的是网页");
                            Total = a.ContentLength;
                            using (var s = a.GetResponseStream()) using (var f = File.Create(file)) { var buf = new byte[65536]; int c; while ((c = s.Read(buf, 0, buf.Length)) > 0) { if (Stop) throw new Exception("已取消"); f.Write(buf, 0, c); Got += c; } }
                            if (Total > 0 && Got != Total) throw new Exception("连接中断");
                        }
                    } finally { q.Abort(); }
                    return;
                } catch (Exception e) { last = l.Name + "：" + e.Message; }
            }
            throw new Exception(last);
        }
    }
}
'@

# ---------- 每种文件有哪些线路 ----------
# GitHub 加速：前面加上中转地址。失效的会在测速时自动落选，要增减改这里
$GitHubRelays = [ordered]@{ 'gh-proxy 加速' = 'https://gh-proxy.com/'; 'ghproxy.net 加速' = 'https://ghproxy.net/'; 'ddlc 加速' = 'https://gh.ddlc.top/' }
function New-Line([string]$name, [string]$url) { Initialize-Net; $l = New-Object Jmsl.Line; $l.Name = $name; $l.Url = $url; $l }
# 由官方地址推出所有线路，官方排第一
function Get-Lines([string]$url, [string[]]$more) {
    $site = switch -Regex ($url) { '^https://github\.com/' { 'GitHub' } 'papermc\.io/' { 'PaperMC' } 'purpurmc\.org/' { 'PurpurMC' } 'geysermc\.org/' { 'GeyserMC' } 'mojang\.com/' { 'Mojang' } 'enterprisedb\.com/' { 'EnterpriseDB' } default { ([uri]$url).Host } }
    New-Line "$site 官方" $url
    if ($url -match '^https://github\.com/') { foreach ($k in $GitHubRelays.Keys) { New-Line $k ($GitHubRelays[$k] + $url) } }
    # 清华和南大的 Adoptium 镜像，只留每个大版本的最新一版
    if ($url -match '^https://github\.com/adoptium/temurin(\d+)-binaries/.+/(OpenJDK\d+U-(jre|jdk)_x64_windows_[\w.]+)$') {
        $path = "$($Matches[1])/$($Matches[3])/x64/windows/$($Matches[2])"
        New-Line '清华镜像' "https://mirrors.tuna.tsinghua.edu.cn/Adoptium/$path"; New-Line '南大镜像' "https://mirror.nju.edu.cn/adoptium/$path"
    }
    if ($url -match '/(paper|velocity)-(\d+(?:\.\d+)+)-(\d+)\.jar$') { New-Line 'FastMirror' "https://download.fastmirror.net/download/$(@{ paper = 'Paper'; velocity = 'Velocity' }[$Matches[1]])/$($Matches[2])/build$($Matches[3])" }
    # FastMirror 每个 Purpur 版本只留最后一版，不是同一版时大小或校验值会对不上
    if ($url -match '^https://api\.purpurmc\.org/v2/purpur/([\d.]+)/\d+/download$') { New-Line 'FastMirror' "https://download.fastmirror.net/download/Purpur/$($Matches[1])/buildlatest" }
    if ($url -match '^https://piston-data\.mojang\.com/(.+)$') { New-Line 'BMCLAPI' "https://bmclapi2.bangbang93.com/$($Matches[1])" }
    foreach ($m in $more) { $n, $u = $m -split '\|', 2; New-Line $n $u }
}

# ---------- 下载 ----------
function Test-Hash([string]$file, [string]$hash) { $kind = @{ 32 = 'MD5'; 40 = 'SHA1'; 64 = 'SHA256' }[$hash.Length]; $kind -and (Get-FileHash -LiteralPath $file -Algorithm $kind).Hash -eq $hash }
# $check 收到下载好的文件，返回 $true 才算数；$show 收到一行进度文字；$stop 返回 $true 就取消
function Get-Fast($lines, [string]$out, [scriptblock]$check, [scriptblock]$show, [scriptblock]$stop) {
    $lines = @($lines); $part = "$out.part"; $why = ''
    # 第一轮用最快的几条一起下；没通过校验就从官方开始逐条单独下
    # 系统代理偶尔会整个断掉，所以隔一轮不走代理、直接连
    foreach ($round in 1..4) {
        if ($stop -and (& $stop)) { throw '已取消' }
        & $show "正在测 $($lines.Count) 条线路的速度"
        foreach ($l in $lines) { $l.Ready = $false; $l.Direct = $round % 2 -eq 0; $l.Speed = 0; $l.Fails = 0; $l.Bytes = 0; $l.Error = $null }
        $good = @([Jmsl.Net]::Probe($lines, 12000))
        if (-not $good) { $why = "$($lines.Count) 条线路都连不上，请检查网络（$($lines[0].Name)：$(if ($lines[0].Error) { $lines[0].Error } else { '没有回应' })）"; if ($round -lt 4) { Start-Sleep -Seconds (2 * $round) }; continue }
        # 官方说的大小最准，大小不一样的镜像不是同一个文件
        if ($lines[0].Ready -and $lines[0].Total -gt 0) { $good = @($good | Where-Object { $_.Total -le 0 -or $_.Total -eq $lines[0].Total }) }
        $bad = $false
        $sets = @(, $good) + @($lines | Where-Object { $_.Ready } | ForEach-Object { , @($_) })
        for ($i = 0; $i -lt $sets.Count; $i++) {
            # 只有一条线路而且第一次就用了它，不用再试一遍
            if ($i -and (-not $bad -or $good.Count -eq 1)) { break }
            $job = New-Object Jmsl.Net; $clock = [Diagnostics.Stopwatch]::StartNew(); $job.Start([Jmsl.Line[]]$sets[$i], $part, [bool]$i)
            while (-not $job.Done) {
                Start-Sleep -Milliseconds 200
                if ($stop -and (& $stop)) { $job.Stop = $true }
                $speed = [Math]::Max(0, $job.Got - $job.Kept) / [Math]::Max(0.5, $clock.Elapsed.TotalSeconds)
                & $show ('{0:0.0}{1} MB，{2}，{3}' -f ($job.Got / 1MB), $(if ($job.Total -gt 0) { ' / {0:0.0}' -f ($job.Total / 1MB) }), $(if ($speed -ge 1MB) { '{0:0.0} MB/s' -f ($speed / 1MB) } else { '{0:0} KB/s' -f ($speed / 1KB) }), $job.Using)
            }
            if ($stop -and (& $stop)) { throw '已取消' }
            if ($job.Error) { $why = $job.Error; if ($i) { continue } else { break } }
            if (& $check $part) { Move-Item -LiteralPath $part $out -Force; return $job.Using }
            $bad = $true; $why = "$($job.Using) 给的文件和官方校验值对不上，没有使用"
        }
        # 每条线路都单独试过还是不对，再来一轮也一样
        if ($bad) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue; throw $why }
        Start-Sleep -Seconds 1
    }
    throw $why
}
