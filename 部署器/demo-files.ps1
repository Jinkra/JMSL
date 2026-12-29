# 演示模式用的假开服包：放在临时目录里，每次重新生成。$scene 为 multi 时是多个子服，为 new 时是还没部署的新项目，为 empty 时什么都没有
function New-DemoRoot([string]$scene) {
    $r = Join-Path $env:TEMP "jmsl-deployer-demo$scene"
    if (Test-Path $r) { Remove-Item $r -Recurse -Force }
    $utf = New-Object Text.UTF8Encoding $false
    function Put([string]$path, [string]$text) { $f = Join-Path $r $path; [void](New-Item -ItemType Directory (Split-Path $f) -Force); [IO.File]::WriteAllText($f, $text, $utf) }
    [void](New-Item -ItemType Directory "$r\deploy" -Force); Put 'console\console.jar' ''; Put 'console\run.bat' ''
    if ($scene -eq 'empty') { [void](New-Item -ItemType Directory "$r\servers" -Force); return $r }
    if ($scene -eq 'new') { foreach ($n in 'lobby', 'survival', '小镇') { Put "servers\$n\paper-1.21.11.jar" '' }; Put 'servers\survival\server.properties' "server-port=25565`nmotd=hello`n"; return $r }
    $list = @(if ($scene -like 'multi*') { @('lobby', 30066, 16), @('survival', 30067, 4), @('build', 30068, 2) } else { , @('lobby', 30066, 16) })
    Put 'velocity.toml' ("bind = `"0.0.0.0:25565`"`n[servers]`n" + (-join ($list | ForEach-Object { "$($_[0]) = `"127.0.0.1:$($_[1])`"`n" })) + "try = [`"lobby`"]`n")
    Put 'run.bat' "set MEM=1536M`r`n"; Put 'plugins\Geyser-Velocity\config.yml' "bedrock:`n  port: 19132`n"; Put 'plugins\jinkra-console\in\.keep' ''
    foreach ($s in $list) { Put "servers\$($s[0])\run.bat" "set MEM_MIN=$($s[2])G`r`nset MEM_MAX=$($s[2])G`r`n`"%JAVA%`" -Xms%MEM_MIN% -Xmx%MEM_MAX% -XX:+UseG1GC -XX:+AlwaysPreTouch -jar paper.jar nogui`r`nrem .panel-stop`r`n"; Put "servers\$($s[0])\server.properties" "server-port=$($s[1])`nenable-rcon=true`nrcon.password=demo`n"; Put "servers\$($s[0])\logs\latest.log" "[19:05:02] [Server thread/INFO]: Done`n" }
    if ($scene -like 'multi*') { Put 'deploy\tuning.json' '{"Auto":["survival","build"],"Peaks":{"survival":{"Count":18,"Day":"2099-01-01"}}}'; Put 'servers\creative\server.properties' "server-port=30066`n"; Put 'servers\creative\paper-1.21.11.jar' '' }
    Put 'servers\lobby\plugins\LuckPerms\config.yml' "storage-method: postgresql`ndata:`n  address: 127.0.0.1:5432`n  database: jmsl`n  username: jmsl`n  password: 'demo'`n"
    Put 'servers\lobby\plugins\JinkraFireworks\core.jar' ''
    Put 'console\config.properties' "port=8768`norigins=https://localhost:8768,https://panel.example.com:8768`n"
    Put 'deploy\memory.json' '{"lobby":14}'
    [IO.File]::WriteAllText("$r\servers\lobby\logs\latest.log", @'
[18:52:45] [Server thread/INFO]: [JinkraFireworks] 核心已启动，演出 2 场
[18:52:51] [Server thread/INFO]: Jinkra issued server command: /jfw play newyear2027
[18:53:20] [Server thread/WARN]: Can't keep up! Is the server overloaded? Running 2104ms or 42 ticks behind
[18:56:03] [Server thread/INFO]: [JinkraFireworks] 播报：烟花燃放结束：新年烟花
[19:02:11] [Async Chat Thread - #12/INFO]: [大厅][主管] StarRiver: 新年快乐！
[19:03:40] [ForkJoinPool.commonPool-worker-1/ERROR]: [SkinsRestorer] Error while clearing skin
net.skinsrestorer.shared.exception.DataRequestExceptionShared: Failed to get profile
	at net.skinsrestorer.shared.connections.MojangAPIImpl.getProfile(MojangAPIImpl.java:240)
[19:05:02] [Server thread/INFO]: SnowLantern joined the game

'@.Replace("`r`n", "`n").TrimEnd() + "`n", $utf)
    [void](New-Item -ItemType Directory "$r\logs" -Force)
    [IO.File]::WriteAllText("$r\logs\latest.log", "[18:05:20 INFO]: Listening on /[0:0:0:0:0:0:0:0]:25565`n[18:05:21 INFO] [geyser]: Started Geyser on UDP port 19132`n[19:05:01 INFO]: [connected player] SnowLantern has connected`n", $utf)
    [void](New-Item -ItemType Directory "$r\deploy\backups" -Force); [void](New-Item -ItemType Directory "$r\logs" -Force)
    foreach ($b in @(1, 2.4), @(3, 2.3)) { $f = "$r\deploy\backups\jmsl-{0:yyyyMMdd-HHmmss}.sql" -f (Get-Date).AddDays(-$b[0]); [IO.File]::WriteAllBytes($f, (New-Object byte[] ([int]($b[1] * 1MB)))); (Get-Item $f).LastWriteTime = (Get-Date).AddDays(-$b[0]) }
    $r
}
function New-DemoState([string]$scene) {
    if ($scene -in 'new', 'empty') { return [hashtable]::Synchronized(@{ Db = $false }) }
    $at = (Get-Date).AddHours(-21.5); $h = [hashtable]::Synchronized(@{ Db = $true })
    $h.lobby = @{ Up = $true; At = $at; Memory = 16.8; Players = 7; Cpu = 0.13; Boot = 6 }
    $h.proxy = @{ Up = $true; At = $at.AddSeconds(40); Memory = 1.8; Players = $(if ($scene) { 12 } else { 7 }); Cpu = 0.02; Boot = 3 }
    $h.console = @{ Up = $true; At = $at.AddSeconds(50); Memory = 0.1; Players = 0; Cpu = 0.001; Boot = 2 }
    $h.survival = @{ Up = $true; At = $at.AddSeconds(20); Memory = 4.6; Players = 5; Cpu = 0.07; Boot = 5 }
    $h
}
