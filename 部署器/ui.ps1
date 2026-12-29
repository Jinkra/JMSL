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

# 多线路下载，在同一行刷新进度。$lines 和校验见 lines.ps1
function Get-FileWithProgress($lines, [string]$out, [string]$hash) {
    $show = {
        param($t)
        # 截到窗口宽度以内，否则会折行，每次刷新都变成新的一行
        $text = "        $t"; $max = [Math]::Max(20, $Host.UI.RawUI.WindowSize.Width - 2)
        while ((Get-TextWidth $text) -gt $max) { $text = $text.Substring(0, $text.Length - 1) }
        Write-Host ("`r" + (Format-Pad $text $max)) -ForegroundColor Cyan -NoNewline
    }
    try { $used = Get-Fast $lines $out { param($f) Test-Hash $f $hash } $show } finally { Write-Host '' }
    Detail "下载完成，线路：$used"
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
