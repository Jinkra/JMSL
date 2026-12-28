# 自动优化：按 CPU 单核速度、内存和实际压力，决定每个子服的内存、视距和进程优先级。由 core.ps1 加载。
# 哪些子服由部署器自动管，记在 deploy\tuning.json。一键部署的新子服默认自动；以前就有的保持原样，直到用户点“改为自动”。

if (-not ('Slatt.Bench' -as [type])) {
    Add-Type -Namespace Slatt -Name Bench -MemberDefinition @'
// 单核速度：整数运算加随机读 8 MB 内存，和游戏主线程的负载类似。返回每秒多少百万步，取几次里最好的
public static double Run() {
    int[] t = new int[1 << 21]; for (int i = 0; i < t.Length; i++) t[i] = i * 1103515245 + 12345;
    double best = 0;
    for (int k = 0; k < 6; k++) {
        var w = System.Diagnostics.Stopwatch.StartNew(); long n = 0; int x = k + 1;
        while (w.ElapsedMilliseconds < 60) { for (int i = 0; i < 20000; i++) { x ^= t[(x & 0x7fffffff) % t.Length]; x = x * 31 + (x >> 7); } n += 20000; }
        double v = n / w.Elapsed.TotalMilliseconds / 1000; if (v > best) best = v; if (x == 42) best += 1e-9;
    }
    return best;
}
'@
}
# 两个后台线程都会改这份文件，要排队
function Edit-Tuning([scriptblock]$change) {
    $f = Join-Path $Here 'tuning.json'; [Threading.Monitor]::Enter($Sync.SyncRoot)
    try {
        $t = @{ Auto = @(); Elastic = @(); Cpu = 0.0; CpuName = ''; Peaks = @{} }
        if (Test-Path -LiteralPath $f) {
            try { $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json; $t.Auto = @($j.Auto | Where-Object { $_ }); $t.Elastic = @($j.Elastic | Where-Object { $_ }); $t.Cpu = [double]$j.Cpu; $t.CpuName = [string]$j.CpuName; foreach ($p in $j.Peaks.PSObject.Properties) { $t.Peaks[$p.Name] = @{ Count = [int]$p.Value.Count; Day = [string]$p.Value.Day } } } catch {}
        }
        if ($change) { & $change $t; [IO.File]::WriteAllText($f, ($t | ConvertTo-Json -Depth 4), $NoBom) }
        $t
    } finally { [Threading.Monitor]::Exit($Sync.SyncRoot) }
}
function Test-Auto([string]$id) { (Edit-Tuning).Auto -contains $id }
function Get-CpuName { try { (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0').ProcessorNameString.Trim() } catch { '' } }
# 按单核速度分三档。参照：Ryzen 9 8940HX 约 186，两三 GHz 的云服务器大致在 80 到 120
$Strong = 140; $Medium = 85
# 换了 CPU（搬到别的机器）会重新测
function Get-Machine {
    $t = Edit-Tuning; $name = Get-CpuName
    if (-not $t.Cpu -or $t.CpuName -ne $name) { $speed = [Slatt.Bench]::Run(); $t = Edit-Tuning { param($t) $t.Cpu = [Math]::Round($speed, 2); $t.CpuName = $name } }
    [pscustomobject]@{ Name = $name; Speed = $t.Cpu; Cores = [Environment]::ProcessorCount; Grade = $(if ($t.Cpu -ge $Strong) { 3 } elseif ($t.Cpu -ge $Medium) { 2 } else { 1 }) }
}

# 插件 JinkraTune 的文件夹。以前装的旧版叫 SlattTune，没换掉之前接着用
function Get-TuneDir([string]$dir) {
    $p = Join-Path $dir 'plugins'
    Join-Path $p $(if ((Test-Path -LiteralPath "$p\SlattTune.jar") -and -not (Test-Path -LiteralPath "$p\JinkraTune.jar")) { 'SlattTune' } else { 'JinkraTune' })
}
# 它每 10 秒写一次的运行情况，太旧的不算
function Get-Tune([string]$dir) {
    $f = Join-Path (Get-TuneDir $dir) 'status.json'
    if (-not (Test-Path -LiteralPath $f) -or ((Get-Date) - (Get-Item -LiteralPath $f).LastWriteTime).TotalSeconds -gt 40) { return }
    try { [IO.File]::ReadAllText($f) | ConvertFrom-Json } catch {}
}

# ---------- 内存 ----------
# 先扣掉系统、数据库、代理和手动设置的子服，剩下的按各子服的负担分。每个子服堆外还要约 12% 加半 GB
# $items：Id、Weight 负担、Need 实际要用的（GB）。返回 Id -> GB
function Split-Memory([double]$budget, $items) {
    $r = @{}; if (-not $items) { return $r }
    $room = ($budget - 0.5 * @($items).Count) / 1.12; $most = if (@($items).Count -eq 1) { 16.0 } else { 12.0 }
    foreach ($i in $items) { $r[$i.Id] = [Math]::Min($most, [Math]::Max(2.0, [Math]::Ceiling([double]$i.Need * 2) / 2)) }
    $left = $room - ($r.Values | Measure-Object -Sum).Sum
    if ($left -lt 0) { # 不够分，按比例缩，最少 1 GB
        $k = $room / ($r.Values | Measure-Object -Sum).Sum; foreach ($i in $items) { $r[$i.Id] = [Math]::Max(1.0, [Math]::Floor($r[$i.Id] * $k * 2) / 2) }; return $r
    }
    # 每次给“分到的和负担相比最少”的那个加半 GB
    while ($left -ge 0.5) {
        $next = $items | Where-Object { $r[$_.Id] + 0.5 -le $most } | Sort-Object { $r[$_.Id] / $_.Weight } | Select-Object -First 1
        if (-not $next) { break }
        $r[$next.Id] += 0.5; $left -= 0.5
    }
    $r
}
function Get-MemoryPlan {
    $t = Edit-Tuning; $all = @(Get-Services | Where-Object Kind -ne 'console'); $h = Get-HostInfo; $ports = Get-Listeners; $ours = 0.0
    foreach ($s in $all) { if ($ports.ContainsKey($s.Port) -and -not $s.Blocked) { $p = Get-Proc $ports[$s.Port]; if ($p) { $ours += [double]$p.WorkingSet64 } } }
    $total = $h.MemTotal / 1GB
    $slack = [Math]::Max(2.0, $total * 0.1) * 0.5 + 0.3; $budget = $total - 2.5 - $(if (Get-Database) { 0.8 } else { 0 }) - $slack; $free = ($h.MemTotal - $h.MemUsed + $ours) / 1GB - $slack
    $items = @(); foreach ($s in $all) {
        # 动态内存的子服运行中自己伸缩，这里只扣掉最低值
        if ($s.Kind -eq 'backend' -and $t.Elastic -contains $s.Id) { $x = (Get-Floor ($s.Id -eq $all[0].Id) 16) + 1; $budget -= $x; $free -= $x; continue }
        if ($t.Auto -notcontains $s.Id) { $x = (Get-RunMemory $s.Dir) * 1.12 + 0.5; $budget -= $x; $free -= $x; continue }
        if ($s.Kind -eq 'proxy') { continue }
        $plugins = @(Get-ChildItem -LiteralPath (Join-Path $s.Dir 'plugins') -Filter *.jar -File -ErrorAction SilentlyContinue).Count
        $tune = Get-Tune $s.Dir; $peak = if ($t.Peaks[$s.Id]) { $t.Peaks[$s.Id].Count } else { 0 }
        $items += [pscustomobject]@{ Id = $s.Id; Weight = 1.0 + [Math]::Min(40, $plugins) / 20 + $peak / 15; Need = $(if ($tune) { $tune.live / 1GB * 2 } else { 0.0 }) }
    }
    $plan = @{}
    if ($t.Auto -contains 'proxy') { $plan['proxy'] = if ($total -ge 12) { 1.5 } else { 1.0 }; $x = $plan['proxy'] * 1.12 + 0.5; $budget -= $x; $free -= $x }
    # 机器上还开着别的程序时，只用现在空着的部分。但不因为一时紧张就把子服压到 2 GB 以下，那样根本跑不动
    $budget = [Math]::Min($budget, [Math]::Max($free, $items.Count * 2.75)); $script:Short = $items.Count -and [Math]::Min($budget, $free) -lt $items.Count * 2.74
    $split = Split-Memory $budget $items; foreach ($k in $split.Keys) { $plan[$k] = $split[$k] }
    $plan
}
# 启动前调用：自动管理的子服重新算一次内存。相差不到 1 GB 就不改，免得每次都变
function Update-AutoMemory($services) {
    $plan = Get-MemoryPlan; $w = Read-Waiting; $ports = Get-Listeners
    foreach ($s in $services | Where-Object { $plan.ContainsKey($_.Id) -and -not $ports.ContainsKey($_.Port) }) {
        $now = Get-RunMemory $s.Dir; $to = $plan[$s.Id]
        if ($now -and ([Math]::Abs($to - $now) -ge 1 -or $to -lt $now)) { $w[$s.Id] = $to; Write-Log "$($s.Name)的内存自动调整为 $to GB（原来 $now GB）" }
    }
    Save-Waiting $w
    if ($script:Short) { Write-Log '内存不够同时开这么多子服' 'error'; Send-Toast '这台机器的内存不够同时开这么多子服，可能会卡。请关掉别的程序，或少开几个子服' $true }
}

# ---------- 子服配置 ----------
# 按路径改 YAML 里的一项，没有就补上，别的内容不动。只支持两个空格一级的普通写法
function Set-Yaml([string]$text, [string]$path, [string]$value) {
    $lines = New-Object Collections.Generic.List[string]; if ($text) { $lines.AddRange([string[]]($text.TrimEnd("`r", "`n") -split "`r?`n")) }
    $keys = $path.Split('/'); $from = 0; $to = $lines.Count
    for ($d = 0; $d -lt $keys.Count; $d++) {
        $pad = '  ' * $d; $at = -1; $last = $d -eq $keys.Count - 1
        for ($i = $from; $i -lt $to; $i++) { if ($lines[$i] -match "^$pad$([regex]::Escape($keys[$d])):") { $at = $i; break } }
        $line = "$pad$($keys[$d]):" + $(if ($last) { " $value" })
        if ($at -lt 0) { $at = if ($d) { $from } else { $lines.Count }; $lines.Insert($at, $line); $to = $at + 1 }
        elseif ($last) { $lines[$at] = $line }
        else {
            if ($lines[$at] -match '\{\s*\}\s*$') { $lines[$at] = $line }
            $end = $at + 1; while ($end -lt $lines.Count -and $lines[$end] -match "^($pad  |\s*$|\s*#)") { $end++ }; $to = $end
        }
        $from = $at + 1
    }
    ($lines -join "`n") + "`n"
}
# 推荐的视距和模拟距离。CPU 越慢、子服越多，给得越低；卡的时候 JinkraTune 还会往下降
function Get-Distances([int]$grade, [int]$cores, [int]$count, [bool]$main) {
    if ($cores -lt $count * 2 + 2) { $grade-- }
    $v = @(6, 6, 8, 10)[[Math]::Max(0, $grade)]; $s = @(4, 4, 6, 8)[[Math]::Max(0, $grade)]
    # 大厅里的人大多站着聊天，不用模拟很远的地方
    if ($main) { $s = 4 }
    @{ View = $v; Simulation = $s }
}
# 只选不影响玩法的项目。来自 github.com/YouHaveTrouble/minecraft-optimization
function Optimize-Backend($svc, [int]$count, [bool]$main) {
    $m = Get-Machine; $d = Get-Distances $m.Grade $m.Cores $count $main; $p = Get-Props $svc.Dir
    # 用户自己调低过的不往上抬
    foreach ($k in 'View', 'Simulation') { $have = 0; if ([int]::TryParse($p["$($k.ToLower())-distance"], [ref]$have) -and $have -gt 0) { $d[$k] = [Math]::Min($have, $d[$k]) } }
    [void](Set-Props $svc.Dir ([ordered]@{ 'view-distance' = $d.View; 'simulation-distance' = $d.Simulation; 'network-compression-threshold' = '-1' }))
    $core = if ($svc.Core) { $svc.Core } else { Get-Core $svc.Dir }
    if ($core.Number -ge [version]'1.19') {
        $f = Join-Path $svc.Dir 'config\paper-world-defaults.yml'; $t = if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f) } else { '' }
        foreach ($i in @('chunks/max-auto-save-chunks-per-tick', '8'), @('chunks/prevent-moving-into-unloaded-chunks', 'true'), @('environment/optimize-explosions', 'true')) { $t = Set-Yaml $t $i[0] $i[1] }
        Save-Text $f $t
    }
    $jar = Join-Path $Source 'JinkraTune.jar'; $own = Get-TuneDir $svc.Dir
    if ((Test-Path -LiteralPath $jar) -and -not (Test-Path -LiteralPath "$own.jar") -and $core.Number -ge [version]'1.18.2') { Install-Plugin $jar $svc.Dir }
    Remove-Item -LiteralPath (Join-Path $own 'off') -ErrorAction SilentlyContinue
    $d
}
# 界面上的“改为自动”“改为手动”
function Set-Auto([string]$id, [bool]$on) {
    $svc = Get-One $id
    [void](Edit-Tuning { param($t) $t.Auto = @(@($t.Auto | Where-Object { $_ -ne $id }) + @(if ($on) { $id })) })
    if ($svc.Kind -eq 'backend') {
        if ($on) { $list = @(Get-Backends); $d = Optimize-Backend $svc $list.Count ($list[0].Id -eq $id) }
        else { $dir = Get-TuneDir $svc.Dir; [void](New-Item -ItemType Directory $dir -Force); [IO.File]::WriteAllText((Join-Path $dir 'off'), '') }
    }
    Write-Log "$($svc.Name)改为$(if ($on) { '自动' } else { '手动' })优化"
    if (-not $on) { $w = Read-Waiting; $w.Remove($id); Save-Waiting $w; return "$($svc.Name)以后不再自动调整" }
    $gb = (Get-MemoryPlan)[$id]; $w = Read-Waiting; if ($gb -and $gb -ne (Get-RunMemory $svc.Dir)) { $w[$id] = $gb } else { $w.Remove($id) }; Save-Waiting $w
    if (-not (Test-Port $svc.Port) -and -not (Find-Window $svc)) { Update-RunMemory $svc }
    "$($svc.Name)改为自动：$(if ($gb) { "$gb GB" } else { '动态内存' })$(if ($d) { "，视距 $($d.View)，模拟距离 $($d.Simulation)" })$(if (Test-Port $svc.Port) { '，重启后生效' })"
}

# ---------- 按压力调整 ----------
# 代理和大厅总是“高于正常”。别的子服正在卡，或人数不少于大厅，也提上去；整机 CPU 吃紧时，没人的子服让路
$script:Want = @{}
function Get-WantedPriority($s, $main, [double]$cpu) {
    if ($s.Id -in $main.Id, 'proxy') { return 'AboveNormal' }
    if ($s.Online -gt 0 -and (($s.Tune -and $s.Tune.mspt -ge 45) -or $s.Online -ge $main.Online)) { return 'AboveNormal' }
    if ($s.Online -eq 0 -and $cpu -ge 0.8) { return 'BelowNormal' }
    'Normal'
}
function Update-Priority($services, [double]$cpu) {
    $main = $services | Where-Object Kind -eq 'backend' | Select-Object -First 1; $rank = @{ BelowNormal = 0; Normal = 1; AboveNormal = 2 }
    foreach ($s in $services | Where-Object { $_.Proc -and $_.Kind -ne 'console' }) {
        try {
            $want = Get-WantedPriority $s $main $cpu; $now = [string]$s.Proc.PriorityClass; $s.Priority = $now
            if ($now -eq $want) { $script:Want.Remove($s.Id); continue }
            # 提高立刻生效；降低要连续几次都这么判断才做，免得来回跳
            $n = if ($script:Want[$s.Id] -and $script:Want[$s.Id].To -eq $want) { $script:Want[$s.Id].Count + 1 } else { 1 }; $script:Want[$s.Id] = @{ To = $want; Count = $n }
            if (($rank.ContainsKey($now) -and $rank[$want] -gt $rank[$now]) -or $n -ge 5) { $s.Proc.PriorityClass = $want; $s.Priority = $want; $script:Want.Remove($s.Id) }
        } catch {}
    }
    # 记下每个子服最近一周的在线高峰，分内存时用
    $day = Get-Date -Format 'yyyy-MM-dd'
    foreach ($s in $services | Where-Object { $_.Kind -eq 'backend' -and $_.Online -gt 0 }) {
        if (-not $script:Peaks) { $script:Peaks = (Edit-Tuning).Peaks }
        $p = $script:Peaks[$s.Id]
        if (-not $p -or $s.Online -gt $p.Count -or [DateTime]$p.Day -lt (Get-Date).AddDays(-7)) { $id = $s.Id; $n = $s.Online; $script:Peaks[$id] = @{ Count = $n; Day = $day }; [void](Edit-Tuning { param($t) $t.Peaks[$id] = @{ Count = $n; Day = $day } }) }
    }
}
