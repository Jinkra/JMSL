# 部署器的核心：读取状态、启动、关闭、导出数据库。不涉及界面。
# 由 launcher.ps1 在两个后台线程里各加载一份，和界面只通过 $Sync 交换数据。
# 加载前要先有三个变量：$Root 开服包目录，$Here 开服包里的 deploy 目录，$Sync 共享数据。
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Gbk = [Text.Encoding]::GetEncoding(936)
$Latin1 = [Text.Encoding]::GetEncoding(28591)
$NoBom = New-Object Text.UTF8Encoding $false

# ---------- 自动识别 ----------
# 规则和网页控制台的 Layout.java 一致：
# 代理是开服目录或下一级里有 velocity.toml 的文件夹。子服是代理里登记的本机地址，先按同名文件夹、再按端口找目录；
# 加上 servers 里还没登记的文件夹。没有代理时，开服目录本身或下一级里有 server.properties 的都算。名叫 lobby 的是大厅，排第一。
$Names = @{ lobby = '大厅'; hub = '大厅'; survival = '生存服'; creative = '创造服'; build = '建筑服'; resource = '资源服'; skyblock = '空岛服'; minigames = '小游戏服'; bingo = 'Bingo'; iwmc = 'IWMC'; games = '小游戏服'; pvp = 'PVP 服'; test = '测试服' }
function Get-ProxyDir {
    if (Test-Path -LiteralPath (Join-Path $Root 'velocity.toml')) { return $Root }
    Get-ChildItem -LiteralPath $Root -Directory | Sort-Object Name | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'velocity.toml') } | Select-Object -First 1 -ExpandProperty FullName
}
function Get-Toml([string]$proxy) { if ($proxy) { [IO.File]::ReadAllText((Join-Path $proxy 'velocity.toml')) } else { '' } }
function Get-ProxyPort([string]$toml) { if ($toml -match '(?m)^bind\s*=\s*"[^"]*:(\d+)"') { [int]$Matches[1] } else { 25565 } }
function Get-TomlServers([string]$toml) {
    $r = @{ Local = [ordered]@{}; All = @(); Try = @() }
    if ($toml -notmatch '(?ms)^[ \t]*\[servers\][ \t]*(?:#[^\r\n]*)?\r?$(.*?)(?=^[ \t]*\[|\z)') { return $r }
    $body = $Matches[1]
    foreach ($m in [regex]::Matches($body, '(?m)^[ \t]*(?:"([^"\r\n]+)"|''([^''\r\n]+)''|([\w-]+))[ \t]*=[ \t]*["'']([^"''\r\n]*):(\d+)["'']')) {
        $n = $m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value; $r.All += $n
        if ($m.Groups[4].Value -match '^(127\..*|localhost|0\.0\.0\.0|\[?::1\]?)$') { $r.Local[$n] = [int]$m.Groups[5].Value }
    }
    if ($body -match '(?ms)^[ \t]*try[ \t]*=[ \t]*\[(.*?)\]') { $r.Try = @([regex]::Matches($Matches[1], '["'']([^"'']+)["'']') | ForEach-Object { $_.Groups[1].Value }) }
    $r
}
function Get-GameDirs([string]$dir) {
    if (Test-Path -LiteralPath $dir) { Get-ChildItem -LiteralPath $dir -Directory | Sort-Object Name | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'server.properties') } | ForEach-Object FullName }
}
function Get-ServerPort([string]$dir) { $p = "$((Get-Props $dir)['server-port'])".Trim(); if ($p -match '^\d{1,5}$') { [int]$p } else { 25565 } }
function Get-Backends {
    $proxy = Get-ProxyDir; $toml = Get-TomlServers (Get-Toml $proxy)
    $inside = @(Get-GameDirs (Join-Path $Root 'servers')); $found = @($inside)
    if (Test-Path -LiteralPath (Join-Path $Root 'server.properties')) { $found += $Root }
    $found += @(Get-GameDirs $Root | Where-Object { $_ -ne $proxy })
    $dirs = [ordered]@{}
    foreach ($n in $toml.Local.Keys) {
        $hit = @($found | Where-Object { (Split-Path $_ -Leaf) -eq $n }) + @($found | Where-Object { (Get-ServerPort $_) -eq $toml.Local[$n] }) | Where-Object { @($dirs.Values) -notcontains $_ } | Select-Object -First 1
        if ($hit -and $n -ne 'proxy') { $dirs[$n] = $hit }
    }
    $joined = @($dirs.Keys)
    foreach ($d in $(if ($proxy) { $inside } else { $found })) {
        $n = if ($d -eq $Root) { 'server' } else { Split-Path $d -Leaf }
        if (@($dirs.Values) -notcontains $d -and -not $dirs.Contains($n) -and $n -notin 'proxy', 'console') { $dirs[$n] = $d }
    }
    $main = @((Get-ConsoleConfig 'server' ''), 'lobby', 'hub') + $toml.Try | ForEach-Object { $w = $_; $dirs.Keys | Where-Object { $_ -eq $w } } | Select-Object -First 1
    $ports = @{}; $used = @{}
    foreach ($n in @($main | Where-Object { $_ }) + @($dirs.Keys | Where-Object { $_ -ne $main })) {
        $d = $dirs[$n]; $port = Get-ServerPort $d; $folder = Split-Path $d -Leaf
        $name = if ($n -eq 'server' -and $d -eq $Root) { '服务器' } elseif ($Names[$n]) { $Names[$n] } elseif ($folder -match '^[\x00-\x7f]+$') { $n } else { $folder }
        if ($used[$name]) { $name += "（$n）" }; $used[$name] = $true
        $twin = $ports[$port]; if (-not $twin) { $ports[$port] = $name }
        $in = $joined -contains $n; $wanted = $toml.Local[$n]
        $problem = if ($twin) { "端口 $port 和${twin}重复" } elseif ($wanted -and $wanted -ne $port) { "代理里写的端口是 $wanted，它自己是 $port，玩家进不去" } elseif ($proxy -and -not $in) { '还没有部署到代理，玩家进不去' } else { '' }
        [pscustomobject]@{ Id = $n; Name = $name; Dir = $d; Port = $port; Joined = $in; Problem = $problem; Blocked = [bool]$twin }
    }
}
# servers 里放了核心但还没部署过的文件夹
function Get-Fresh {
    $d = Join-Path $Root 'servers'
    if (Test-Path -LiteralPath $d) { Get-ChildItem -LiteralPath $d -Directory | Sort-Object Name | Where-Object { -not (Test-Path -LiteralPath (Join-Path $_.FullName 'server.properties')) -and (Get-ChildItem -LiteralPath $_.FullName -Filter *.jar -File | Select-Object -First 1) } | ForEach-Object FullName }
}

function Get-ConsoleConfig([string]$key, [string]$default) {
    $f = Join-Path $Root 'console\config.properties'
    if (Test-Path -LiteralPath $f) { foreach ($l in [IO.File]::ReadAllLines($f)) { if ($l -match ('^\s*' + [regex]::Escape($key) + '\s*=\s*(.*?)\s*$')) { return $Matches[1] } } }
    $default
}

