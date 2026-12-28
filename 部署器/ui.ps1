# 部署器公共界面模块（被 launcher.ps1 / setup-server.ps1 引用）
# 只用 ASCII 画框和进度条，避免中文控制台里符号宽度不一致导致错位

. (Join-Path $PSScriptRoot 'brand.ps1')
$script:UiTitle = $Brand.Title
$script:UiWidth = 72
$script:StepTotal = 0
$script:StepIndex = 0
$script:StepWatch = $null

function Get-TextWidth([string]$s) {
    $w = 0
    foreach ($c in $s.ToCharArray()) { if ([int]$c -gt 0x2E7F) { $w += 2 } else { $w += 1 } }
    $w
}

function Format-Center([string]$s, [int]$width) {
    $pad = [Math]::Max(0, $width - (Get-TextWidth $s))
    (' ' * [Math]::Floor($pad / 2)) + $s + (' ' * [Math]::Ceiling($pad / 2))
}

function Format-Pad([string]$s, [int]$width) {
    $s + (' ' * [Math]::Max(0, $width - (Get-TextWidth $s)))
}

function Initialize-UI([string]$subtitle) {
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    try { $Host.UI.RawUI.WindowTitle = $script:UiTitle } catch {}
    try {
        $raw = $Host.UI.RawUI
        $buf = $raw.BufferSize
        if ($buf.Width -lt 100) { $buf.Width = 100; $raw.BufferSize = $buf }
        $win = $raw.WindowSize
        if ($win.Width -lt 100) { $win.Width = 100 }
        if ($win.Height -lt 40) { $win.Height = 40 }
        $raw.WindowSize = $win
    } catch {}
    Clear-Host
    Show-Banner $subtitle
}

function Show-Banner([string]$subtitle) {
    $art = @(
        '  ____  _          _   _____ _____ ',
        ' / ___|| |        / \ |_   _|_   _|',
        ' \___ \| |       / _ \  | |   | |  ',
        '  ___) | |___   / ___ \ | |   | |  ',
        ' |____/|_____| /_/   \_\|_|   |_|  '
    )
    $line = '=' * $script:UiWidth
    Write-Host ''
    Write-Host "  $line" -ForegroundColor DarkCyan
    foreach ($a in $art) { Write-Host ('  ' + (Format-Center $a $script:UiWidth)) -ForegroundColor Cyan }
    Write-Host ''
    Write-Host ('  ' + (Format-Center $script:UiTitle $script:UiWidth)) -ForegroundColor White
    if ($subtitle) { Write-Host ('  ' + (Format-Center "- $subtitle -" $script:UiWidth)) -ForegroundColor DarkGray }
    Write-Host "  $line" -ForegroundColor DarkCyan
    Write-Host ''
}

function Start-Steps([int]$total) { $script:StepTotal = $total; $script:StepIndex = 0 }

function Step([string]$name) {
    $script:StepIndex++
    $script:StepWatch = [Diagnostics.Stopwatch]::StartNew()
    Write-Host ''
    Write-Host ("  [{0}/{1}] " -f $script:StepIndex, $script:StepTotal) -ForegroundColor Cyan -NoNewline
    Write-Host $name -ForegroundColor White
}

function Detail([string]$msg) { Write-Host "        > $msg" -ForegroundColor Gray }
function Note([string]$msg)   { Write-Host "        ! $msg" -ForegroundColor Yellow }

function Get-StepTime {
    if ($script:StepWatch) { '{0:0.0}s' -f $script:StepWatch.Elapsed.TotalSeconds } else { '' }
}

function Show-Overall {
    if ($script:StepTotal -le 0) { return }
    $n = 30
    $f = [Math]::Floor($n * $script:StepIndex / $script:StepTotal)
    Write-Host ('        总进度 [' + ('#' * $f) + ('-' * ($n - $f)) + ('] {0}/{1}' -f $script:StepIndex, $script:StepTotal)) -ForegroundColor DarkCyan
}

function Step-Ok([string]$msg = '完成') {
    Write-Host '        [ 完成 ] ' -ForegroundColor Green -NoNewline
    Write-Host "$msg  ($(Get-StepTime))" -ForegroundColor DarkGray
    Show-Overall
}

function Step-Skip([string]$msg) {
    Write-Host '        [ 跳过 ] ' -ForegroundColor DarkYellow -NoNewline
    Write-Host $msg -ForegroundColor DarkGray
    Show-Overall
}

function Step-Fail([string]$msg) {
    Write-Host '        [ 失败 ] ' -ForegroundColor Red -NoNewline
    Write-Host $msg -ForegroundColor Red
}

function Format-Size([double]$bytes) {
    if ($bytes -ge 1GB) { '{0:0.00} GB' -f ($bytes / 1GB) }
    elseif ($bytes -ge 1MB) { '{0:0.0} MB' -f ($bytes / 1MB) }
    else { '{0:0} KB' -f ($bytes / 1KB) }
}

