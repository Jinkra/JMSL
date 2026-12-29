# 演示数据：把和真实服务器打交道的函数换成假的，其余流程照常运行。由 launcher.ps1 -Demo 加载。
$Fake = $Sync.Fake
# 新部署的子服第一次用到时补上
function Get-Fake([string]$id) { if (-not $Fake[$id]) { $Fake[$id] = @{ Up = $false; At = [DateTime]::MinValue; Memory = $(if ($id -eq 'proxy') { 1.6 } else { 4.3 }); Players = 0; Cpu = 0.03; Boot = 3 } }; $Fake[$id] }
function Get-Listeners {
    $h = @{ 5432 = 5432 }
    if (-not $Fake.Db) { $h.Remove(5432) }
    foreach ($s in Get-Services | Where-Object { -not $_.Blocked }) { $f = Get-Fake $s.Id; if ($f.Up -and (Get-Date) -ge $f.At) { $h[$s.Port] = $s.Port; $h[$s.Port + 1000] = $s.Port } elseif (-not $f.Up -and (Get-Date) -lt $f.At) { $h[$s.Port] = $s.Port } }
    $h
}
function Get-Proc([int]$id) {
    if (-not (Get-Listeners).ContainsKey($id)) { return }
    $s = Get-Services | Where-Object { $_.Port -eq $id -and -not $_.Blocked }; $f = Get-Fake $s.Id
    [pscustomobject]@{ Id = $id; WorkingSet64 = $f.Memory * 1GB + (Get-Random -Maximum 40) * 1MB; StartTime = $f.At; TotalProcessorTime = [TimeSpan]::FromSeconds(((Get-Date) - $f.At).TotalSeconds * [Environment]::ProcessorCount * $f.Cpu); PriorityClass = 'AboveNormal' }
}
function Find-Window($svc) { if ((Get-Fake $svc.Id).Up) { $svc.Port } }
function Open-Window($svc) { $f = Get-Fake $svc.Id; $f.Up = $true; $f.At = (Get-Date).AddSeconds($f.Boot) }
function Set-FakeDown([string]$id) { $f = Get-Fake $id; $f.Up = $false; $f.At = (Get-Date).AddSeconds(2) }
function Close-Window([int]$id) { $s = Get-Services | Where-Object { $_.Port -eq $id -and -not $_.Blocked }; if ($s -and (Get-Fake $s.Id).Up) { Set-FakeDown $s.Id } }
function Get-McStatus([int]$port) { $s = Get-Services | Where-Object { $_.Port -eq $port -and -not $_.Blocked }; if ((Get-Listeners).ContainsKey($port)) { [pscustomobject]@{ Online = $(if (((Get-Date) - (Get-Fake $s.Id).At).TotalMinutes -gt 1) { (Get-Fake $s.Id).Players } else { 0 }); Max = $(if ($s.Id -eq 'proxy') { 100 } else { 66 }); Names = @('Alex_Wu', 'RedFox', 'Tea_Egg', 'BlueWhale', 'CloudCat', 'StarRiver', 'SnowLantern' | Select-Object -First ([int](Get-Fake $s.Id).Players)) } } }
function Add-FakeLog([string]$dir, [string]$text) { [IO.File]::AppendAllText((Join-Path $dir 'logs\latest.log'), ('[{0:HH:mm:ss}] [Server thread/INFO]: {1}' -f (Get-Date), $text) + "`n", (New-Object Text.UTF8Encoding $false)) }
function Invoke-Rcon([string]$dir, [string]$command) {
    Add-FakeLog $dir ($command -replace '^say (§.)?', '[Rcon] ' -replace '§.', '')
    if ($command -eq 'stop') { Add-FakeLog $dir 'Stopping server'; Set-FakeDown (Split-Path $dir -Leaf) }
    if ($command -match 'list$') { $id = Split-Path $dir -Leaf; $who = @(if ($id -eq 'lobby') { 'Jinkra', 'StarRiver', 'Maple_Leaf', 'Time_Keeper_', 'PixelFox', 'SnowLantern', 'MoonCake' } elseif ($id -eq 'survival') { 'Alex_Wu', 'RedFox', 'StarRiver', 'Tea_Egg', 'BlueWhale' }) | Where-Object { -not $Fake.Away -or $id -eq 'lobby' -or $Fake.Away -ne $id }; if ($id -eq 'lobby' -and $Fake.Away) { $who += 'Alex_Wu', 'RedFox', 'StarRiver', 'Tea_Egg', 'BlueWhale' }; return "There are $($who.Count) of a max of 66 players online: $($who -join ', ')" }
    if ($command -eq 'tps') { return 'TPS from last 5s, 1m, 5m, 15m: 20.0, 20.0, 19.9, 20.0' }
    '演示模式，没有真的执行'
}
function Send-ProxyCommand([string]$command) { Add-FakeLog $Root $command; if ($command -eq 'shutdown') { Add-FakeLog $Root 'Shutting down the proxy...'; Set-FakeDown 'proxy' }; if ($command -match '^send (\S+) (\S+)$') { $Fake.Away = if ($Matches[2] -eq 'lobby') { 'survival' } else { $null } } }
function Get-HostInfo { @{ Cpu = 0.18 + (Get-Random -Maximum 80) / 1000; MemTotal = 24GB; MemUsed = 2.6GB + (@(Get-Services | Where-Object { (Get-Fake $_.Id).Up } | ForEach-Object { (Get-Fake $_.Id).Memory }) | Measure-Object -Sum).Sum * 1GB + (Get-Random -Maximum 200) * 1MB; DiskTotal = 160GB; DiskUsed = 4.9GB; Drive = 'D:' } }
function Get-FreeMemory { $h = Get-HostInfo; ($h.MemTotal - $h.MemUsed) / 1GB }
function Get-DbService { [pscustomobject]@{ Name = 'postgresql-x64-17'; Status = $(if ($Fake.Db) { 'Running' } else { 'Stopped' }) } }
function Start-Service { $Fake.Db = $true }
function Stop-Service { $Fake.Db = $false }
function Get-Address { '203.0.113.27' }
function Get-PlayAddress { if ($Fake.NoAddress) { '' } else { 'play.example.com' } }
function Test-JavaDoor { -not $Fake.JavaShut }
function Test-BedrockDoor([string]$to) { -not $Fake.BedrockDown -and ($to -eq '127.0.0.1' -or -not $Fake.BedrockShut) }
function Test-Setup { Start-Sleep -Milliseconds 400; Set-Detail '已部署' }
function Test-Java { Start-Sleep -Milliseconds 400; Set-Detail 'openjdk version "25.0.1"' }
function Export-Database {
    $dir = Join-Path $Here 'backups'; New-Item -ItemType Directory $dir -Force | Out-Null
    foreach ($n in 1..5) { Set-Detail ('已写出 {0:0.0} MB' -f ($n * 0.5)); Start-Sleep -Milliseconds 400 }
    $name = 'jmsl-{0:yyyyMMdd-HHmmss}.sql' -f (Get-Date)
    [IO.File]::WriteAllBytes((Join-Path $dir $name), (New-Object byte[] 2621440)); Set-Detail "$name，2.5 MB"; Write-Log "数据库已导出到 $name"
}