# 按启动顺序排列：子服、代理、远程控制面板。数据库是系统服务，单独处理
function Get-Services {
    foreach ($b in Get-Backends) { [pscustomobject]@{ Id = $b.Id; Name = $b.Name; Kind = 'backend'; Port = $b.Port; Dir = $b.Dir; Joined = $b.Joined; Problem = $b.Problem; Blocked = $b.Blocked } }
    $proxy = Get-ProxyDir
    if ($proxy) { [pscustomobject]@{ Id = 'proxy'; Name = '代理'; Kind = 'proxy'; Port = Get-ProxyPort (Get-Toml $proxy); Dir = $proxy; Joined = $true; Problem = ''; Blocked = $false } }
    if (Test-Path -LiteralPath (Join-Path $Root 'console\console.jar')) {
        $port = 8768; [void][int]::TryParse((Get-ConsoleConfig 'port' '8768'), [ref]$port)
        [pscustomobject]@{ Id = 'console'; Name = '远程控制面板'; Kind = 'console'; Port = $port; Dir = Join-Path $Root 'console'; Joined = $true; Problem = ''; Blocked = $false }
    }
}
function Get-One([string]$id) { Get-Services | Where-Object Id -eq $id | Select-Object -First 1 }

# LuckPerms 用的数据库。只管本机的 PostgreSQL，没有用到时返回空
function Get-Yaml([string]$text, [string]$key) { if ($text -match "(?m)^[ \t]*${key}:[ \t]*(?:'([^'\r\n]*)'|`"([^`"\r\n]*)`"|([^\s#]*))") { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { '' } }
function Get-Database {
    foreach ($b in Get-Backends) {
        $f = Join-Path $b.Dir 'plugins\LuckPerms\config.yml'
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $t = [IO.File]::ReadAllText($f); $a = Get-Yaml $t 'address'; $port = 5432
        if ($a -match '^(.*):(\d+)$') { $a = $Matches[1]; $port = [int]$Matches[2] }
        if ((Get-Yaml $t 'storage-method') -ne 'postgresql' -or $a -notmatch '^(127\..*|localhost|::1)$') { return }
        $secret = Join-Path $Here '.db-password'
        return [pscustomobject]@{ Port = $port; Name = Get-Yaml $t 'database'; User = Get-Yaml $t 'username'; Password = $(if (Test-Path -LiteralPath $secret) { [IO.File]::ReadAllText($secret).Trim() } else { Get-Yaml $t 'password' }) }
    }
}

# 启动脚本：run.bat、start.bat，或唯一一个带 -jar 的 .bat
function Get-StartBat([string]$dir) {
    foreach ($n in 'run.bat', 'start.bat') { $f = Join-Path $dir $n; if (Test-Path -LiteralPath $f) { return $f } }
    $all = @(Get-ChildItem -LiteralPath $dir -Filter *.bat -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'start-all.bat' -and [IO.File]::ReadAllText($_.FullName, $Latin1) -match '-jar\s' })
    if ($all.Count -eq 1) { $all[0].FullName }
}
# 认不认部署器留的标记文件（.panel-stop 关闭后不再重启）
function Test-Marked([string]$bat) { [IO.File]::ReadAllText($bat, $Latin1).Contains('.panel-stop') }

# ---------- 记录 ----------
function Write-Log([string]$text, [string]$level = 'info') {
    [void]$Sync.Log.Add([pscustomobject]@{ Time = Get-Date; Text = $text; Level = $level })
    try { [IO.File]::AppendAllText((Join-Path $Here 'launcher.log'), ('[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $text) + "`r`n", (New-Object Text.UTF8Encoding $true)) } catch {}
}
function Send-Toast([string]$text, [bool]$bad = $false) { $Sync.Toasts.Enqueue([pscustomobject]@{ Text = $text; Bad = $bad }) }

# ---------- 在线人数（Minecraft 服务器列表协议） ----------
function ConvertTo-VarInt([int]$v) {
    $b = New-Object Collections.Generic.List[byte]
    do { $t = $v -band 0x7F; $v = $v -shr 7; if ($v -ne 0) { $t = $t -bor 0x80 }; $b.Add([byte]$t) } while ($v -ne 0)
    , $b.ToArray()
}
function Read-VarInt($s) {
    $r = 0; $shift = 0
    do { $x = $s.ReadByte(); if ($x -lt 0) { throw 'eof' }; $r = $r -bor (($x -band 0x7F) -shl $shift); $shift += 7 } while ($x -band 0x80)
    $r
}
function Get-McStatus([int]$port, [string]$to = '127.0.0.1', [int]$wait = 800) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $iar = $c.BeginConnect($to, $port, $null, $null)
        if (-not $iar.AsyncWaitHandle.WaitOne($wait)) { return $null }
        $c.EndConnect($iar); $c.ReceiveTimeout = 1500; $s = $c.GetStream()
        $hb = [Text.Encoding]::UTF8.GetBytes($to)
        $body = New-Object Collections.Generic.List[byte]
        $body.AddRange((ConvertTo-VarInt 0)); $body.AddRange((ConvertTo-VarInt 769))
        $body.AddRange((ConvertTo-VarInt $hb.Length)); $body.AddRange($hb)
        $body.Add([byte](($port -shr 8) -band 0xFF)); $body.Add([byte]($port -band 0xFF)); $body.AddRange((ConvertTo-VarInt 1))
        $pkt = New-Object Collections.Generic.List[byte]
        $pkt.AddRange((ConvertTo-VarInt $body.Count)); $pkt.AddRange($body); $pkt.Add(1); $pkt.Add(0)
        $s.Write($pkt.ToArray(), 0, $pkt.Count)
        [void](Read-VarInt $s); [void](Read-VarInt $s); $len = Read-VarInt $s
        $buf = New-Object byte[] $len; $got = 0
        while ($got -lt $len) { $n = $s.Read($buf, $got, $len - $got); if ($n -le 0) { throw 'eof' }; $got += $n }
        $j = [Text.Encoding]::UTF8.GetString($buf) | ConvertFrom-Json
        [pscustomobject]@{ Online = $j.players.online; Max = $j.players.max; Names = @($j.players.sample | Where-Object { $_.name -match '^[\w.*-]{1,20}$' } | ForEach-Object name) }
    } catch { $null } finally { $c.Close() }
}

# ---------- 子服 RCON，只监听本机 ----------
# 服务端启动时会重写 server.properties，正在写的时候也要能读
function Read-Lines([string]$f) {
    for ($i = 0; ; $i++) {
        try {
            $in = New-Object IO.FileStream $f, 'Open', 'Read', ([IO.FileShare]'ReadWrite, Delete')
            try { return (New-Object IO.StreamReader $in, $Latin1).ReadToEnd() -split '\r?\n' } finally { $in.Dispose() }
        } catch { if ($i -ge 20) { throw }; Start-Sleep -Milliseconds 100 }
    }
}
function Get-Props([string]$dir) {
    $f = Join-Path $dir 'server.properties'; $h = @{}
    if (Test-Path -LiteralPath $f) { foreach ($l in Read-Lines $f) { if ($l -match '^([^#=]+)=(.*)$') { $h[$Matches[1].Trim()] = $Matches[2] } } }
    $h
}
# 只改给出的几项，其余原样保留。返回有没有改动
function Set-Props([string]$dir, $want) {
    $f = Join-Path $dir 'server.properties'; $changed = $false
    $lines = New-Object Collections.Generic.List[string]
    if (Test-Path -LiteralPath $f) { $lines.AddRange([string[]]@(Read-Lines $f)); while ($lines.Count -and -not $lines[$lines.Count - 1]) { $lines.RemoveAt($lines.Count - 1) } }
    foreach ($k in $want.Keys) {
        $i = $lines.FindIndex([Predicate[string]] { param($l) $l -match ('^\s*' + [regex]::Escape($k) + '\s*=') }); $line = "$k=$($want[$k])"
        if ($i -lt 0) { $lines.Add($line) } elseif ($lines[$i] -eq $line) { continue } else { $lines[$i] = $line }
        $changed = $true
    }
    if ($changed) { [IO.File]::WriteAllLines($f, $lines, $Latin1) }
    $changed
}
function New-Password([int]$length = 24) {
    $chars = [char[]]'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'; $bytes = New-Object byte[] $length
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes); -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}
# 开服前调用：没开 RCON 就自动打开，端口 = 子服端口 + 1000，密码随机生成
function Enable-Rcon([string]$dir, [int]$port) {
    $p = Get-Props $dir
    if ($p['enable-rcon'] -eq 'true' -and $p['rcon.password']) { return }
    [void](Set-Props $dir ([ordered]@{ 'enable-rcon' = 'true'; 'rcon.port' = [string]($port + 1000); 'rcon.password' = New-Password; 'broadcast-rcon-to-ops' = 'false' }))
}
function Invoke-Rcon([string]$dir, [string]$command) {
    $p = Get-Props $dir
    if ($p['enable-rcon'] -ne 'true' -or -not $p['rcon.password']) { throw '这个子服没开 RCON，在部署器里重启一次就会自动打开' }
    $c = New-Object Net.Sockets.TcpClient
    try {
        $iar = $c.BeginConnect('127.0.0.1', [int]$p['rcon.port'], $null, $null)
        if (-not $iar.AsyncWaitHandle.WaitOne(3000)) { throw "连不上 RCON 端口 $($p['rcon.port'])" }
        $c.EndConnect($iar); $c.ReceiveTimeout = 8000; $s = $c.GetStream()
        $send = { param($id, $type, $text)
            $b = [Text.Encoding]::UTF8.GetBytes($text)
            $ms = New-Object IO.MemoryStream
            foreach ($v in @((10 + $b.Length), $id, $type)) { $x = [BitConverter]::GetBytes([int]$v); $ms.Write($x, 0, 4) }
            $ms.Write($b, 0, $b.Length); $ms.WriteByte(0); $ms.WriteByte(0)
            $a = $ms.ToArray(); $s.Write($a, 0, $a.Length); $s.Flush() }
        $recv = {
            $h = New-Object byte[] 4; $n = 0; while ($n -lt 4) { $r = $s.Read($h, $n, 4 - $n); if ($r -le 0) { throw 'RCON 连接断开' }; $n += $r }
            $len = [BitConverter]::ToInt32($h, 0); $buf = New-Object byte[] $len; $n = 0
            while ($n -lt $len) { $r = $s.Read($buf, $n, $len - $n); if ($r -le 0) { throw 'RCON 连接断开' }; $n += $r }
            [pscustomobject]@{ Id = [BitConverter]::ToInt32($buf, 0); Text = [Text.Encoding]::UTF8.GetString($buf, 8, [Math]::Max(0, $len - 10)) } }
        & $send 1 3 $p['rcon.password']
        if ((& $recv).Id -eq -1) { throw 'RCON 密码不对' }
        & $send 2 2 $command
        try { (& $recv).Text } catch { '' }   # stop 时服务器可能来不及回复就断开，正常
    } finally { $c.Close() }
}

# 代理没有 RCON，命令交给 JinkraConsole 插件：写一个文件，插件执行后会删掉它
function Get-ProxyInbox([string]$dir) {
    $in = Join-Path $dir 'plugins\jinkra-console\in'; if (Test-Path -LiteralPath $in) { return $in }
}
function Send-ProxyCommand([string]$command) {
    $in = Get-ProxyInbox (Get-ProxyDir)
    if (-not $in) { throw '代理没有装 JinkraConsole 插件，请在代理窗口里输入命令' }
    $tmp = Join-Path $in ('{0}.tmp' -f [guid]::NewGuid()); $cmd = $tmp -replace 'tmp$', 'cmd'
    [IO.File]::WriteAllText($tmp, $command, (New-Object Text.UTF8Encoding $false))
    [IO.File]::Move($tmp, $cmd)
    for ($i = 0; $i -lt 60; $i++) { Start-Sleep -Milliseconds 50; if (-not (Test-Path $cmd)) { return } }
    Remove-Item $cmd -ErrorAction SilentlyContinue
    throw '代理没有响应，命令没有执行'
}
function Send-Command([string]$id, [string]$command) {
    if ($id -eq 'proxy') { Send-ProxyCommand $command; '' } else { Invoke-Rcon (Get-One $id).Dir $command }
}

# ---------- 进程和端口 ----------
# 返回 端口 -> 进程号。不用 Get-NetTCPConnection：部分机器的 WMI 类损坏会报“无效类”
function Get-Listeners {
    $h = @{}
    foreach ($l in (netstat -ano -p TCP)) { if ($l -match '^\s*TCP\s+\S+:(\d+)\s+\S+\s+LISTENING\s+(\d+)') { $h[[int]$Matches[1]] = [int]$Matches[2] } }
    $h
}
function Test-Port([int]$port) { (Get-Listeners).ContainsKey($port) }
function Get-Proc([int]$id) { Get-Process -Id $id -ErrorAction SilentlyContinue }

# 正在运行某个 run.bat 的命令行窗口。端口没开但窗口还在，说明它正在启动或等着自动重启，不能再开一个
function Find-Window($svc) {
    $bat = Get-StartBat $svc.Dir
    if (-not $bat) { return }
    Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" | Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($bat, [StringComparison]::OrdinalIgnoreCase) -ge 0 } | Select-Object -First 1 -ExpandProperty ProcessId
}
function Open-Window($svc) {
    [void](Start-Process cmd.exe -WorkingDirectory $svc.Dir -WindowStyle Minimized -ArgumentList '/c', "`"$(Get-StartBat $svc.Dir)`"")
}
function Close-Window([int]$id) { cmd /c "taskkill /PID $id /T /F >nul 2>&1" }

# ---------- 内存设置 ----------
# 运行中的启动脚本不能改（cmd 按位置读取，改了会错乱），先记在 memory.json，下次启动前写进去
function Get-RunMemory([string]$dir) {
    $f = Get-StartBat $dir
    if (-not $f) { return 0 }
    $t = [IO.File]::ReadAllText($f, $Latin1)
    if ($t -match '(?mi)^\s*set\s+"?MEM(?:_MAX)?=(\d+)([GM])' -or $t -match '-Xmx(\d+)([GgMm])\b') { if ($Matches[2] -eq 'M') { [double]$Matches[1] / 1024 } else { [double]$Matches[1] } } else { 0 }
}
function Read-Waiting {
    $h = @{}; $f = Join-Path $Here 'memory.json'
    if (Test-Path $f) { try { foreach ($p in ([IO.File]::ReadAllText($f) | ConvertFrom-Json).PSObject.Properties) { $h[$p.Name] = [double]$p.Value } } catch {} }
    $h
}
function Save-Waiting($h) {
    $f = Join-Path $Here 'memory.json'
    if ($h.Count) { [IO.File]::WriteAllText($f, ($h | ConvertTo-Json)) } else { Remove-Item $f -ErrorAction SilentlyContinue }
}
function Set-Memory([string]$id, [double]$gb) {
    $svc = Get-One $id; $w = Read-Waiting
    if ($gb -eq (Get-RunMemory $svc.Dir)) { $w.Remove($id); Save-Waiting $w; return '和现在的设置一样' }
    $w[$id] = $gb; Save-Waiting $w
    Write-Log "$($svc.Name)的内存改为 $gb GB"
    if ((Test-Port $svc.Port) -or (Find-Window $svc)) { return "已保存，重启$($svc.Name)后生效" }
    Update-RunMemory $svc
    "已保存，下次启动$($svc.Name)时生效"
}
function Update-RunMemory($svc) {
    $w = Read-Waiting
    if (-not $w.ContainsKey($svc.Id)) { return }
    $gb = $w[$svc.Id]; $f = Get-StartBat $svc.Dir
    $text = if ($gb -eq [Math]::Floor($gb)) { "${gb}G" } else { "$([int]($gb * 1024))M" }
    # 按 Latin1 读写，脚本里别的内容不管什么编码都原样保留。只写了 -Xmx 的脚本，-Xms 一起改，免得比 -Xmx 大
    $old = [IO.File]::ReadAllText($f, $Latin1)
    $to = [regex]::Replace($old, '(?mi)^(\s*set\s+"?MEM(?:_MIN|_MAX)?=)\d+[GM]', "`${1}$text")
    if ($to -eq $old) { $to = [regex]::Replace($old, '(-Xm[sx])\d+[GgMm]\b', "`${1}$text") }
    [IO.File]::WriteAllText($f, $to, $Latin1)
    $w.Remove($svc.Id); Save-Waiting $w
}

# ---------- 当前状态 ----------
# 网页控制台保存过、还没生效的配置有几项
function Get-ConfigWaiting([string]$id, $started) {
    $f = Join-Path $Root 'console\data\pending.json'; $n = 0
    if (-not $started -or -not (Test-Path $f)) { return 0 }
    $at = ([DateTimeOffset]$started).ToUnixTimeMilliseconds(); $main = (Get-Backends | Select-Object -First 1).Id
    try { foreach ($p in ([IO.File]::ReadAllText($f) | ConvertFrom-Json).PSObject.Properties) { if ($(if ($p.Name -like 'velocity:*') { 'proxy' } elseif ($p.Name -match '^(.+)/[^/]+$') { $Matches[1] } else { $main }) -eq $id -and $p.Value.time -gt $at) { $n++ } } } catch {}
    $n
}
function Get-HostInfo {
    $os = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $d = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Root))
    @{ Cpu = [Jmsl.Native]::Cpu(); MemTotal = [double]$os.TotalPhysicalMemory; MemUsed = [double]($os.TotalPhysicalMemory - $os.AvailablePhysicalMemory); DiskTotal = [double]$d.TotalSize; DiskUsed = [double]($d.TotalSize - $d.TotalFreeSpace); Drive = $d.Name.TrimEnd('\') }
}
function Get-FreeMemory { (New-Object Microsoft.VisualBasic.Devices.ComputerInfo).AvailablePhysicalMemory / 1GB }
function Get-DbService { Get-Service 'postgresql*' -ErrorAction SilentlyContinue | Select-Object -First 1 }
function Get-Backups {
    Get-ChildItem (Join-Path $Here 'backups') -Filter *.sql -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 30 | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Time = $_.LastWriteTime; Size = $_.Length } }
}

function Get-BedrockPort {
    $f = "$(Get-ProxyDir)\plugins\Geyser-Velocity"
    if (-not (Test-Path -LiteralPath $f)) { return 0 }
    if ((Test-Path -LiteralPath "$f\config.yml") -and [IO.File]::ReadAllText("$f\config.yml") -match '(?ms)^bedrock:.*?^\s+port:\s*(\d+)') { [int]$Matches[1] } else { 19132 }
}

$script:CpuLast = @{}
function Get-Snapshot {
    $ports = Get-Listeners; $wait = Read-Waiting; $now = [DateTime]::UtcNow; $base = Get-Database; $tuning = Edit-Tuning; $plans = Edit-Schedule; $clock = Get-Beijing
    $list = foreach ($s in Get-Services) {
        $o = [pscustomobject]@{ Id = $s.Id; Name = $s.Name; Kind = $s.Kind; Port = $s.Port; Dir = $s.Dir; State = 'down'; Online = 0; Max = 0; Names = @(); Memory = 0; Cpu = $null; Started = $null; Limit = 0; LimitWait = $null; ConfigWait = 0; Proc = $null; Joined = $s.Joined; Problem = $s.Problem; Blocked = $s.Blocked; Auto = $tuning.Auto -contains $s.Id; Elastic = $tuning.Elastic -contains $s.Id; ElasticNow = $false; Goal = 0; Plan = Get-TimePlan $s.Id $plans $clock; Tune = $null; Priority = '' }
        if ($s.Kind -ne 'console') { $o.Limit = Get-RunMemory $s.Dir; if ($wait.ContainsKey($s.Id)) { $o.LimitWait = $wait[$s.Id] } }
        $p = if (-not $s.Blocked -and $ports.ContainsKey($s.Port)) { Get-Proc $ports[$s.Port] }
        if ($p) {
            $o.State = 'up'; $o.Proc = $p; $o.Memory = [double]$p.WorkingSet64
            try {
                $o.Started = $p.StartTime; $t = $p.TotalProcessorTime.TotalSeconds; $last = $script:CpuLast[$s.Id]
                if ($last -and $last.Pid -eq $p.Id) { $o.Cpu = [Math]::Max(0.0, ($t - $last.Cpu) / ($now - $last.At).TotalSeconds / [Environment]::ProcessorCount) }
                $script:CpuLast[$s.Id] = @{ Pid = $p.Id; Cpu = $t; At = $now }
            } catch {}
            if ($s.Kind -ne 'console') { $m = Get-McStatus $s.Port; if ($m) { $o.Online = [int]$m.Online; $o.Max = [int]$m.Max; $o.Names = @($m.Names) }; $o.ConfigWait = Get-ConfigWaiting $s.Id $o.Started }
            if ($s.Kind -eq 'backend') { $o.Tune = Get-Tune $s.Dir }
        } elseif (Find-Window $s) { $o.State = 'starting' }
        if ($s.Kind -eq 'backend') { $o.ElasticNow = Test-Elastic $s.Dir; if ($script:Elastic[$s.Id]) { $o.Goal = $script:Elastic[$s.Id] } }
        $o
    }
    $db = if ($base) { Get-DbService }
    $fresh = @(Get-Fresh | ForEach-Object { $n = Split-Path $_ -Leaf; if ($Names[$n]) { "$($Names[$n])（$n）" } else { $n } }) + @($list | Where-Object { $_.Kind -eq 'backend' -and ($_.Blocked -or -not $_.Joined) -and (Split-Path $_.Dir) -eq (Join-Path $Root 'servers') } | ForEach-Object Name)
    @{ Machine = Get-Machine; Services = @($list); Fresh = @($fresh | Select-Object -Unique); Bedrock = Get-BedrockPort; Db = @{ Used = [bool]$base; Port = $(if ($base) { $base.Port } else { 0 }); Name = $(if ($db) { $db.Name } else { '' }); Up = [bool]($base -and $ports.ContainsKey($base.Port)) }; Host = Get-HostInfo; Backups = @(Get-Backups); Time = Get-Date }
}

# 状态线程：每两秒取一次状态，处理网页控制台的启动请求；命令和内存设置也在这里做，不用排在开关服后面
function Start-Monitor {
    $address = $null; $turn = 0; $asked = ''
    while (-not $Sync.Exit) {
        try {
            $snap = Get-Snapshot
            Update-Priority $snap.Services $snap.Host.Cpu
            # 平时 10 秒分一次内存，有子服等着启动时马上分
            if ($turn++ % 5 -eq 0 -or $asked -ne $Sync.Opening) { $asked = $Sync.Opening; Update-Balance $snap }
            # 更新完马上要重新打开，新任务留给新窗口做
            if (-not $Sync.Restart) { Update-Schedule $snap }
            $Sync.Snapshot = $snap; $Sync.MonitorError = ''
            try { [IO.File]::WriteAllText((Join-Path $Here '.launcher-alive'), '') } catch {}
            foreach ($s in $snap.Services | Where-Object Kind -eq 'backend') {
                $flag = Join-Path $s.Dir '.panel-start'
                # 内容是 restart 或 stop 时，是网页替自带启动脚本的子服请求的，倒计时和送玩家都由这里做
                if (-not $Sync.Restart -and (Test-Path -LiteralPath $flag)) { $want = [IO.File]::ReadAllText($flag).Trim(); Remove-Item -LiteralPath $flag; $Sync.Jobs.Enqueue(@{ Kind = $(if ($want -in 'restart', 'stop') { $want } else { 'start' }); Id = $s.Id }) }
            }
            if ($null -eq $address) { $address = Get-Address; $Sync.Address = $address }
        } catch { $Sync.MonitorError = $_.Exception.Message }
        for ($i = 0; $i -lt 10 -and -not $Sync.Exit; $i++) {
            $c = $null
            while ($Sync.Commands.TryDequeue([ref]$c)) {
                try {
                    if ($c.Kind -eq 'memory') { Send-Toast (Set-Memory $c.Id $c.Value) }
                    elseif ($c.Kind -eq 'auto') { Send-Toast (Set-Auto $c.Id $c.Value) }
                    elseif ($c.Kind -eq 'elastic') { Send-Toast (Set-Elastic $c.Id $c.Value) }
                    elseif ($c.Kind -eq 'schedule') { Send-Toast (Set-Schedule $c.Id $c.Value) }
                    elseif ($c.Kind -eq 'extend') { Send-Toast (Add-OpenTime $c.Id $c.Value) }
                    else {
                        $r = [string](Send-Command $c.Id $c.Text)
                        $Sync.Replies.Enqueue([pscustomobject]@{ Id = $c.Id; Command = $c.Text; Text = ($r -replace '§.', '').Trim() })
                        Write-Log "向$((Get-One $c.Id).Name)发送命令：$(if ($c.Text -match '^/?(authme|login|register|reg|changepassword)\b') { $Matches[1] + ' ***' } else { $c.Text })"
                    }
                } catch { Send-Toast $_.Exception.Message $true }
            }
            Start-Sleep -Milliseconds 200
        }
    }
}
function Get-Address {
    try { return (Invoke-RestMethod 'https://api.ipify.org' -TimeoutSec 3).Trim() } catch {}
    [string]([Net.Dns]::GetHostAddresses([Net.Dns]::GetHostName()) | Where-Object { $_.AddressFamily -eq 'InterNetwork' -and "$_" -notmatch '^(127\.|169\.254\.)' } | Select-Object -First 1)
}

# ---------- 玩家能不能连上 ----------
# 走玩家真正走的路：外网地址写在 deploy\address.txt（一行，例如 play.example.com），和网页面板共用；没写就只查本机
function Get-PlayAddress {
    $f = Join-Path $Here 'address.txt'; $t = if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f).Trim() } else { '' }
    if ($t -match '^[A-Za-z0-9.-]+(:\d{1,5})?$') { $t } else { '' }
}
# 和游戏一样：地址里没写端口就先查 SRV 记录，没有再用 25565
function Test-JavaDoor([string]$address) {
    $to, $port = $address -split ':'
    if (-not $port) { $port = 25565; $srv = Resolve-DnsName "_minecraft._tcp.$to" -Type SRV -DnsOnly -ErrorAction SilentlyContinue | Where-Object Type -eq 'SRV' | Select-Object -First 1; if ($srv) { $to = $srv.NameTarget; $port = $srv.Port } }
    [bool](Get-McStatus $port $to 3000)
}
# 新版 Geyser 先走 TCP（HTTP），旧版走 UDP（RakNet），有一种回应就算。后面的 UDP 连接要真的进服才知道
function Test-BedrockDoor([string]$to, [int]$port) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $iar = $c.BeginConnect($to, $port, $null, $null)
        if ($iar.AsyncWaitHandle.WaitOne(3000)) {
            $c.EndConnect($iar); $c.ReceiveTimeout = 3000; $s = $c.GetStream(); $b = [Text.Encoding]::ASCII.GetBytes("GET / HTTP/1.1`r`nHost: $to`r`nConnection: close`r`n`r`n"); $s.Write($b, 0, $b.Length)
            $buf = New-Object byte[] 5; $got = 0; while ($got -lt 5) { $n = $s.Read($buf, $got, 5 - $got); if ($n -le 0) { break }; $got += $n }
            if ([Text.Encoding]::ASCII.GetString($buf) -eq 'HTTP/') { return $true }
        }
    } catch {} finally { $c.Close() }
    $u = New-Object Net.Sockets.UdpClient
    try {
        $u.Client.ReceiveTimeout = 1500; $u.Connect($to, $port)
        $b = [byte[]](@(1) + @(0) * 8 + @(0, 255, 255, 0, 254, 254, 254, 254, 253, 253, 253, 253, 0x12, 0x34, 0x56, 0x78) + @(0) * 7 + @(2)); [void]$u.Send($b, $b.Length)
        $from = New-Object Net.IPEndPoint ([Net.IPAddress]::Any), 0; $u.Receive([ref]$from)[0] -eq 0x1c
    } catch { $false } finally { $u.Close() }
}
# up 外网能连，local 没写外网地址但本机能连，blocked 只有外网连不上，down 本机也连不上。外网偶尔丢一次不算，失败了再试一次
function Get-DoorState([string]$address, [scriptblock]$outside, [scriptblock]$inside) {
    if ($address -and ((& $outside) -or (& $outside))) { 'up' } elseif (-not (& $inside)) { 'down' } elseif ($address) { 'blocked' } else { 'local' }
}
function Get-Doors([int]$port, [int]$bedrock) {
    $a = Get-PlayAddress; $name = ($a -split ':')[0]
    @{ Address = $a; Java = Get-DoorState $a { Test-JavaDoor $a } { [bool](Get-McStatus $port) }; Bedrock = $(if ($bedrock) { Get-DoorState $a { Test-BedrockDoor $name $bedrock } { Test-BedrockDoor '127.0.0.1' $bedrock } } else { '' }) }
}
# 单独一个线程，网络慢时不影响状态刷新。每 20 秒查一次，代理刚起来时马上查
function Start-Doors {
    $next = Get-Date; $was = $false
    while (-not $Sync.Exit) {
        $snap = $Sync.Snapshot
        if ($snap) {
            $p = $snap.Services | Where-Object Kind -eq 'proxy' | Select-Object -First 1; $on = $p.State -eq 'up'
            if (-not $p) { $Sync.Doors = $null }
            elseif (-not $on) { $Sync.Doors = @{ Address = Get-PlayAddress; Java = 'down'; Bedrock = 'down' } }
            elseif (-not $was -or (Get-Date) -ge $next) {
                if (-not $was) { $Sync.Doors = @{ Address = Get-PlayAddress; Java = 'checking'; Bedrock = 'checking' } }
                try { $Sync.Doors = Get-Doors $p.Port $snap.Bedrock } catch { Write-Log "检查连接出错：$($_.Exception.Message)" 'error' }
                $next = (Get-Date).AddSeconds(20)
            }
            $was = $on
        }
        Start-Sleep -Milliseconds 500
    }
}