function Show-Bar([double]$done, [double]$total, [double]$seconds, [double]$got = -1) {
    $n = 30
    if ($got -lt 0) { $got = $done }
    $speed = if ($seconds -gt 0) { $got / $seconds } else { 0 }
    if ($total -gt 0) {
        $p = [Math]::Min(1.0, [double]$done / $total)
        $f = [Math]::Floor($n * $p)
        $eta = if ($speed -gt 0) { [TimeSpan]::FromSeconds(($total - $done) / $speed).ToString('mm\:ss') } else { '--:--' }
        $text = '        [' + ('#' * $f) + ('-' * ($n - $f)) + ('] {0,3:0}%  {1} / {2}  {3}/s  剩余 {4}   ' -f ($p * 100), (Format-Size $done), (Format-Size $total), (Format-Size $speed), $eta)
    } else {
        $text = "        已下载 $(Format-Size $done)  $(Format-Size $speed)/s   "
    }
    # 截到窗口宽度以内，否则会折行，每次刷新都变成新的一行
    $max = [Math]::Max(20, $Host.UI.RawUI.WindowSize.Width - 2)
    while ((Get-TextWidth $text) -gt $max) { $text = $text.Substring(0, $text.Length - 1) }
    Write-Host ("`r" + $text) -ForegroundColor Cyan -NoNewline
}

# 带进度条的下载
function Get-FileWithProgress([string]$url, [string]$out) {
    $part = "$out.part"
    # 优先用系统自带 curl：断点续传、卡住自动重连，比 .NET 单连接快且稳
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path $curl) {
        $total = 0
        try {
            $h = & $curl -sIL --ssl-no-revoke -A JMSL-Deployer --connect-timeout 15 $url 2>$null
            $cl = $h | Where-Object { $_ -match '^content-length:\s*(\d+)' } | Select-Object -Last 1
            if ($cl -match '(\d+)\s*$') { $total = [long]$Matches[1] }
        } catch {}
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $start = if (Test-Path $part) { (Get-Item $part).Length } else { 0 }
        for ($try = 1; $try -le 8; $try++) {
            $p = Start-Process $curl -PassThru -WindowStyle Hidden -ArgumentList @('-sL', '--ssl-no-revoke', '-A', 'JMSL-Deployer',
                '--connect-timeout', '15', '--speed-time', '30', '--speed-limit', '10000', '-C', '-', '-o', "`"$part`"", "`"$url`"")
            while (-not $p.HasExited) {
                Start-Sleep -Milliseconds 300
                $now = if (Test-Path $part) { (Get-Item $part).Length } else { 0 }
                Show-Bar $now $total $sw.Elapsed.TotalSeconds ($now - $start)
            }
            $now = if (Test-Path $part) { (Get-Item $part).Length } else { 0 }
            if ($p.ExitCode -eq 0 -and ($total -le 0 -or $now -ge $total)) { break }
        }
        Write-Host ''
        $len = if (Test-Path $part) { (Get-Item $part).Length } else { 0 }
        if ($len -le 0 -or ($total -gt 0 -and $len -ne $total)) { throw '下载不完整（已自动重试 8 次），请检查网络后重试，下次会接着下' }
        Move-Item $part $out -Force
        return
    }
    $req = [Net.HttpWebRequest]::Create($url)
    $req.AllowAutoRedirect = $true
    $req.UserAgent = 'JMSL-Deployer'
    $req.Timeout = 30000
    $resp = $req.GetResponse()
    $total = $resp.ContentLength
    $in = $resp.GetResponseStream()
    $fs = [IO.File]::Create($part)
    try {
        $buf = New-Object byte[] 262144
        $done = 0; $sw = [Diagnostics.Stopwatch]::StartNew(); $last = -1000
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
            $fs.Write($buf, 0, $n); $done += $n
            if ($sw.ElapsedMilliseconds - $last -ge 250) { $last = $sw.ElapsedMilliseconds; Show-Bar $done $total $sw.Elapsed.TotalSeconds }
        }
        Show-Bar $done $total $sw.Elapsed.TotalSeconds
        Write-Host ''
    } finally { $fs.Close(); $in.Close(); $resp.Close() }
    if ($total -gt 0 -and (Get-Item $part).Length -ne $total) { throw '下载不完整，请重试' }
    Move-Item $part $out -Force
}

# 一边等待一边显示转圈和用时；$until 返回 $true 时结束。超时返回 $false
function Wait-WithSpinner([string]$label, [scriptblock]$until, [int]$timeoutSec = 300, [Diagnostics.Process]$proc = $null) {
    $chars = '|/-\'
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($true) {
        if (& $until) { Write-Host ("`r" + (' ' * 70) + "`r") -NoNewline; return $true }
        if ($proc -and $proc.HasExited) { Write-Host ("`r" + (' ' * 70) + "`r") -NoNewline; return $false }
        if ($sw.Elapsed.TotalSeconds -ge $timeoutSec) { Write-Host ''; return $false }
        Write-Host ("`r        {0} {1}  已用 {2:mm\:ss}   " -f $chars[$i % 4], $label, $sw.Elapsed) -ForegroundColor Cyan -NoNewline
        Start-Sleep -Milliseconds 250; $i++
    }
}

# 不用 Get-NetTCPConnection：部分机器的 WMI 类损坏会报“无效类”
function Test-PortListening([int]$port) {
    [bool]([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners() | Where-Object { $_.Port -eq $port })
}

function Get-PortPid([int]$port) {
    foreach ($l in (netstat -ano -p TCP)) {
        if ($l -match '^\s*TCP\s+\S+:(\d+)\s+\S+\s+LISTENING\s+(\d+)' -and [int]$Matches[1] -eq $port) { return [int]$Matches[2] }
    }
    $null
}