# 一键部署：下载和 jar 用假的，改配置的部分是真的，改的是临时目录
function Get-Core([string]$dir) { $j = Get-ChildItem -LiteralPath $dir -Filter *.jar -File | Select-Object -First 1; $v = if ($j.Name -match '\d+(\.\d+)+') { $Matches[0] } else { '1.21.11' }; [pscustomobject]@{ Jar = $(if ($j) { $j.Name } else { 'paper-1.21.11.jar' }); Version = $v; Number = [version]$v; Problem = '' } }
function Get-PluginNames { }
function Read-Jar { "bind = `"0.0.0.0:25565`"`nonline-mode = true`nplayer-info-forwarding-mode = `"NONE`"`nforwarding-secret-file = `"forwarding.secret`"`n`n[servers]`nlobby = `"127.0.0.1:30066`"`ntry = [`"lobby`"]`n" }
function Get-Component([string]$name, [string]$label) {
    $file = Join-Path $Here "cache\$name.jar"
    if (-not (Test-Path -LiteralPath $file)) { $mb = if ($name -eq 'velocity') { 40.6 } else { 6.3 }; foreach ($n in 1..5) { Set-Detail ('下载 {0}，{1:0.0} / {2:0.0} MB' -f $label, ($mb * $n / 5), $mb); Start-Sleep -Milliseconds 250 }; [void](New-Item -ItemType Directory (Split-Path $file) -Force); [IO.File]::WriteAllText($file, '') }
    $file
}
function Get-CoreVersions([string]$type) { Start-Sleep -Milliseconds 500; if ($Fake.CoreError) { throw $Fake.CoreError }; if ($type -eq 'leaf') { '26.3', '1.21.11', '1.21.8', '1.21.4' } else { '26.4.1', '26.3', '26.2', '26.1.2', '1.21.11', '1.21.10', '1.21.8', '1.21.4', '1.21.1', '1.20.6', '1.20.4', '1.20.1', '1.19.4', '1.18.2' } }
function Get-CoreFile([string]$type, [string]$version) { Get-Component "$type-$version" "$($CoreNames[$type]) $version" }
function Get-ServerJava($number) { $v = Get-JavaNeed $number; if ($v) { foreach ($n in 1..4) { Set-Detail ('下载 Java {0}，{1:0.0} / 46.0 MB' -f $v, (11.5 * $n)); Start-Sleep -Milliseconds 200 } }; $v }
function Test-Udp { $false }
# 演示里没有新版。测试时可以放一个假的
function Get-Release { Start-Sleep -Milliseconds 600; if ($Fake.Release) { $Fake.Release } else { [pscustomobject]@{ tag_name = "v$Version" } } }
function Get-Machine { [pscustomobject]@{ Name = 'Intel Xeon Platinum 8369HC'; Speed = 118; Cores = 8; Grade = 2 } }
function Get-Tune([string]$dir) { switch (Split-Path $dir -Leaf) { 'survival' { [pscustomobject]@{ tps = 19.2; mspt = 47.6; view = 8; simulation = 4; fullView = 8; fullSimulation = 6; live = 1.4GB } } 'lobby' { if (Test-Path -LiteralPath (Join-Path $dir 'plugins\JinkraTune.jar')) { [pscustomobject]@{ tps = 20.0; mspt = 11.3; view = 8; simulation = 4; fullView = 8; fullSimulation = 4; live = 1.1GB } } } } }
function Get-FreePort([int]$from, $used) { while ($used[$from]) { $from++ }; $from }
