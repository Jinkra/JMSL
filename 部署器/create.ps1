# 新建服务器：选好核心、版本和设置，自动下载并建好文件夹。由 core.ps1 加载。
# 版本和校验值只问官方：Paper 用 PaperMC 接口，Purpur 用 PurpurMC 接口，Leaf 用它在 GitHub 的发行版。文件本身走最快的线路，见 lines.ps1。

# ---------- 核心 ----------
$Oldest = [version]'1.18.2'
function Select-Versions($all) { @($all | Where-Object { $_ -match '^\d+(\.\d+)+$' -and [version]$_ -ge $Oldest } | Sort-Object { [version]$_ } -Descending) }
# GitHub 每个网络每小时只让查 60 次，查到的留半小时，列版本和下载只算一次
function Get-LeafReleases {
    if (-not $Sync.Leaf -or $Sync.Leaf.At -lt (Get-Date).AddMinutes(-30)) {
        try { $all = @(Get-Json 'https://api.github.com/repos/Winds-Studio/Leaf/releases?per_page=30' | ForEach-Object { $_ }) }
        catch { throw $(if ("$_" -match 'rate limit') { 'GitHub 限制了这个网络的查询次数，过一会儿再试，或先选 Paper、Purpur' } else { $_ }) }
        $Sync.Leaf = @{ At = Get-Date; List = @($all | Where-Object { $_.tag_name -match '^ver-\d' -and -not $_.prerelease }) }
    }
    $Sync.Leaf.List
}
function Find-LeafFile($release) { @($release.assets | Where-Object { $_.name -match '^leaf-[\d.]+(-\d+)?\.jar$' -and $_.digest -match '^sha256:[0-9a-f]{64}$' })[0] }
# 能选的版本，新的在前
function Get-CoreVersions([string]$type) {
    switch ($type) {
        'paper' {
            $all = Select-Versions ((Get-Json 'https://fill.papermc.io/v3/projects/paper').versions.PSObject.Properties | ForEach-Object { $_.Value })
            # 刚出的版本可能只有测试版，不列出来
            $new = @($all | Select-Object -First 3 | Where-Object { try { (Get-Json "https://fill.papermc.io/v3/projects/paper/versions/$_/builds/latest").channel -in 'STABLE', 'RECOMMENDED' } catch { $false } })
            $new + @($all | Select-Object -Skip 3)
        }
        'purpur' { Select-Versions (Get-Json 'https://api.purpurmc.org/v2/purpur').versions }
        'leaf' { Select-Versions (Get-LeafReleases | Where-Object { Find-LeafFile $_ } | ForEach-Object { $_.tag_name.Substring(4) }) }
        default { throw "不认识的核心 $type" }
    }
}
function Find-Core([string]$type, [string]$version) {
    if ($version -notmatch '^\d+(\.\d+)+$') { throw '版本号不对' }
    switch ($type) {
        'paper' {
            $b = Get-Json "https://fill.papermc.io/v3/projects/paper/versions/$version/builds/latest"; $f = $b.downloads.'server:default'
            if ($b.channel -notin 'STABLE', 'RECOMMENDED') { throw "$version 还只有测试版，请选低一点的版本" }
            return @{ File = $f.name; Url = $f.url; Hash = $f.checksums.sha256 }
        }
        'purpur' {
            $b = Get-Json "https://api.purpurmc.org/v2/purpur/$version/latest"
            if ($b.result -ne 'SUCCESS') { throw "$version 的最新一版没有构建成功，请换个版本" }
            return @{ File = "purpur-$version-$($b.build).jar"; Url = "https://api.purpurmc.org/v2/purpur/$version/$($b.build)/download"; Hash = $b.md5 }
        }
        'leaf' {
            $f = Find-LeafFile (Get-LeafReleases | Where-Object tag_name -eq "ver-$version" | Select-Object -First 1)
            if (-not $f) { throw "没找到 Leaf $version" }
            return @{ File = $f.name; Url = $f.browser_download_url; Hash = $f.digest.Substring(7) }
        }
    }
    throw "不认识的核心 $type"
}
function Get-CoreFile([string]$type, [string]$version) {
    $label = "$($CoreNames[$type]) $version"
    try { Set-Detail "查询 $label"; Save-Download (Find-Core $type $version) $label } catch { throw "$label 下载失败：$($_.Exception.Message)" }
}
# 核心第一次启动要用原版服务端，自己只会从 Mojang 慢慢下。先用最快的线路下好放进 cache，它核对后直接用。没下成不要紧，核心会自己再下
function Add-GameFile([string]$dir, [string]$jar) {
    $t = Read-Jar $jar 'META-INF/download-context'
    if ($t -notmatch '^([0-9a-f]{64})\s+(https://piston-data\.mojang\.com/\S+)\s+(mojang_([\w.-]+)\.jar)\s*$') { return }
    $hash, $url, $name, $v = $Matches[1..4]; $to = Join-Path $dir "cache\$name"
    if ((Test-Path -LiteralPath (Join-Path $dir "versions\$v")) -or ((Test-Path -LiteralPath $to) -and (Test-Hash $to $hash))) { return }
    try {
        $got = Save-Download @{ File = $name; Url = $url; Hash = $hash } "Minecraft $v 服务端"
        [void](New-Item -ItemType Directory (Split-Path $to) -Force); Copy-Item -LiteralPath $got $to -Force
    } catch { if ($Sync.Exit) { throw }; Write-Log "Minecraft $v 服务端没有提前下好，首次启动时核心会自己下载：$($_.Exception.Message)" }
}
$CoreNames = @{ paper = 'Paper'; purpur = 'Purpur'; leaf = 'Leaf' }
# 版本列表线程：界面选了哪种核心就查哪种，单独一个线程，网络慢时不影响别的
function Start-Cores {
    while (-not $Sync.Exit) {
        $type = $Sync.CoreAsk
        if ($type) {
            $Sync.CoreAsk = ''
            $Sync.Cores[$type] = try { $v = @(Get-CoreVersions $type); if (-not $v) { throw '官方接口没有返回版本' }; @{ State = 'ok'; List = $v } } catch { @{ State = 'failed'; Text = $_.Exception.Message } }
        }
        Start-Sleep -Milliseconds 150
    }
}

