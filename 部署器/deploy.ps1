# 一键部署：把 servers 里的子服接成一个群组服。由 core.ps1 加载。
# 已经配好的地方不动，可以重复运行：以后放进新的子服，再点一次就接上。改动现有文件前先留一份 .部署前 备份。
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# ---------- 读 jar ----------
# 返回第一个存在的文件的内容
function Read-Jar([string]$jar, [string[]]$entries) {
    try { $z = [IO.Compression.ZipFile]::OpenRead($jar) } catch { return }
    try { foreach ($n in $entries) { $e = $z.GetEntry($n); if ($e) { $r = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::UTF8); try { return $r.ReadToEnd() } finally { $r.Close() } } } } finally { $z.Dispose() }
}
# 子服的核心：文件名、MC 版本、能不能接 Velocity
function Get-Core([string]$dir) {
    $bat = Get-StartBat $dir; $jars = @(Get-ChildItem -LiteralPath $dir -Filter *.jar -File | Sort-Object LastWriteTime -Descending)
    if ($bat -and [IO.File]::ReadAllText($bat, $Latin1) -match '-jar\s+"?([^"\s]+\.jar)') { $n = $Matches[1]; $jars = @($jars | Where-Object Name -eq $n) + @($jars | Where-Object Name -ne $n) }
    foreach ($j in $jars) {
        if ((Read-Jar $j.FullName 'META-INF/MANIFEST.MF') -notmatch '(?m)^Main-Class:\s*(\S+)') { continue }
        $class = $Matches[1]; $v = ''
        try { $v = [string]((Read-Jar $j.FullName 'version.json') | ConvertFrom-Json).id } catch {}
        if (-not $v -and (Read-Jar $j.FullName 'patch.properties') -match '(?m)^version=(\S+)') { $v = $Matches[1] }
        if (-not $v -and $class -notmatch 'paperclip|minecraft|craftbukkit|forge|fabric') { continue }
        $number = if ($v -match '^\d+(\.\d+)+') { [version]$Matches[0] } else { $null }
        $problem = if ($class -match '^net\.minecraft\.|craftbukkit|fabric|forge|quilt') { "$($j.Name) 不能安全地接代理，请换成 Paper、Purpur、Leaf 这类核心" } elseif ($number -and $number -lt [version]'1.13') { "$v 太旧了，代理要求 1.13 以上" } else { '' }
        return [pscustomobject]@{ Jar = $j.Name; Version = $v; Number = $number; Problem = $problem }
    }
}
# 装了哪些插件（小写的名字）
function Get-PluginNames([string]$dir) {
    foreach ($j in Get-ChildItem -LiteralPath (Join-Path $dir 'plugins') -Filter *.jar -File -ErrorAction SilentlyContinue) {
        $t = Read-Jar $j.FullName 'velocity-plugin.json', 'paper-plugin.yml', 'plugin.yml'
        if ($t -match '"id"\s*:\s*"([^"]+)"' -or $t -match '(?m)^name:\s*["'']?([^"''\r\n]+)') { $Matches[1].Trim().ToLower() }
        # ViaVersion 这类一个 jar 两边通用的，两个名字都算
        $t = Read-Jar $j.FullName 'plugin.yml'; if ($t -match '(?m)^name:\s*["'']?([^"''\r\n]+)') { $Matches[1].Trim().ToLower() }
    }
}