# ---------- 步骤 ----------
function Add-Step([string]$name) { $s = [pscustomobject]@{ Name = $name; State = 'wait'; Detail = ''; Began = $null; Ended = $null }; [void]$Sync.Steps.Add($s); $s }
# 执行一步。失败会中断整个任务，除非 -Optional
function Invoke-Step($step, [scriptblock]$body, [switch]$Optional) {
    $script:Step = $step; $step.State = 'run'; $step.Began = Get-Date
    try { $result = & $body; $step.State = if ($result -eq 'skip') { 'skip' } else { 'ok' } }
    catch {
        $step.State = if ($Optional) { 'warn' } else { 'fail' }; $step.Detail = $_.Exception.Message
        Write-Log "$($step.Name)：$($_.Exception.Message)" 'error'
        if (-not $Optional) { throw }
    } finally { $step.Ended = Get-Date }
}
function Set-Detail([string]$text) { $script:Step.Detail = $text }
function Wait-Until([scriptblock]$until, [int]$seconds, [string]$message) {
    $end = (Get-Date).AddSeconds($seconds)
    while (-not (& $until)) { if ((Get-Date) -gt $end) { throw $message }; Start-Sleep -Milliseconds 300 }
}

# ---------- 启动和关闭 ----------
function Start-Server($svc) {
    if (Test-Port $svc.Port) { Set-Detail '已经在运行'; return 'skip' }
    if ($svc.Blocked) { throw "$($svc.Problem)，点`“一键部署`”会自动改好" }
    if (-not (Get-StartBat $svc.Dir)) { throw "没找到启动脚本。$($svc.Dir) 里要有 run.bat 或 start.bat" }
    $window = Find-Window $svc
    if (-not $window) {
        if ($svc.Kind -eq 'backend') { Enable-Rcon $svc.Dir $svc.Port; Remove-Item (Join-Path $svc.Dir '.panel-stop'), (Join-Path $svc.Dir '.panel-restart') -ErrorAction SilentlyContinue }
        if ($svc.Kind -ne 'console') { Update-RunMemory $svc; Update-Elastic $svc; Wait-Memory $svc }
    }
    $p = if ($svc.Kind -eq 'backend') { Get-Props $svc.Dir }
    if (-not $window) { Open-Window $svc; $Sync.Opening = '' }
    $began = Get-Date; Set-Detail "等待端口 $($svc.Port) 打开"
    # 第一次启动要下载原版文件、生成世界，多等一会儿
    $limit = switch ($svc.Kind) { 'backend' { if (Test-Path -LiteralPath (Join-Path $svc.Dir 'logs\latest.log')) { 300 } else { 1200 } } 'proxy' { 120 } default { 40 } }
    $script:Gone = 0
    Wait-Until {
        if (Test-Port $svc.Port) { return $true }
        # 窗口连着几次都找不到，说明启动失败已经退出，不用干等
        if (Find-Window $svc) { $script:Gone = 0 } elseif (++$script:Gone -ge 8) { throw "启动失败，窗口已经退出$(Get-FailHint $svc.Dir $began)" }
        $false
    } $limit "超过 $limit 秒还没启动好，请看它的窗口"
    # 游戏端口在插件加载之前就打开了，RCON 要等插件和世界都加载完才打开
    if ($svc.Kind -eq 'backend') {
        if ($p['enable-rcon'] -eq 'true' -and $p['rcon.port']) {
            Set-Detail '正在加载插件和世界'
            Wait-Until {
                if (Test-Port ([int]$p['rcon.port'])) { return $true }
                if (-not (Test-Port $svc.Port)) { throw "启动失败，加载时退出了$(Get-FailHint $svc.Dir $began)" }
                $false
            } $limit "超过 $limit 秒插件还没加载完，请看它的窗口"
        }
    }
    Set-Detail '已就绪'
    Write-Log "$($svc.Name)已启动"
}

