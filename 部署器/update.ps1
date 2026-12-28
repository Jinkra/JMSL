# 检查更新：从 GitHub 的发行版找新版，自动下载并核对 SHA-256，用户点“更新”才安装。由 core.ps1 加载。
# 只换部署器和控制面板的程序，不碰子服、代理和任何设置。换之前留一份在 deploy\上一版，中途失败会换回来。

# 发新版时改这里，工具\pack-release.py 会核对
$Version = '1.3.2'
$Repo = 'Jinkra/JMSL'

# ---------- 检查和下载 ----------
function Get-ReleaseFile([string]$url, [string]$file) { Invoke-WebRequest $url -OutFile $file -UseBasicParsing -UserAgent $Agent -TimeoutSec 60 }
# 先读发行版附带的 latest.json，格式和接口一样。接口每个 IP 每小时只能查 60 次，共用代理的人很容易用完，只在读不到文件时才用
function Get-Release {
    $f = Join-Path $Here 'cache\latest.json'; [void](New-Item -ItemType Directory (Split-Path $f) -Force)
    try { Get-ReleaseFile "https://github.com/$Repo/releases/latest/download/latest.json" $f; return [IO.File]::ReadAllText($f) | ConvertFrom-Json } catch {}
    try { Get-Json "https://api.github.com/repos/$Repo/releases/latest" }
    catch { throw $(if ("$_" -match 'rate limit') { 'GitHub 限制了这个网络的查询次数，过一会儿再试' } else { "连不上 GitHub（$($_.Exception.Message)）" }) }
}
# 更新说明里“改动”那一节的要点，去掉 Markdown 记号。太长就截断
function Get-Changes([string]$body) {
    $part = if ($body -match '(?ms)^## 改动\s*$(.*?)(?=^## |\z)') { $Matches[1] } else { $body }
    $all = foreach ($m in [regex]::Matches($part, '(?m)^[-*] +(.+?)\s*$')) { '· ' + ($m.Groups[1].Value -replace '\[([^\]]*)\]\([^)]*\)', '$1' -replace '\*\*|`', '') }
    $said = ''; foreach ($l in $all) { if ($said.Length + $l.Length -gt 420) { $said += "`n· ……"; break }; $said += "$(if ($said) { "`n" })$l" }
    $said
}
# 查最新的正式版，比现在新就下载好。返回放进 $Sync.Update 的状态
function Find-Update {
    $r = Get-Release; $v = "$($r.tag_name)" -replace '^v', ''
    if ($v -notmatch '^\d+\.\d+\.\d+$') { throw 'GitHub 返回的内容不对' }
    if ([version]$v -le [version]$Version) { return @{ State = 'latest'; Version = $v } }
    $a = @($r.assets | Where-Object { $_.name -eq "JMSL-$v.zip" })[0]
    if (-not $a -or $a.digest -notmatch '^sha256:([0-9a-fA-F]{64})$') { throw "$v 还没有可以下载的安装包" }
    $hash = $Matches[1]
    if ($a.browser_download_url -notlike "https://github.com/$Repo/releases/download/*") { throw '下载地址不是官方仓库' }
    $cache = Join-Path $Here 'cache'; [void](New-Item -ItemType Directory $cache -Force); $file = Join-Path $cache $a.name
    if (-not (Test-Path -LiteralPath $file) -or (Get-FileHash -LiteralPath $file).Hash -ne $hash) {
        if ($Sync.Update.State -ne 'ready') { $Sync.Update = @{ State = 'loading'; Version = $v } }
        foreach ($n in 1..3) { try { Get-ReleaseFile $a.browser_download_url "$file.part"; break } catch { if ($n -eq 3 -or $Sync.Exit) { throw }; Start-Sleep -Seconds 2 } }
        if ((Get-FileHash -LiteralPath "$file.part").Hash -ne $hash) { Remove-Item -LiteralPath "$file.part"; throw '安装包校验不对，可能没下载完整' }
        Move-Item -LiteralPath "$file.part" $file -Force
        Write-Log "已下载新版 $v"
    }
    @{ State = 'ready'; Version = $v; File = $file; Hash = $hash; Changes = Get-Changes $r.body; Page = "https://github.com/$Repo/releases/tag/v$v" }
}
# 更新线程：打开时查一次，之后每 6 小时一次，失败了半小时后再试。单独一个线程，网络慢时不影响定时开放和开关服
function Start-Updater {
    $next = Get-Date
    while (-not $Sync.Exit) {
        if ($Sync.CheckNow -or (Get-Date) -ge $next) {
            $asked = $Sync.CheckNow
            try {
                $Sync.Update = Find-Update; $next = (Get-Date).AddHours(6)
                if ($asked -and $Sync.Update.State -eq 'latest') { Send-Toast "已经是最新版 $Version" }
            } catch {
                $next = (Get-Date).AddMinutes(30)
                # 之前下载好的新版还能装
                if ($Sync.Update.State -ne 'ready') { $Sync.Update = @{ State = 'failed' } }
                if ($asked) { Send-Toast "检查更新失败：$($_.Exception.Message)" $true }
            }
            $Sync.CheckNow = $false
        }
        Start-Sleep -Milliseconds 300
    }
}

# ---------- 安装 ----------
# 解开安装包，只取程序文件，返回 @{ Dir; Deploy; Console }。.bat 不更新：可能正在运行，find-java.bat 也可能被用户改过
function Expand-Update($u) {
    if ((Get-FileHash -LiteralPath $u.File).Hash -ne $u.Hash) { throw '安装包校验不对，请再检查一次更新' }
    $dir = Join-Path $Here 'cache\update'; if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    $got = @{ Dir = $dir; Deploy = @(); Console = @() }; $z = [IO.Compression.ZipFile]::OpenRead($u.File)
    try {
        foreach ($e in $z.Entries) {
            if ($e.FullName -notmatch '^[^/\\]+/(?:(deploy)/([\w-]+\.(?:ps1|xaml|png|jar))|(console)/((?:lib/)?[\w.-]+\.jar))$') { continue }
            $kind = "$($Matches[1])$($Matches[3])"; $name = "$($Matches[2])$($Matches[4])".Replace('/', '\'); $to = Join-Path $dir "$kind\$name"
            [void](New-Item -ItemType Directory (Split-Path $to) -Force); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true)
            if ($kind -eq 'deploy') { $got.Deploy += $name } else { $got.Console += $name }
        }
    } finally { $z.Dispose() }
    foreach ($n in 'launcher.ps1', 'core.ps1', 'update.ps1', 'window.xaml') { if ($got.Deploy -notcontains $n) { throw "安装包里缺少 $n" } }
    foreach ($n in $got.Deploy) {
        $f = Join-Path $dir "deploy\$n"; $bad = $null
        if ($n -like '*.ps1') { [void][Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$bad); if ($bad) { throw "安装包里的 $n 有错误" } }
        if ($n -like '*.xaml') { [void][xml][IO.File]::ReadAllText($f) }
    }
    if ([IO.File]::ReadAllText((Join-Path $dir 'deploy\update.ps1')) -notmatch "(?m)^\`$Version = '$([regex]::Escape($u.Version))'") { throw '安装包里的版本号对不上' }
    $got
}
# 程序刚退出时文件可能还占用着，多试几次
function Copy-Files([string[]]$names, [string]$from, [string]$to) {
    foreach ($n in $names) {
        $d = Join-Path $to $n; [void](New-Item -ItemType Directory (Split-Path $d) -Force)
        foreach ($i in 1..10) { try { Copy-Item -LiteralPath (Join-Path $from $n) $d -Force; break } catch { if ($i -eq 10) { throw "写不了 $d，可能正被别的程序占用" }; Start-Sleep -Milliseconds 500 } }
    }
}
function Save-Old([string[]]$names, [string]$from, [string]$old) { Copy-Files @($names | Where-Object { Test-Path -LiteralPath (Join-Path $from $_) }) $from $old }
# 换回旧版：改过的写回去，新版才有的删掉。没改到的不碰，它可能正是被占用的那个
function Restore-Old([string[]]$names, [string]$old, [string]$to) {
    $left = foreach ($n in $names) {
        $a = Join-Path $old $n; $b = Join-Path $to $n
        try {
            if (-not (Test-Path -LiteralPath $a)) { if (Test-Path -LiteralPath $b) { Remove-Item -LiteralPath $b -Force } }
            elseif (-not (Test-Path -LiteralPath $b) -or (Get-FileHash -LiteralPath $a).Hash -ne (Get-FileHash -LiteralPath $b).Hash) { Copy-Files @($n) $old $to }
        } catch { $n }
    }
    if ($left) { throw "没能换回旧版的 $($left -join '、')，请从 deploy\上一版 里手动复制回去" }
}
function Update-Panel($got, [string]$old) {
    $svc = Get-One 'console'; $from = Join-Path $got.Dir 'console'
    if (-not $svc) { Set-Detail '没有装控制面板'; return 'skip' }
    $names = @($got.Console | Where-Object { $f = Join-Path $svc.Dir $_; -not (Test-Path -LiteralPath $f) -or (Get-FileHash -LiteralPath $f).Hash -ne (Get-FileHash -LiteralPath (Join-Path $from $_)).Hash })
    if (-not $names) { Set-Detail '这次没有变化'; return 'skip' }
    Save-Old $names $svc.Dir $old
    $on = (Test-Port $svc.Port) -or (Find-Window $svc)
    if ($on) { [void](Stop-Server $svc) }
    try { Copy-Files $names $from $svc.Dir; if ($on) { [void](Start-Server $svc) } }
    catch {
        $why = $_.Exception.Message
        try {
            $w = Find-Window $svc; if ($w) { Close-Window $w }
            Restore-Old $names $old $svc.Dir; if ($on) { [void](Start-Server $svc) }
        } catch { throw "控制面板更新失败，面板现在没有运行：$($_.Exception.Message)" }
        throw "控制面板更新失败，已换回旧版：$why"
    }
    Set-Detail $(if ($on) { '已更新并重新启动' } else { '已更新' })
}
function Install-Update {
    $a = Add-Step '核对安装包'; $b = Add-Step '更新控制面板'; $c = Add-Step '更新部署器'; $d = Add-Step '重新打开部署器'
    $u = $Sync.Update; $old = Join-Path $Here '上一版'
    Invoke-Step $a {
        if ($u.State -ne 'ready') { throw '新版还没有下载好' }
        # 从源码文件夹运行时不能更新，会盖掉源码
        if ($Source -ne $Here) { throw '只有安装好的部署器能更新' }
        $script:Got = Expand-Update $u
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        Set-Detail "从 $Version 更新到 $($u.Version)"
    }
    # 先换面板：它失败了就停在这里，部署器还是旧的，可以再试
    Invoke-Step $b { Update-Panel $script:Got (Join-Path $old 'console') }
    Invoke-Step $c {
        $names = $script:Got.Deploy; $keep = Join-Path $old 'deploy'; Save-Old $names $Here $keep
        try { Copy-Files $names (Join-Path $script:Got.Dir 'deploy') $Here }
        catch { $why = $_.Exception.Message; Restore-Old $names $keep $Here; throw "$why。部署器已换回旧版" }
        Set-Detail '旧版留在 deploy\上一版'
    }
    Invoke-Step $d {
        Write-Log "部署器从 $Version 更新到 $($u.Version)"
        Remove-Item -LiteralPath $script:Got.Dir, $u.File -Recurse -Force -ErrorAction SilentlyContinue
        $Sync.Restart = $true
    }
}