# ---------- 下载组件，按官方给的 SHA-256 校验 ----------
$Agent = 'server-deployer/1.0'
# 网络断一下就再试；接口明确回了错误（没有这个版本、次数用完）就不用试了
function Get-Json([string]$url) {
    foreach ($n in 1..3) { try { return Invoke-RestMethod $url -UserAgent $Agent -TimeoutSec 30 } catch { if ($n -eq 3 -or $Sync.Exit -or $_.Exception.Response) { throw }; Start-Sleep -Seconds 1 } }
}
function Find-Component([string]$name) {
    switch ($name) {
        'velocity' {
            $versions = (Get-Json 'https://fill.papermc.io/v3/projects/velocity').versions.PSObject.Properties | ForEach-Object { $_.Value } | Where-Object { $_ -match '^\d+(\.\d+)+$' } | Sort-Object { [version]$_ } -Descending
            foreach ($v in $versions | Select-Object -First 3) {
                $b = Get-Json "https://fill.papermc.io/v3/projects/velocity/versions/$v/builds/latest"; $f = $b.downloads.'server:default'
                if ($b.channel -in 'STABLE', 'RECOMMENDED') { return @{ File = $f.name; Url = $f.url; Hash = $f.checksums.sha256 } }
            }
        }
        { $_ -in 'geyser', 'floodgate' } {
            $b = Get-Json "https://download.geysermc.org/v2/projects/$name/versions/latest/builds/latest"; $f = $b.downloads.velocity
            # Geyser 自己也发在 Modrinth，构建号对得上才用
            $more = try { @(Get-Json "https://api.modrinth.com/v2/project/$name/version?loaders=%5B%22velocity%22%5D" | ForEach-Object { $_ } | Where-Object { $_.version_number -match "\b$($b.version)-b$($b.build)$" } | Select-Object -First 1 | ForEach-Object { "Modrinth|$($_.files[0].url)" }) } catch { @() }
            return @{ File = $f.name; Url = "https://download.geysermc.org/v2/projects/$name/versions/$($b.version)/builds/$($b.build)/downloads/velocity"; Hash = $f.sha256; More = $more }
        }
        default {
            # GitHub 的发行版能走加速线路，先用它。和 Hangar 上的同一版不是同一个文件，校验值不能混用
            try {
                $f = @((Get-Json "https://api.github.com/repos/ViaVersion/$name/releases/latest").assets | Where-Object { $_.name -match "^$name-[\d.]+\.jar$" -and $_.digest -match '^sha256:[0-9a-f]{64}$' })[0]
                if ($f) { return @{ File = $f.name; Url = $f.browser_download_url; Hash = $f.digest.Substring(7) } }
            } catch {}
            $v = (Get-Json "https://hangar.papermc.io/api/v1/projects/ViaVersion/$name/latestrelease").Trim(); $f = (Get-Json "https://hangar.papermc.io/api/v1/projects/ViaVersion/$name/versions/$v").downloads.PAPER
            return @{ File = $f.fileInfo.name; Url = $f.downloadUrl; Hash = $f.fileInfo.sha256Hash }
        }
    }
    throw "没找到 $name 的正式版"
}
# 下载到 deploy\cache，返回文件路径。下过的直接用
function Get-Component([string]$name, [string]$label) {
    try {
        Set-Detail "查询 $label 的最新版"
        Save-Download (Find-Component $name) $label
    } catch { throw "$label 下载失败：$($_.Exception.Message)" }
}
# $c 是 @{ File; Url; Hash; More }。地址和校验值只认官方给的；Hash 是 64 位的 SHA-256，Purpur 只给 32 位的 MD5。More 是另外的镜像，写成“名字|地址”
function Save-Download($c, [string]$label) {
    if ($c.File -notmatch '^[\w.+-]+\.(jar|zip)$' -or $c.Hash -notmatch '^([0-9a-fA-F]{64}|[0-9a-fA-F]{32})$' -or $c.Url -notmatch '^https://(([\w-]+\.)*(papermc\.io|geysermc\.org|purpurmc\.org)|piston-data\.mojang\.com|github\.com/(adoptium|Winds-Studio|ViaVersion))/') { throw '官方接口返回的内容不对' }
    if ($c.Hash.Length -eq 32 -and $c.Url -notmatch '^https://api\.purpurmc\.org/') { throw '官方接口返回的内容不对' }
    $cache = Join-Path $Here 'cache'; [void](New-Item -ItemType Directory $cache -Force); $file = Join-Path $cache $c.File
    if ((Test-Path -LiteralPath $file) -and (Test-Hash $file $c.Hash)) { return $file }
    $used = Get-Fast (Get-Lines $c.Url $c.More) $file { param($f) Test-Hash $f $c.Hash } { param($t) Set-Detail "下载 $label，$t" } { $Sync.Exit }
    Write-Log "已下载 $label（$used）"
    $file
}
function Install-Plugin([string]$file, [string]$dir) { $d = Join-Path $dir 'plugins'; [void](New-Item -ItemType Directory $d -Force); Copy-Item -LiteralPath $file $d -Force }