# 有人在线就先公告倒计时，多个子服同时倒数
function Send-Countdown($list, [string]$verb, [string]$more = '，请稍候', [string]$what = '服务器') {
    $busy = @($list | Where-Object { -not $_.Blocked } | Where-Object { $m = Get-McStatus $_.Port; $m -and $m.Online -gt 0 })
    if (-not $busy) { Set-Detail '没有人在线'; return 'skip' }
    foreach ($t in 10, 5, 3, 2, 1) {
        Set-Detail "公告倒计时 $t 秒"
        foreach ($b in $busy) { [void](Invoke-Rcon $b.Dir "say §e[公告] §f${what}将在 §c$t §f秒后$verb$more") }
        Start-Sleep -Seconds $(switch ($t) { 10 { 5 } 5 { 2 } default { 1 } })
    }
}

# ---------- 重启一个子服时，玩家先去大厅等 ----------
function Get-Players($svc) {
    try { $r = (Invoke-Rcon $svc.Dir 'minecraft:list') -replace '§.', '' } catch { return }
    if ($r -match '(?s):(.*)$') { $Matches[1] -split '[,\r\n]' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^[\w.+-]+$' } }
}
# 玩家能先去的大厅。它自己就是大厅，或代理帮不上忙时返回空
function Get-Refuge($svc) {
    $main = Get-Backends | Select-Object -First 1; $proxy = Get-One 'proxy'
    if ($svc.Kind -ne 'backend' -or $main.Id -eq $svc.Id -or -not $proxy -or $main.Problem -or $svc.Problem -or -not $main.Joined -or "$($main.Id)$($svc.Id)" -notmatch '^[\w.-]+$') { return }
    if (-not (Get-ProxyInbox $proxy.Dir)) { return }
    $ports = Get-Listeners
    if ($ports.ContainsKey($main.Port) -and $ports.ContainsKey($proxy.Port)) { $main }
}
function Move-Players([string[]]$players, [string]$to) { foreach ($p in $players) { Send-ProxyCommand "send $p $to" } }
function Send-Away($svc, $main) {
    $who = @(Get-Players $svc); $script:Moved = $who
    if (-not $who) { Set-Detail '没有人在线'; return 'skip' }
    Move-Players $who $main.Id
    # 没走成的人等几秒就算了，和以前一样断开
    for ($i = 0; $i -lt 20 -and @(Get-Players $svc).Count; $i++) { Start-Sleep -Milliseconds 500 }
    Set-Detail "$($who.Count) 人去了$($main.Name)"
}
function Send-Back($svc, $main) {
    # 端口比服务器就绪早几秒，等它能回答命令。只送还留在大厅的人，自己去了别处或下线的不动
    Wait-Until { try { [void](Invoke-Rcon $svc.Dir 'minecraft:list'); $true } catch { $false } } 120 '服务器没有响应，玩家还留在大厅'
    $who = @(Get-Players $main | Where-Object { $script:Moved -contains $_ })
    if (-not $who) { Set-Detail '没有人在等'; return 'skip' }
    Move-Players $who $svc.Id
    Set-Detail "$($who.Count) 人回来了"
}

function Stop-Server($svc) {
    $ports = Get-Listeners
    if ($svc.Blocked -or -not $ports.ContainsKey($svc.Port)) {
        if (Find-Window $svc) { throw '它正在启动，等启动完再操作' }
        Set-Detail '本来就没有运行'; return 'skip'
    }
    $window = Find-Window $svc; $java = $ports[$svc.Port]; $marked = $window -and (Test-Marked (Get-StartBat $svc.Dir))
    switch ($svc.Kind) {
        'backend' {
            $flag = Join-Path $svc.Dir '.panel-stop'
            if ($marked) { [IO.File]::WriteAllText($flag, 'launcher') }
            try { [void](Invoke-Rcon $svc.Dir 'stop') } catch { Remove-Item $flag -ErrorAction SilentlyContinue; throw "$($_.Exception.Message)。可以在它的窗口里手动输入 stop" }
            Set-Detail '正在保存存档'
            Wait-Until { -not (Test-Port $svc.Port) } 180 '3 分钟还没关掉，请看它的窗口'
            # 部署器生成的启动脚本看到标记文件会自己退出。别的脚本可能又自己启动或停在“按任意键”，等存档写完后关掉窗口
            if ($window -and -not $marked) { Wait-Until { -not (Get-Proc $java) } 60 '端口已经关闭，但进程还没退出，请看它的窗口'; Close-Window $window }
            elseif ($window) { Wait-Until { -not (Get-Proc $window) } 60 '服务已经关闭，但窗口没有退出，请看它的窗口' }
        }
        'proxy' {
            Send-ProxyCommand 'shutdown'
            Set-Detail '正在断开玩家'
            Wait-Until { -not (Get-Proc $java) } 60 '1 分钟还没关掉，请看代理窗口'
            # 代理的 run.bat 会在 10 秒后自动重启，趁它倒计时关掉窗口
            if ($window) { Close-Window $window }
        }
        'console' {
            if ($window) { Close-Window $window }
            Wait-Until { -not (Test-Port $svc.Port) } 15 '远程控制面板没有关掉，请直接关它的窗口'
        }
    }
    Set-Detail '已关闭'
    Write-Log "$($svc.Name)已关闭"
}

function Start-Database {
    $base = Get-Database
    if (-not $base) { Set-Detail '没有插件用到数据库'; return 'skip' }
    if (Test-Port $base.Port) { Set-Detail '已经在运行'; return 'skip' }
    $db = Get-DbService
    if (-not $db) { throw '没找到 PostgreSQL 服务。删除 deploy\.setup-done 后重新打开部署器可以自动安装' }
    if ($db.Status -ne 'Running') { try { Start-Service $db.Name } catch { throw '启动数据库需要管理员权限：右键 JMSL.exe，以管理员身份运行一次' } }
    Wait-Until { Test-Port $base.Port } 60 "数据库没有在 $($base.Port) 端口监听"
    Write-Log '数据库已启动'
}
function Stop-Database {
    $db = Get-DbService
    if (-not $db -or $db.Status -ne 'Running') { Set-Detail '本来就没有运行'; return 'skip' }
    try { Stop-Service $db.Name -Force } catch { throw '停止数据库需要管理员权限：右键 JMSL.exe，以管理员身份运行一次' }
    Write-Log '数据库已停止'
}

# ---------- 导出数据库 ----------
function Find-PgDump {
    $svc = Get-CimInstance Win32_Service -Filter "Name like 'postgresql%'" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($svc -and $svc.PathName -match '"?([^"]+?)\\pg_ctl\.exe') {
        $p = Join-Path $Matches[1] 'pg_dump.exe'; if (Test-Path $p) { return $p }
    }
    Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\pg_dump.exe' -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}

function Export-Database {
    $base = Get-Database
    if (-not $base) { throw '没有认出数据库。只支持导出 LuckPerms 正在用的本机 PostgreSQL' }
    $dump = Find-PgDump
    if (-not $dump) { throw '没找到 pg_dump.exe' }
    if (-not (Test-Port $base.Port)) { throw '数据库没有运行' }
    $dir = Join-Path $Here 'backups'; New-Item -ItemType Directory $dir -Force | Out-Null
    $out = Join-Path $dir ("$($base.Name -replace '[^\w-]', '_')-{0:yyyyMMdd-HHmmss}.sql" -f (Get-Date))
    # 密码只给 pg_dump 这一个进程，不放进部署器自己的环境变量
    $i = New-Object Diagnostics.ProcessStartInfo $dump, "-h 127.0.0.1 -p $($base.Port) -U `"$($base.User)`" -d `"$($base.Name)`" --no-owner --no-privileges --encoding=UTF8 -f `"$out`""
    $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardError = $true; $i.EnvironmentVariables['PGPASSWORD'] = $base.Password
    $p = [Diagnostics.Process]::Start($i); $err = $p.StandardError.ReadToEndAsync()
    while (-not $p.WaitForExit(300)) { if (Test-Path $out) { Set-Detail ('已写出 {0:0.0} MB' -f ((Get-Item $out).Length / 1MB)) } }
    $p.WaitForExit()
    if ($p.ExitCode -ne 0 -or -not (Test-Path $out) -or (Get-Item $out).Length -eq 0) {
        Remove-Item $out -ErrorAction SilentlyContinue
        throw "导出失败：$(($err.Result -split "`n")[0].Trim())"
    }
    Set-Detail ('{0}，{1:0.0} MB' -f (Split-Path $out -Leaf), ((Get-Item $out).Length / 1MB))
    Write-Log "数据库已导出到 $out"
}

# ---------- 任务线程：一次只做一件 ----------
$JobNames = @{ 'create' = '正在新建服务器'; 'deploy' = '正在部署服务器'; 'start-all' = '正在启动全部服务'; 'stop-all' = '正在关闭全部服务'; 'start' = '正在启动{0}'; 'stop' = '正在关闭{0}'; 'restart' = '正在重启{0}'; 'export' = '正在导出数据库'; 'db-start' = '正在启动数据库'; 'db-stop' = '正在停止数据库'; 'update' = '正在更新部署器' }

function Invoke-Job($job) {
    $all = @(Get-Services); $svc = if ($job.Id) { Get-One $job.Id }; $backends = @($all | Where-Object Kind -eq 'backend')
    $Sync.Steps.Clear()
    switch ($job.Kind) {
        'start-all' {
            $a = Add-Step '检查环境'; $b = Add-Step '检查 Java'; $c = Add-Step '数据库'
            # 没部署到代理的子服玩家进不去，也可能和别的端口冲突，不自动启动
            $all = @($all | Where-Object { $_.Kind -ne 'backend' -or (-not $_.Blocked -and ($_.Joined -or -not (Get-ProxyDir))) })
            # 定时开放的子服，不到时间不启动
            $plans = Edit-Schedule; $clock = Get-Beijing; $all = @($all | Where-Object { -not (Get-TimePlan $_.Id $plans $clock).Rest })
            $rest = @(foreach ($s in $all) { @{ Step = Add-Step $s.Name; Svc = $s } })
            Invoke-Step $a { Test-Setup }
            Invoke-Step $b { Test-Java }
            Invoke-Step $c { Start-Database }
            Update-AutoMemory $all
            # 远程控制面板启动失败不影响游戏服
            foreach ($r in $rest) { Invoke-Step $r.Step { Start-Server $r.Svc } -Optional:($r.Svc.Kind -eq 'console') }
        }
        'create' { Invoke-Create $job.New }
        'deploy' { Invoke-Deploy }
        'stop-all' {
            $a = Add-Step '通知在线玩家'; $rest = @(foreach ($s in $backends + @($all | Where-Object Kind -eq 'proxy')) { @{ Step = Add-Step "关闭$($s.Name)"; Svc = $s } })
            Invoke-Step $a { Send-Countdown $backends '关闭' }
            foreach ($r in $rest) { Invoke-Step $r.Step { Stop-Server $r.Svc } }
        }
        'start' { $a = Add-Step "启动$($svc.Name)"; Invoke-Step $a { Update-AutoMemory @($svc); Start-Server $svc; if ($job.Tell) { Send-Opened $svc $job.Tell } } }
        { $_ -in 'stop', 'restart' } {
            $verb = if ($job.Kind -eq 'stop') { '关闭' } else { '重启' }
            $main = Get-Refuge $svc; $script:Moved = @()
            $told = if ($svc.Kind -ne 'console') { Add-Step '通知在线玩家' }; $away = if ($main) { Add-Step "送玩家去$($main.Name)" }; $a = Add-Step "关闭$($svc.Name)"; $b = if ($job.Kind -eq 'restart') { Add-Step "启动$($svc.Name)" }; $back = if ($b -and $main) { Add-Step '把玩家送回来' }
            if ($told) { Invoke-Step $told { if ($svc.Kind -eq 'proxy') { Send-Countdown $backends $verb } elseif ($main) { Send-Countdown @($svc) $verb "，会先送你去$($main.Name)" $svc.Name } else { Send-Countdown @($svc) $verb } } }
            if ($away) { Invoke-Step $away { Send-Away $svc $main } -Optional }
            Invoke-Step $a { Stop-Server $svc }
            if ($b) { Invoke-Step $b { Update-AutoMemory @($svc); Start-Server $svc } }
            if ($back) { if ($script:Moved) { Invoke-Step $back { Send-Back $svc $main } -Optional } else { $back.State = 'skip'; $back.Detail = '没有人要送' } }
        }
        'export' {
            $told = if ($job.Close) { Add-Step '通知在线玩家' }; $rest = @(if ($job.Close) { foreach ($s in $backends + @(if ($job.Proxy) { $all | Where-Object Kind -eq 'proxy' })) { @{ Step = Add-Step "关闭$($s.Name)"; Svc = $s } } })
            $a = Add-Step '导出数据库'; $b = if ($job.StopDb) { Add-Step '停止数据库' }
            if ($told) { Invoke-Step $told { Send-Countdown $backends '关闭' } }
            foreach ($r in $rest) { Invoke-Step $r.Step { Stop-Server $r.Svc } }
            Invoke-Step $a { Export-Database }
            if ($b) { Invoke-Step $b { Stop-Database } }
        }
        'db-start' { $a = Add-Step '启动数据库'; Invoke-Step $a { Start-Database } }
        'db-stop' { $a = Add-Step '停止数据库'; Invoke-Step $a { Stop-Database } }
        'update' { Install-Update }
    }
}

function Start-Worker {
    while (-not $Sync.Exit) {
        $job = $null
        if (-not $Sync.Jobs.TryDequeue([ref]$job)) { Start-Sleep -Milliseconds 150; continue }
        $title = $JobNames[$job.Kind] -f $(if ($job.Id) { (Get-One $job.Id).Name })
        $Sync.Job = $title; $Sync.JobFailed = $false
        try { Invoke-Job $job; Send-Toast ($title -replace '^正在', '已完成：') }
        catch { $Sync.JobFailed = $true; Send-Toast $_.Exception.Message $true }
        finally { $Sync.Job = ''; $Sync.Opening = '' }
    }
}

. (Join-Path $Source 'lines.ps1')
. (Join-Path $Source 'deploy.ps1')
. (Join-Path $Source 'create.ps1')
. (Join-Path $Source 'tune.ps1')
. (Join-Path $Source 'elastic.ps1')
. (Join-Path $Source 'schedule.ps1')
. (Join-Path $Source 'update.ps1')