# ---------- Java ----------
# 旧版本的核心不认太新的 Java。返回要单独准备的大版本，0 表示用系统里的 Java 25
function Get-JavaNeed($number) {
    if (-not $number -or $number -lt [version]'1.18' -or $number -ge [version]'1.21.11') { 0 } elseif ($number -lt [version]'1.20.5') { 17 } else { 21 }
}
# 免安装的 Java 放在 deploy\java\版本，只给需要的子服用，不改系统设置
function Get-ServerJava($number) {
    $v = Get-JavaNeed $number; if (-not $v) { return 0 }
    $dir = Join-Path $Here "java\$v"
    if (Test-Path -LiteralPath (Join-Path $dir 'bin\java.exe')) { return $v }
    try {
        Set-Detail "查询 Java $v"
        $p = @(Get-Json "https://api.adoptium.net/v3/assets/latest/$v/hotspot?architecture=x64&image_type=jre&os=windows&vendor=eclipse" | ForEach-Object { $_ })[0].binary.package
        $zip = Save-Download @{ File = $p.name; Url = $p.link; Hash = $p.checksum } "Java $v"
        Set-Detail "解压 Java $v"
        $tmp = Join-Path $Here "java\.$v"; if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $tmp)
        $in = Get-ChildItem -LiteralPath $tmp -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\java.exe') } | Select-Object -First 1
        if (-not $in) { throw '压缩包里没有 java.exe' }
        if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
        Move-Item -LiteralPath $in.FullName $dir; Remove-Item -LiteralPath $tmp, $zip -Recurse -Force
        $v
    } catch { throw "Java $v 准备失败：$($_.Exception.Message)" }
}