# ---------- 改文件 ----------
# 内容有变才写，第一次改动前留备份
function Save-Text([string]$file, [string]$text, $encoding = $NoBom) {
    if (Test-Path -LiteralPath $file) {
        if ([IO.File]::ReadAllText($file, $encoding) -ceq $text) { return }
        if (-not (Test-Path -LiteralPath "$file.部署前")) { Copy-Item -LiteralPath $file "$file.部署前" }
    } else { [void](New-Item -ItemType Directory (Split-Path $file) -Force) }
    [IO.File]::WriteAllText($file, $text, $encoding); $script:Changed = $true
}
function Set-TomlValue([string]$toml, [string]$key, [string]$value) {
    $re = [regex]"(?m)^$([regex]::Escape($key))[ \t]*=[^\r\n]*"
    if ($re.IsMatch($toml)) { $re.Replace($toml, "$key = $value".Replace('$', '$$'), 1) } else { "$key = $value`n$toml" }
}
# 新子服的编号要能在 /server 命令里打出来：常见中文名换成英文，别的中文名用“s 加端口”
function Get-NewId([string]$folder, [int]$port) {
    if ($folder -match '^[\w.-]+$' -and $folder -match '^[\x00-\x7f]+$') { return $folder }
    $hit = $Names.Keys | Where-Object { $_ -ne 'hub' -and $Names[$_] -replace '\s|服$', '' -eq ($folder -replace '\s|服$', '') } | Sort-Object | Select-Object -First 1
    if ($hit) { $hit } else { "s$port" }
}
function Test-Udp([int]$port) { [bool](netstat -ano -p UDP | Where-Object { $_ -match "^\s*UDP\s+\S+:$port\s" }) }
function Get-FreePort([int]$from, $used) { $ports = Get-Listeners; while ($used[$from] -or $ports.ContainsKey($from)) { $from++ }; $from }
function New-StartBat([string]$dir, [string]$title, [string]$jar, [string]$memory, [string]$flags, [string]$after, [int]$java = 0) {
    $up = if ((Split-Path $dir) -eq (Join-Path $Root 'servers')) { '..\..\' } else { '' }
    # 旧版本的核心用自己的 Java，find-java.bat 看到 JAVA 已经指定就不再找
    $own = if ($java) { "set `"JAVA=%~dp0${up}deploy\java\$java\bin\java.exe`"`n" } else { '' }
    $text = @"
@echo off
title $title
cd /d "%~dp0"
${own}call "%~dp0${up}deploy\find-java.bat" || (pause & exit /b 1)

rem 内存大小可以在 JMSL 的“性能”页修改
set MEM=$memory

:loop
"%JAVA%" -Xms%MEM% -Xmx%MEM% $flags -Dfile.encoding=UTF-8 -jar "$jar"$after
rem 部署器和网页控制台发来的指令：.panel-stop 关闭后不再重启，.panel-restart 立即重启
if exist "%~dp0.panel-stop" (del "%~dp0.panel-stop" & exit /b 0)
if exist "%~dp0.panel-restart" (del "%~dp0.panel-restart" & goto loop)
echo.
choice /t 10 /d Y /m "已停止，10 秒后自动重启。按 N 退出，按 Y 立即重启"
if errorlevel 2 exit /b 0
goto loop
"@
    [IO.File]::WriteAllText((Join-Path $dir 'run.bat'), (($text -replace "`r?`n", "`r`n") + "`r`n"), $Gbk)
}
$GameFlags = '-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch -XX:G1NewSizePercent=30 -XX:G1MaxNewSizePercent=40 -XX:G1HeapRegionSize=8M -XX:G1ReservePercent=20 -XX:G1HeapWastePercent=5 -XX:G1MixedGCCountTarget=4 -XX:InitiatingHeapOccupancyPercent=15 -XX:G1MixedGCLiveThresholdPercent=90 -XX:SurvivorRatio=32 -XX:+PerfDisableSharedMem -XX:MaxTenuringThreshold=1'
$ProxyFlags = '-XX:+UseG1GC -XX:G1HeapRegionSize=4M -XX:+UnlockExperimentalVMOptions -XX:+ParallelRefProcEnabled -XX:+AlwaysPreTouch -XX:MaxInlineLevel=15'

# ---------- 环境 ----------
function Find-Java {
    if (-not (Test-Path -LiteralPath (Join-Path $Here 'find-java.bat'))) { return }
    $java = cmd /c "call `"$Here\find-java.bat`" >nul && call echo %JAVA%"
    if ($LASTEXITCODE -eq 0 -and $java -and $java -notmatch '%JAVA%') { ($java | Select-Object -Last 1).Trim() }
}
# 装 Java、数据库和放行防火墙都要管理员权限，集中在一个窗口里做，只弹一次授权
function Test-Setup {
    $done = Join-Path $Here '.setup-done'; $script = Join-Path $Here 'setup-server.ps1'
    if (-not (Test-Path -LiteralPath $script)) { Set-Detail '没有带安装脚本，跳过'; return 'skip' }
    $db = Test-WantsDatabase
    if ((Test-Path -LiteralPath $done) -and (Find-Java) -and (-not $db -or (Test-Path -LiteralPath (Join-Path $Here '.db-password')))) { Set-Detail '已部署'; return }
    Set-Detail "要安装 Java$(if ($db) { '、数据库' })并放行防火墙。请在弹出的授权窗口点`“是`”"
    $ports = "-JavaPort $((@(Get-Services | Where-Object Kind -eq 'proxy') + @([pscustomobject]@{ Port = 25565 }))[0].Port) -BedrockPort $(Get-BedrockPort)$(if (-not $db) { ' -NoDatabase' })"
    Remove-Item -LiteralPath $done -ErrorAction SilentlyContinue
    try { Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Launched $ports" } catch { throw '你取消了管理员授权，没有安装。再点一次可以重试' }
    if (-not (Test-Path -LiteralPath $done)) { throw '安装没有完成，请看安装窗口里的报错' }
}
function Test-Java {
    if (-not (Test-Path -LiteralPath (Join-Path $Here 'find-java.bat'))) { Set-Detail '用启动脚本自己指定的 Java'; return 'skip' }
    $java = Find-Java
    if (-not $java) { throw '没找到合适的 Java。删除 deploy\.setup-done 后重新打开部署器可以自动安装' }
    $i = New-Object Diagnostics.ProcessStartInfo $java, '-version'
    $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($i); Set-Detail $p.StandardError.ReadLine(); $p.WaitForExit()
}
# 有插件配置成了 PostgreSQL，或带了要导入的数据，才需要装数据库
function Test-WantsDatabase {
    if (Test-Path -LiteralPath (Join-Path $Here $Brand.Dump)) { return $true }
    foreach ($d in @(Get-Backends | ForEach-Object Dir) + @(Get-ProxyDir) | Where-Object { $_ }) {
        foreach ($f in 'LuckPerms', 'AuthMe', 'HuskHomes') { $c = Join-Path $d "plugins\$f\config.yml"; if ((Test-Path -LiteralPath $c) -and [IO.File]::ReadAllText($c) -match '(?mi)^\s*(storage-method|backend|type):\s*["'']?postgres') { return $true } }
    }
    $false
}

# ---------- 部署 ----------
# 找出要接入的子服，分配端口。大厅排第一
function Get-Plan {
    $list = @(foreach ($b in Get-Backends | Where-Object { (Split-Path $_.Dir) -eq (Join-Path $Root 'servers') -or $_.Joined }) { [pscustomobject]@{ Id = $b.Id; Dir = $b.Dir; Port = $b.Port; Joined = $b.Joined; New = $false; Core = $null } }) +
        @(foreach ($d in Get-Fresh) { [pscustomobject]@{ Id = ''; Dir = $d; Port = 0; Joined = $false; New = $true; Core = $null } })
    if (-not $list) { throw '没有找到子服。先新建一个服务器，或把现有的子服文件夹放进 servers' }
    foreach ($s in $list) {
        $n = Split-Path $s.Dir -Leaf; $s.Core = Get-Core $s.Dir
        if (-not $s.Core -and -not $s.Joined) { throw "$n 里没有认出服务端核心（.jar），请放一个 Paper、Purpur 或 Leaf" }
        if ($s.Core.Problem) { throw "${n}：$($s.Core.Problem)" }
    }
    @($list | Where-Object { (Split-Path $_.Dir -Leaf) -in 'lobby', 'hub' }) + @($list | Where-Object { (Split-Path $_.Dir -Leaf) -notin 'lobby', 'hub' })
}
function Set-Ports($list, [int]$proxyPort) {
    $ports = Get-Listeners; $used = @{ $proxyPort = $true }
    # 已经接好的和正在运行的先占住自己的端口，其余重复的往后排
    foreach ($s in $list | Sort-Object { -not ($_.Port -and $ports.ContainsKey($_.Port)) }, { -not $_.Joined }, { [array]::IndexOf($list, $_) }) {
        if (-not $s.Port -or $used[$s.Port]) { $s.Port = Get-FreePort 30066 $used }
        $used[$s.Port] = $true
    }
    foreach ($s in $list | Where-Object { -not $_.Id -or -not $_.Joined }) { $s.Id = Get-NewId (Split-Path $s.Dir -Leaf) $s.Port }
}
function Install-Proxy($list, [string]$proxy) {
    $file = Join-Path $proxy 'velocity.toml'; $new = -not (Test-Path -LiteralPath $file)
    $jar = Get-ChildItem -LiteralPath $proxy -Filter 'velocity*.jar' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
    if (-not $jar) { $got = Get-Component 'velocity' 'Velocity'; Copy-Item -LiteralPath $got $proxy; $jar = Join-Path $proxy (Split-Path $got -Leaf) }
    $toml = if ($new) { Read-Jar $jar 'default-velocity.toml' } else { [IO.File]::ReadAllText($file) }
    if (-not $toml) { throw "$(Split-Path $jar -Leaf) 里没有默认配置，不像是 Velocity" }
    $main = $list[0]
    if ($new) {
        # 有登录插件说明要让离线玩家进，否则打开正版验证，免得别人冒名顶替管理员
        $login = @(Get-PluginNames $main.Dir) + @(Get-PluginNames $proxy) | Where-Object { $_ -match '^(authme|librelogin|librepremium|nlogin|limboauth|jpremium|openlogin|catseedlogin)' } | Select-Object -First 1
        $toml = Set-TomlValue $toml 'bind' "`"0.0.0.0:$($script:NewProxyPort)`""
        $toml = Set-TomlValue $toml 'online-mode' $(if ($login) { 'false' } else { 'true' })
        $toml = [regex]::Replace($toml, '(?ms)^\[forced-hosts\].*?(?=^\[|\z)', "[forced-hosts]`n`n")
        $toml = [regex]::Replace($toml, '(?ms)^\[servers\].*?(?=^\[|\z)', "[servers]`ntry = [`n    `"$($main.Id)`"`n]`n`n")
    }
    $toml = Set-TomlValue $toml 'player-info-forwarding-mode' '"modern"'
    # 把还没登记的子服加到 try 前面
    $have = Get-TomlServers $toml
    $add = foreach ($s in $list | Where-Object { $have.Local[$_.Id] -ne $_.Port }) {
        if ($have.All -contains $s.Id) { $toml = [regex]::Replace($toml, "(?m)^([ \t]*[`"']?$([regex]::Escape($s.Id))[`"']?[ \t]*=[ \t]*)[`"'][^`"'\r\n]*:\d+[`"']", "`${1}`"127.0.0.1:$($s.Port)`"") } else { "`"$($s.Id)`" = `"127.0.0.1:$($s.Port)`"`n" }
    }
    if ($add) { $toml = ([regex]'(?m)^[ \t]*\[servers\][^\n]*\n').Replace($toml, { param($m) $m.Value + (-join $add) }, 1) }
    # 刚接上的大厅要排在进服顺序的最前面
    if (-not $new -and -not $main.Joined -and $have.Try -notcontains $main.Id) { $toml = ([regex]'(?m)^([ \t]*try[ \t]*=[ \t]*\[)').Replace($toml, "`${1}`"$($main.Id)`"$(if ($have.Try) { ', ' })", 1) }
    Save-Text $file $toml
    $secret = Join-Path $proxy $(if ($toml -match '(?m)^forwarding-secret-file\s*=\s*"([^"]+)"') { $Matches[1] } else { 'forwarding.secret' })
    if (-not (Test-Path -LiteralPath $secret) -or -not [IO.File]::ReadAllText($secret).Trim()) { [IO.File]::WriteAllText($secret, (New-Password 32), $NoBom) }
    if (-not (Get-StartBat $proxy)) { New-StartBat $proxy 'Velocity' (Split-Path $jar -Leaf) '1536M' $ProxyFlags ''; [void](Edit-Tuning { param($t) if ($t.Auto -notcontains 'proxy') { $t.Auto = @($t.Auto) + 'proxy' } }) }
    @{ Secret = [IO.File]::ReadAllText($secret).Trim(); Online = $toml -match '(?m)^online-mode\s*=\s*true'; Login = $login; New = $new }
}
function Install-ProxyPlugins([string]$proxy, [bool]$bedrock) {
    $have = @(Get-PluginNames $proxy); $added = @()
    $own = Join-Path $Source 'JinkraConsole.jar'
    if (-not ($have -match '^jinkra-?console$') -and (Test-Path -LiteralPath $own)) { Install-Plugin $own $proxy; $added += 'JinkraConsole' }
    if ($bedrock) {
        foreach ($p in @('geyser', 'Geyser'), @('floodgate', 'Floodgate')) { if ($have -notcontains $p[0]) { Install-Plugin (Get-Component $p[0] $p[1]) $proxy; $added += $p[1] } }
        $f = Join-Path $proxy 'plugins\Geyser-Velocity\config.yml'
        if (-not (Test-Path -LiteralPath $f)) { $port = 19132; while (Test-Udp $port) { $port++ }; Save-Text $f "bedrock:`n  address: 0.0.0.0`n  port: $port`n  clone-remote-port: false`njava:`n  auth-type: floodgate`n" }
    }
    $added
}
# 让子服只接受代理转来的玩家
function Set-Forwarding($s, $link) {
    $on = "$([bool]$link.Online)".ToLower(); $secret = $link.Secret.Replace("'", "''")
    if ($s.Core.Number -and $s.Core.Number -lt [version]'1.19') {
        $f = Join-Path $s.Dir 'paper.yml'; $block = "  velocity-support:`n    enabled: true`n    online-mode: $on`n    secret: '$secret'`n"
        $re = [regex]'(?m)^  velocity-support:[^\n]*\n(?:    [^\n]*(?:\n|\z))*'; $parent = 'settings'
    } else {
        $f = Join-Path $s.Dir 'config\paper-global.yml'; $block = "  velocity:`n    enabled: true`n    online-mode: $on`n    secret: '$secret'`n"
        $re = [regex]'(?m)^  velocity:[^\n]*\n(?:    [^\n]*(?:\n|\z))*'; $parent = 'proxies'
    }
    $t = if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f) } else { '' }
    $old = $re.Match($t).Value; $was = foreach ($k in 'enabled', 'online-mode', 'secret') { Get-Yaml $old $k }
    if ($old -and ($was -join "`n") -ceq (@('true', $on, $link.Secret) -join "`n")) { return }
    $safe = $block.Replace('$', '$$')
    $t = if ($old) { $re.Replace($t, $safe, 1) } elseif ($t -match "(?m)^${parent}:") { ([regex]"(?m)^${parent}:[^\n]*\n").Replace($t, "${parent}:`n$safe", 1) } else { $t + $(if ($t -and -not $t.EndsWith("`n")) { "`n" }) + "${parent}:`n$block" }
    Save-Text $f $t
}
function Install-Backend($s, $link, [int]$count) {
    $script:Changed = $false; $said = @()
    $running = -not $s.New -and (Get-Listeners).ContainsKey($s.Port)
    $props = Join-Path $s.Dir 'server.properties'
    if ((Test-Path -LiteralPath $props) -and -not (Test-Path -LiteralPath "$props.部署前")) { $keep = [IO.File]::ReadAllBytes($props) }
    if (Set-Props $s.Dir ([ordered]@{ 'server-port' = $s.Port; 'server-ip' = '127.0.0.1'; 'online-mode' = 'false'; 'enforce-secure-profile' = 'false'; 'prevent-proxy-connections' = 'false' })) { $script:Changed = $true; if ($keep) { [IO.File]::WriteAllBytes("$props.部署前", $keep) } }
    Enable-Rcon $s.Dir $s.Port
    Set-Forwarding $s $link
    $f = Join-Path $s.Dir 'spigot.yml'
    if (Test-Path -LiteralPath $f) { Save-Text $f ([regex]::Replace([IO.File]::ReadAllText($f), '(?m)^(  bungeecord:[ \t]*)true', '${1}false')) }
    $f = Join-Path $s.Dir 'eula.txt'
    if (-not (Test-Path -LiteralPath $f) -or [IO.File]::ReadAllText($f) -notmatch '(?m)^\s*eula\s*=\s*true') { [IO.File]::WriteAllText($f, "eula=true`r`n", $NoBom) }
    $auto = $s.New -or -not (Get-StartBat $s.Dir)
    if (-not (Get-StartBat $s.Dir)) { New-StartBat $s.Dir $s.Id $s.Core.Jar '2G' $GameFlags ' nogui' (Get-ServerJava $s.Core.Number) }
    Add-GameFile $s.Dir (Join-Path $s.Dir $s.Core.Jar)
    if ($auto) {
        $id = $s.Id; [void](Edit-Tuning { param($t) if ($t.Auto -notcontains $id) { $t.Auto = @($t.Auto) + $id } })
        $d = Optimize-Backend $s $count ($s.Id -eq $script:Plan[0].Id); $script:Changed = $true; $said += "视距 $($d.View)，模拟距离 $($d.Simulation)"
    }
    $have = @(Get-PluginNames $s.Dir)
    foreach ($p in 'ViaVersion', 'ViaBackwards') { if ($have -notcontains $p.ToLower()) { Install-Plugin (Get-Component $p $p) $s.Dir; $script:Changed = $true } }
    Set-Detail "$(if ($s.Core.Version) { "$($s.Core.Version)，" })端口 $($s.Port)$(if ($said) { '，' + ($said -join '，') })$(if ($running -and $script:Changed) { '，重启它以后生效' })"
    if ($have -contains 'authme' -and $have -notcontains 'authmevelocity' -and -not $link.Online) { Write-Log "$($s.Id) 装了 AuthMe 但没有 AuthMeVelocity，没登录的人可能用 /server 去别的子服" 'error'; Send-Toast '大厅只有 AuthMe、没有 AuthMeVelocity：没登录的人可能去别的子服。建议代理和子服都装上它' $true }
}
function Invoke-Deploy {
    $first = Add-Step '检查子服'
    $script:Plan = $null
    Invoke-Step $first {
        $script:Plan = @(Get-Plan); $script:ProxyDir = Get-ProxyDir
        $script:NewProxyPort = if ($script:ProxyDir) { Get-ProxyPort (Get-Toml $script:ProxyDir) } else {
            $hog = $script:Plan | Where-Object { $_.Port -eq 25565 -and (Get-Listeners).ContainsKey(25565) } | Select-Object -First 1
            if ($hog) { throw "$(Split-Path $hog.Dir -Leaf) 正在占用 25565 端口，先把它关掉再部署" }
            Get-FreePort 25565 @{}
        }
        if ($script:ProxyDir -and (Get-Toml $script:ProxyDir) -notmatch '(?mi)^player-info-forwarding-mode\s*=\s*"modern"') {
            $far = @((Get-TomlServers (Get-Toml $script:ProxyDir)).All | Where-Object { $_ -notin $script:Plan.Id })
            if ($far) { throw "代理现在用的不是 modern 转发，改了会让不在这里的子服（$($far -join '、')）连不上。请先手动处理" }
        }
        Set-Ports $script:Plan $script:NewProxyPort
        # 新放进来的子服里也可能有大厅，排到最前面
        $main = 'lobby', 'hub' | ForEach-Object { $w = $_; $script:Plan | Where-Object Id -eq $w } | Select-Object -First 1
        if ($main) { $script:Plan = @($main) + @($script:Plan | Where-Object { $_ -ne $main }) }
        Set-Detail "$($script:Plan.Count) 个：$((@($script:Plan | ForEach-Object { if ($Names[$_.Id]) { $Names[$_.Id] } else { Split-Path $_.Dir -Leaf } })) -join '、')$(if (-not $main) { "。没有叫 lobby 的文件夹，先把 $(Split-Path $script:Plan[0].Dir -Leaf) 当作大厅" })"
    }
    $steps = @{ Proxy = Add-Step '配置代理'; Plugins = Add-Step '基岩版互通' }
    $rest = @(foreach ($s in $script:Plan) { @{ Step = Add-Step "配置$(if ($Names[$s.Id]) { $Names[$s.Id] } else { Split-Path $s.Dir -Leaf })"; Svc = $s } })
    $setup = Add-Step '安装环境'; $java = Add-Step '检查 Java'; $db = Add-Step '数据库'; $share = Add-Step '分配内存'
    $proxy = if ($script:ProxyDir) { $script:ProxyDir } else { $Root }
    $alive = $script:ProxyDir -and (Test-Port $script:NewProxyPort)
    Invoke-Step $steps.Proxy {
        $script:Link = Install-Proxy $script:Plan $proxy
        Set-Detail "端口 $($script:NewProxyPort)$(if ($script:Link.New) { if ($script:Link.Online) { '，已打开正版验证。要让离线玩家进，先在大厅装登录插件' } else { "，离线玩家也能进，由 $($script:Link.Login) 登录" } })"
    }
    Invoke-Step $steps.Plugins {
        $script:Added = @(Install-ProxyPlugins $proxy $true)
        Set-Detail "端口 $(Get-BedrockPort)$(if ($script:Added -and $alive) { '，重启代理以后生效' })"
    }
    foreach ($r in $rest) { Invoke-Step $r.Step { Install-Backend $r.Svc $script:Link $script:Plan.Count } }
    $run = @(foreach ($s in Get-Services | Where-Object { $_.Kind -ne 'backend' -or $_.Joined }) { @{ Step = Add-Step "启动$($s.Name)"; Svc = $s } })
    Invoke-Step $setup { Test-Setup }
    Invoke-Step $java { Test-Java }
    Invoke-Step $db { Start-Database }
    if ($alive) { try { Send-ProxyCommand 'velocity reload' } catch { Send-Toast '代理正在运行，重启代理后新子服才能进' } }
    Invoke-Step $share {
        $all = @(Get-Services | Where-Object { $_.Kind -ne 'console' }); Update-AutoMemory $all; $m = Get-Machine; $w = Read-Waiting
        Set-Detail ((@("CPU 单核$(@('', '偏慢', '中等', '较快')[$m.Grade])") + @($all | ForEach-Object { "$($_.Name) $(if ($w.ContainsKey($_.Id)) { $w[$_.Id] } else { Get-RunMemory $_.Dir }) GB" })) -join '，')
    }
    foreach ($r in $run) { Invoke-Step $r.Step { Start-Server $r.Svc } -Optional:($r.Svc.Kind -eq 'console') }
    Write-Log "部署完成：$($script:Plan.Id -join '、')"
}