# ---------- 新建 ----------
# 名字就是 servers 里的文件夹名。返回哪里不对，没问题时返回空
function Test-NewName([string]$name) {
    if (-not $name) { '先起个名字' }
    elseif ($name -notmatch '^[\w-]{1,24}$') { '只能用中文、字母、数字、_ 和 -，最多 24 个字' }
    elseif ($name -match '^(proxy|console|con|nul|aux|prn|(com|lpt)\d)$') { '这个名字留给系统用了，换一个' }
    elseif (Test-Path -LiteralPath (Join-Path $Root "servers\$name")) { '已经有同名的子服了' }
}
# 属性文件里的中文要写成 \uXXXX
function ConvertTo-PropText([string]$s) { -join ($s.ToCharArray() | ForEach-Object { if ([int]$_ -gt 126 -or [int]$_ -lt 32) { '\u{0:x4}' -f [int]$_ } elseif ($_ -eq '\') { '\\' } else { $_ } }) }
function Get-NewProps($n, [int]$port) {
    $p = [ordered]@{
        'server-port' = $port; 'server-ip' = '127.0.0.1'; 'gamemode' = $n.Mode; 'difficulty' = $n.Difficulty; 'max-players' = [int]$n.Players
        'level-type' = "minecraft\:$($n.World)"; 'level-seed' = ConvertTo-PropText $n.Seed; 'allow-flight' = "$([bool]$n.Fly)".ToLower(); 'white-list' = "$([bool]$n.White)".ToLower()
    }
    if ($n.World -eq 'flat') { $p['generate-structures'] = 'false' }
    $p
}
function Invoke-Create($n) {
    $a = Add-Step '下载核心'; $b = Add-Step '准备 Java'; $c = Add-Step "新建 $($n.Name)"
    $script:New = @{}
    Invoke-Step $a {
        $bad = Test-NewName $n.Name; if ($bad) { throw $bad }
        $script:New.Jar = Get-CoreFile $n.Core $n.Version; Set-Detail (Split-Path $script:New.Jar -Leaf)
    }
    Invoke-Step $b {
        $script:New.Java = Get-ServerJava ([version]$n.Version)
        if ($script:New.Java) { Set-Detail "Java $($script:New.Java)，只给这个版本的子服用" } else { Set-Detail '用系统里的 Java 25，没有时部署会自动安装'; 'skip' }
    }
    Invoke-Step $c {
        $dir = Join-Path $Root "servers\$($n.Name)"; $used = @{}; foreach ($s in Get-Services) { $used[$s.Port] = $true }
        $port = Get-FreePort 30066 $used
        [void](New-Item -ItemType Directory $dir)
        try {
            [void](Set-Props $dir (Get-NewProps $n $port))
            Copy-Item -LiteralPath $script:New.Jar $dir
            Add-GameFile $dir $script:New.Jar
            # 手动定了内存就现在写好启动脚本；自动的留给一键部署去分配
            if ($n.Memory) { New-StartBat $dir $n.Name (Split-Path $script:New.Jar -Leaf) "$($n.Memory)G" $GameFlags ' nogui' $script:New.Java }
        } catch { $why = $_.Exception.Message; Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue; throw $why }
        Set-Detail "servers\$($n.Name)，端口 $port"
        Write-Log "新建子服 $($n.Name)：$($CoreNames[$n.Core]) $($n.Version)"
    }
    if ($n.Deploy) { Invoke-Deploy }
}

# ---------- 启动失败的原因 ----------
# 只看这次启动写的日志，认出常见的几种，说清楚怎么办
$FailHints = @(
    @('FAILED TO BIND TO PORT|Address already in use', '端口被别的程序占用了，先关掉占用它的程序'),
    @('UnsupportedClassVersionError|more recent version of the Java|Unsupported Java detected|requires running the server with Java', 'Java 版本和这个核心或插件对不上'),
    @('OutOfMemoryError|Could not reserve enough space|insufficient memory', "内存不够，到`“性能`”页调小，或先关掉别的子服"),
    @('session\.lock|already locked', '存档正被另一个服务端使用，先关掉它'),
    @('newer version of [Mm]inecraft', '存档来自更新的游戏版本，不能用旧核心打开'),
    @('need to agree to the EULA', "还没有同意 Minecraft 最终用户许可协议，点一次`“一键部署`”即可"),
    @('No space left|磁盘空间不足|not enough space on the disk', '磁盘满了')
)
function Get-FailHint([string]$dir, [datetime]$since) {
    $f = Join-Path $dir 'logs\latest.log'
    if (-not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).LastWriteTime -lt $since) { return '。请看它的日志' }
    $t = (Read-Lines $f | Select-Object -Last 400) -join "`n"
    foreach ($h in $FailHints) { if ($t -match $h[0]) { return "：$($h[1])" } }
    '。请看它的日志'
}
