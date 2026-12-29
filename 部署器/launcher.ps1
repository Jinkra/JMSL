# JMSL 服务器部署器。由 JMSL.exe 调用（start-all.bat 是备用入口）：打开窗口，自动启动还没运行的服务。
#   -Root  开服包目录，默认是本文件所在 deploy 的上一级
#   -Demo  演示模式：全部用假数据，不碰任何服务器。-Scene multi 是多个子服，new 是还没部署的新项目
#   -Test  测试用：不显示窗口，改为执行这个脚本
#   -Updated  更新后自己重新打开时用：等旧窗口退出，不自动启动没运行的服务
param([string]$Root, [switch]$Demo, [string]$Scene, [string]$Test, [switch]$Updated)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, Microsoft.VisualBasic, System.Windows.Forms, System.Drawing, System.IO.Compression, System.IO.Compression.FileSystem
Add-Type -Namespace Jmsl -Name Native -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
static long lastIdle, lastAll;
public static double Cpu() { long i, k, u; GetSystemTimes(out i, out k, out u); long all = k + u, da = all - lastAll, di = i - lastIdle; bool first = lastAll == 0; lastAll = all; lastIdle = i; return first || da <= 0 ? 0 : 1.0 - (double)di / da; }
'@
$Source = $PSScriptRoot; . (Join-Path $Source 'brand.ps1'); $Console = [Jmsl.Native]::GetConsoleWindow()
# 由 exe 打开时没有黑色窗口，出错改用弹窗
$Exe = $env:JMSL_EXE; $env:JMSL_EXE = $null
if (-not $Root) { $Root = Split-Path -Parent $Source }
if ($Demo) { . (Join-Path $Source 'demo-files.ps1'); $Root = New-DemoRoot $Scene }
$Root = (Resolve-Path $Root).ProviderPath
$Here = Join-Path $Root 'deploy'
trap {
    if ($Exe -and -not $Test) { [void][Windows.MessageBox]::Show("JMSL 出错了：$_`n`n$($_.ScriptStackTrace)", $Brand.Title); [Environment]::Exit(1) }
    # 出错时把黑色窗口放出来，不然什么都看不到
    [void][Jmsl.Native]::ShowWindow($Console, 5)
    Write-Host "部署器出错：$_" -ForegroundColor Red; Write-Host $_.ScriptStackTrace
    if (-not $Test) { Read-Host '按回车键退出' | Out-Null }
    exit 1
}

# ---------- 防重复启动：同一个开服包只允许一个部署器。锁随进程存在，异常退出也会释放 ----------
if (-not $Demo -and -not $Test) {
    $name = 'Global\JMSL-Launcher-' + [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($Root.ToLower()))).Replace('-', '').Substring(0, 16)
    $Lock = New-Object Threading.Mutex($false, $name)
    $mine = try { $Lock.WaitOne($(if ($Updated) { 20000 } else { 0 })) } catch [Threading.AbandonedMutexException] { $true }
    # 已经开着就把那个窗口叫出来。它可能开在别的登录用户那里，叫不到时只提示
    $bell = $name -replace '^Global', 'Local'
    if (-not $mine) { try { [void][Threading.EventWaitHandle]::OpenExisting($bell).Set() } catch { [void][Windows.MessageBox]::Show('JMSL 已经打开了，请切换到那个窗口。', $Brand.Title) }; exit 0 }
    $ShowMe = New-Object Threading.EventWaitHandle($false, 'AutoReset', $bell)
}
if (-not $Test) { [void][Jmsl.Native]::SetProcessDPIAware(); [void][Jmsl.Native]::ShowWindow($Console, 0) }

# ---------- 后台线程 ----------
$Sync = [hashtable]::Synchronized(@{
    Snapshot = $null; MonitorError = ''; Address = ''; Job = ''; JobFailed = $false; Exit = $false; Opening = ''; Update = @{ State = '' }; CheckNow = $false; Restart = $false; Doors = $null; CoreAsk = ''; Cores = [hashtable]::Synchronized(@{})
    Steps = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList)); Log = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList))
    Jobs = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'; Commands = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'
    Toasts = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'; Replies = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'
})
if ($Demo) { $Sync.Fake = New-DemoState $Scene }
$Threads = foreach ($entry in 'Start-Monitor', 'Start-Worker', 'Start-Updater', 'Start-Doors', 'Start-Cores') {
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript({ param($Sync, $Root, $Here, $Source, $Extra, $Entry)
        try { . (Join-Path $Source 'core.ps1'); if ($Extra) { . $Extra }; & $Entry } catch { $Sync.MonitorError = "$_ $($_.ScriptStackTrace)" } })
    foreach ($a in $Sync, $Root, $Here, $Source, $(if ($Demo) { Join-Path $Source 'demo.ps1' } else { $env:JMSL_LAUNCHER_EXTRA }), $entry) { [void]$ps.AddArgument($a) }
    [void]$ps.BeginInvoke(); $ps
}

# ---------- 窗口 ----------
$Window = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $Source 'window.xaml')))
$ui = @{}
foreach ($m in [regex]::Matches([IO.File]::ReadAllText((Join-Path $Source 'window.xaml')), 'x:Name="([A-Z]\w+)"')) { $n = $m.Groups[1].Value; if ($n.Length -gt 1 -and $Window.FindName($n)) { $ui[$n] = $Window.FindName($n) } }
$logo = New-Object Windows.Media.Imaging.BitmapImage
$logo.BeginInit(); $logo.CacheOption = 'OnLoad'; $logo.UriSource = New-Object Uri (Join-Path $Source 'logo.png'); $logo.EndInit()
$ui.Logo.Source = $logo; $ui.WordLogo.Source = $logo; if (-not $Exe) { $Window.Icon = $logo }; $Window.Title = $Brand.Title; $ui.BrandName.Text = $Brand.Name; $ui.Author.ToolTip = $Brand.Author -replace '^https://'
if ($Brand.Wordmark) { foreach ($k in 'Line', 'Fill', 'Gold') { $ui["Word$k"].Data = [Windows.Media.Geometry]::Parse($Brand.Wordmark[$k]) }; $ui.LogoRow.Visibility = 'Collapsed'; $ui.Wordmark.Visibility = 'Visible' }
# 定制版：左边是合作标志（深浅色各一张，Set-Theme 里换），右边字标下面写明是谁的定制版
$PartnerPics = @{}
if ($Brand.Partner) {
    foreach ($n in $Brand.Partner.Keys) { $i = New-Object Windows.Media.Imaging.BitmapImage; $i.BeginInit(); $i.CacheOption = 'OnLoad'; $i.UriSource = New-Object Uri (Join-Path $Source $Brand.Partner[$n]); $i.EndInit(); $PartnerPics[$n] = $i }
    $ui.PartnerRow.Visibility = 'Visible'; $ui.WordLogo.Visibility = 'Collapsed'; $ui.WordNote.Text = $Brand.Note; $ui.WordNote.FontSize = 11.5
}

# 界面只用里面的时间函数、版本号和新建时的检查
. (Join-Path $Source 'schedule.ps1'); . (Join-Path $Source 'update.ps1'); . (Join-Path $Source 'create.ps1')
function Get-Brush([string]$key) { $ui.Root.FindResource($key) }
# ---------- 深浅两套颜色 ----------
$Themes = @{
    light = @{ Bg = '#ECEEED'; Side = '#F6F7F6'; Face = '#FFFFFF'; Hover = '#E9ECEA'; Sel = '#DFE4E1'; Line = '#DFE3E1'; Edge = '#BCC4C0'; Ink = '#191C1B'; Soft = '#5C6562'; Faint = '#6D7673'; Well = '#E9ECEA'; Field = '#FFFFFF'; Track = '#DFE4E1'; Bar = '#C3CAC7'; Solid = '#1D2321'; MainHover = '#38413E'; OnMain = '#FFFFFF'; Fill = '#1D2321'; Gold = '#E0A81E'; Off = '#B4BCB8'; On = '#1F8F4E'; Good = '#1F8F4E'; GoodBg = '#E2F4E8'; Wait = '#9A5A00'; WaitBg = '#FFF0D2'; Bad = '#C23A28'; BadBg = '#FDE7E3'; Link = '#2F6FDB'; Log = '#FBFCFB'; LogText = '#2B312F'; LogHint = '#6D7673'; LogStrong = '#191C1B'; LogGlass = '#0F141A19'; LogOver = '#1C141A19'; LogPick = '#FFFFFF'; LogError = '#B5301F'; LogWarn = '#8F5400'; LogSent = '#7A5A00'; Sand = '#F7F5EF'; SandLine = '#E1DDD1'; SandInk = '#23262A'; SandNote = '#68665E'; WireOff = '#CFCABD'; Plan = '#FFFDF7'; PlanLine = '#B28A1E' }
    dark = @{ Bg = '#121514'; Side = '#171B1A'; Face = '#1C2120'; Hover = '#272E2C'; Sel = '#2E3634'; Line = '#2B3230'; Edge = '#46504D'; Ink = '#EEF2F0'; Soft = '#A6B0AC'; Faint = '#8A9591'; Well = '#121514'; Field = '#121514'; Track = '#2E3634'; Bar = '#3C4643'; Solid = '#FFCC47'; MainHover = '#FFDA78'; OnMain = '#1C1602'; Fill = '#FFCC47'; Gold = '#FFCC47'; Off = '#46504D'; On = '#2F9E60'; Good = '#5FCB90'; GoodBg = '#1B3326'; Wait = '#F2AE62'; WaitBg = '#3A2C19'; Bad = '#FF8878'; BadBg = '#40231F'; Link = '#8DB8FF'; Log = '#0C0F0E'; LogText = '#D5DBD8'; LogHint = '#93A09B'; LogStrong = '#FFFFFF'; LogGlass = '#14FFFFFF'; LogOver = '#26FFFFFF'; LogPick = '#2EFFFFFF'; LogError = '#FF9A8B'; LogWarn = '#FFC27D'; LogSent = '#FFD667'; Sand = '#11110F'; SandLine = '#34322D'; SandInk = '#F5F2EA'; SandNote = '#B4AFA3'; WireOff = '#3B3934'; Plan = '#141413'; PlanLine = '#8A7427' }
}
$ThemeFile = Join-Path $Here 'theme.txt'; $script:Theme = ''
# 换掉资源里的画刷，写着 DynamicResource 的地方会自己跟着变；用代码上色的由下一次刷新补上
function Set-Theme([string]$name) {
    $script:Theme = $name; $c = New-Object Windows.Media.BrushConverter
    foreach ($k in $Themes[$name].Keys) { $b = $c.ConvertFromString($Themes[$name][$k]); $b.Freeze(); $ui.Root.Resources[$k] = $b }
    if ($PartnerPics[$name]) { $ui.PartnerPic.Source = $PartnerPics[$name] }
    $Window.Background = Get-Brush 'Bg'; $ui.ThemeToggle.ToolTip = if ($name -eq 'dark') { '换成浅色' } else { '换成深色' }
    $ui.ThemeToggle.Tag = if ($name -eq 'dark') { 'M7.5,4 A3.5,3.5 0 1 1 7.49,4 M7.5,0 V1.4 M7.5,13.6 V15 M0,7.5 H1.4 M13.6,7.5 H15 M2.2,2.2 L3.2,3.2 M11.8,11.8 L12.8,12.8 M2.2,12.8 L3.2,11.8 M11.8,3.2 L12.8,2.2' } else { 'M13,8.6 A6,6 0 1 1 6.4,1 A4.8,4.8 0 0 0 13,8.6 Z' }
}
# 没选过就跟着 Windows 的设置
function Get-FirstTheme {
    $saved = try { [IO.File]::ReadAllText($ThemeFile).Trim() } catch { '' }
    if ($Themes.ContainsKey($saved)) { return $saved }
    if ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction SilentlyContinue).AppsUseLightTheme -eq 0) { 'dark' } else { 'light' }
}
Set-Theme (Get-FirstTheme)
# 换之前先拍一张旧画面盖在上面，再从按钮的位置把新画面圈出来
function Switch-Theme {
    # 变量不分大小写，这里不能用和“新建服务器”状态同名的变量
    $next = if ($Theme -eq 'dark') { 'light' } else { 'dark' }; $w = $ui.Root.ActualWidth; $h = $ui.Root.ActualHeight
    $film = $Slide -and $w -gt 0 -and $Window.IsVisible
    if ($film) {
        $m = [Windows.PresentationSource]::FromVisual($Window).CompositionTarget.TransformToDevice; $k = $m.M11 * [Math]::Max(0.1, $Fit)
        $r = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($w * $k)), ([int]($h * $k)), (96 * $k), (96 * $k), ([Windows.Media.PixelFormats]::Pbgra32)
        $v = New-Object Windows.Media.DrawingVisual; $d = $v.RenderOpen(); $box = New-Object Windows.Rect 0, 0, $w, $h
        $d.DrawRectangle((New-Object Windows.Media.VisualBrush $ui.Root -Property @{ Stretch = 'None'; AlignmentX = 'Left'; AlignmentY = 'Top'; ViewboxUnits = 'Absolute'; Viewbox = $box }), $null, $box); $d.Close(); $r.Render($v); $r.Freeze()
        $at = $ui.ThemeToggle.TranslatePoint((New-Object Windows.Point 21, 17), $ui.Root); $hole = New-Object Windows.Media.EllipseGeometry $at, 0, 0
        $ui.Shade.Source = $r; $ui.Shade.Clip = New-Object Windows.Media.CombinedGeometry 'Exclude', (New-Object Windows.Media.RectangleGeometry $box), $hole; $ui.Shade.Visibility = 'Visible'
    }
    Set-Theme $next; try { [IO.File]::WriteAllText($ThemeFile, $next) } catch {}
    # 只在有变化时才重画的几处
    $ui.HistoryRows.Tag = $null; $ui.Problems.Tag = $null; if ($ui.NavNew.IsChecked) { Show-New }
    Update-Window
    if ($film) {
        $far = [Math]::Sqrt($w * $w + $h * $h); $a = New-Move 0 $far 0.5; $a.FillBehavior = 'HoldEnd'; $a.Add_Completed({ $ui.Shade.Visibility = 'Collapsed'; $ui.Shade.Source = $null; $ui.Shade.Clip = $null })
        $hole.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusYProperty, (New-Move 0 $far 0.5)); $hole.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusXProperty, $a)
    }
}
$ui.ThemeToggle.Add_Click({ Switch-Theme })
function New-Part([string]$xaml) { [Windows.Markup.XamlReader]::Parse(($xaml -replace '^<(\w+)', '<$1 xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"')) }
function Set-Show($element, [bool]$on) { $element.Visibility = if ($on) { 'Visible' } else { 'Collapsed' } }
function Format-Gb([double]$bytes) { '{0:0.0} GB' -f ($bytes / 1GB) }
function Format-Span($from) { $s = (Get-Date) - $from; if ($s.TotalDays -ge 1) { '{0} 天 {1} 小时' -f [int][Math]::Floor($s.TotalDays), $s.Hours } elseif ($s.TotalHours -ge 1) { '{0} 小时 {1} 分' -f $s.Hours, $s.Minutes } else { '{0} 分钟' -f [Math]::Max(0, $s.Minutes) } }
function Get-Svc([string]$id) { $Sync.Snapshot.Services | Where-Object Id -eq $id | Select-Object -First 1 }

# 弹窗：确认后把任务交给后台。$Then 是脚本块，用到的数据放在 $Data 里
function Show-Dialog([string]$title, [string]$text, [string]$yes, [scriptblock]$then, $data) {
    $ui.DialogTitle.Text = $title; $ui.DialogText.Text = $text; $ui.DialogYes.Content = $yes; $ui.DialogYes.Tag = @{ Then = $then; Data = $data }
    Set-Show $ui.DialogLink $false; Set-Show $ui.Dialog $true; [void]$ui.DialogNo.Focus(); Move-In $ui.Dialog 0 0 0; Move-In $ui.DialogBox 0 0 14
}
function Open-Page([string]$url) { if ($Demo -and $Test) { $script:Opened = $url } else { try { Start-Process $url } catch { Show-Toast "打不开浏览器，请手动访问 $url" $true } } }
$ui.Author.Add_Click({ Open-Page $Brand.Author }); $ui.DialogUrl.Add_Click({ Open-Page $ui.DialogUrl.Tag })
function Set-DialogLink([string]$text, [string]$url) { $ui.DialogUrl.Inlines.Clear(); [void]$ui.DialogUrl.Inlines.Add($text); $ui.DialogUrl.Tag = $url; Set-Show $ui.DialogLink $true }
$ui.DialogNo.Add_Click({ Set-Show $ui.Dialog $false })
$ui.DialogYes.Add_Click({ Set-Show $ui.Dialog $false; $t = $ui.DialogYes.Tag; & $t.Then $t.Data })
$ui.Dialog.Add_KeyDown({ if ($_.Key -eq 'Escape') { Set-Show $ui.Dialog $false } })
function Show-Toast([string]$text, [bool]$bad) {
    $t = New-Part '<Border Background="{DynamicResource Face}" BorderThickness="1" CornerRadius="10" Padding="16,12" Margin="0,8,0,0"><TextBlock TextWrapping="Wrap"/></Border>'
    $t.Child.Text = $text; $t.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, $(if ($bad) { 'Bad' } else { 'Edge' })); $t.Tag = (Get-Date).AddSeconds($(if ($bad) { 10 } else { 4 }))
    [void]$ui.Toasts.Children.Add($t); Move-In $t 0 24 0
}
function Add-Job($job) { if ($Sync.Job) { Show-Toast "$($Sync.Job)，请等它完成" $true; return }; $ui.StepsCard.Tag = 'open'; $Sync.Jobs.Enqueue($job) }

# ---------- 页面切换 ----------
# 换页是一次性的短动画，远程桌面上也播。只有用户在 Windows 里关掉了动画效果才不播
$Slide = -not $Test -and ([Windows.SystemParameters]::ClientAreaAnimation -or [Windows.SystemParameters]::IsRemoteSession)
# 从一个值到另一个值，先快后慢。$wait 秒以后才开始，等的时候停在起点
function New-Move([double]$from, [double]$to, [double]$long, [double]$wait = 0) {
    $a = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames; $a.FillBehavior = 'Stop'; $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'
    [void]$a.KeyFrames.Add((New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame $from, ([TimeSpan]::Zero))); [void]$a.KeyFrames.Add((New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame $from, ([TimeSpan]::FromSeconds($wait))))
    [void]$a.KeyFrames.Add((New-Object Windows.Media.Animation.EasingDoubleKeyFrame $to, ([TimeSpan]::FromSeconds($wait + $long)), $e)); $a
}
# 等 $wait 秒后闪出来，再慢慢淡掉
function New-Fade([double]$from, [double]$long, [double]$wait) {
    $a = New-Move $from 0 $long $wait; $a.KeyFrames[0].Value = 0; $a.KeyFrames[1].Value = $from; $a
}
# 淡入，同时从旁边 $x、$y 的地方滑到原位
function Move-In($e, [double]$wait, [double]$x, [double]$y) {
    if (-not $Slide) { return }
    if ($e.RenderTransform -isnot [Windows.Media.TranslateTransform] -or $e.RenderTransform.IsFrozen) { $e.RenderTransform = New-Object Windows.Media.TranslateTransform }
    $e.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Move 0 1 0.24 $wait))
    if ($x) { $e.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Move $x 0 0.32 $wait)) }
    if ($y) { $e.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Move $y 0 0.32 $wait)) }
}
# 新的一页按导航的上下顺序滑进来，页里的几块依次跟上
$script:PageAt = 0
function Show-Page($page) {
    $at = @($Pages.Values).IndexOf($page.Name); $dy = if ($at -lt $script:PageAt) { -22 } else { 22 }; $script:PageAt = $at
    if (-not $Slide) { return }
    $parts = if ($page -is [Windows.Controls.ScrollViewer]) { $page.ScrollToTop(); $page.Content.Children } else { $page.Children }
    $i = 0; foreach ($p in @($parts | Where-Object Visibility -eq 'Visible')) { Move-In $p ([Math]::Min(5, $i++) * 0.04) 0 $dy }
}
$Pages = [ordered]@{ NavHome = 'PageHome'; NavNew = 'PageNew'; NavLog = 'PageLog'; NavMemory = 'PageMemory'; NavTime = 'PageTime'; NavDb = 'PageDb'; NavHistory = 'PageHistory' }
foreach ($n in $Pages.Keys) { $ui[$n].Add_Checked({ foreach ($k in $Pages.Keys) { Set-Show $ui[$Pages[$k]] $ui[$k].IsChecked }; Update-Window; Show-Page $ui[$Pages[$this.Name]] }) }
# 左边列表里点一个服务器：看它的日志和状态
function Open-Server([string]$id) {
    $was = $ui.NavLog.IsChecked; $change = $Log.Id -ne $id; Select-Log $id
    if (-not $was) { $ui.NavLog.IsChecked = $true } else { Update-Window; if ($change) { Move-In $ui.LogTitle 0 0 14; Move-In $ui.LogBody 0 0 14; Move-In $ui.LogSide 0.05 0 14 } }
}

# ---------- 总览 ----------
# 沙盘：玩家、代理、子服、数据库摆在等距的地板上，颜色和连线跟着真实状态变
# 地板坐标 u 往右下，v 往右上
# 每组依次是顶面、左面、右面、棱线。proxy 是代理运行中，gate 是代理正在启动
$CubeColors = @{
    up = '#8FE3AE', '#35B06A', '#1C7443', '#D3F7DF'; starting = '#FFE68A', '#E6B422', '#9A710F', '#FFF6CC'; bad = '#FF9C8C', '#DB4A37', '#8E2619', '#FFD8D1'; down = '#5C5A54', '#45433E', '#302F2B', '#807D74'
    proxy = '#8C7BD8', '#5D4BB0', '#3F2F86', '#CFC4FF'; gate = '#4A4658', '#37344A', '#262336', '#8A83AD'; db = '#A9CCFF', '#4B80DC', '#2A4E98', '#E2EDFF'; people = '#F5F2EA', '#B9B4A7', '#7F7A6D', '#FFFFFF'
}
# 浅色底上，停着的和玩家要换一套灰
$LightCubes = @{ people = '#FFFFFF', '#CFCBC0', '#A5A093', '#FFFFFF'; down = '#E6E3DA', '#CDC9BD', '#B5B0A3', '#F7F5EF'; gate = '#D9D4E8', '#B9B2D2', '#9A92BC', '#F3F0FF' }
$CubeGlow = @{ db = '#4B80DC'; up = '#35B06A'; people = '#B9B4A7'; starting = '#FFC93C'; bad = '#FF4B35'; proxy = '#9B5CFF'; gate = '#9B5CFF' }
$WireColors = @{ up = '#35B06A'; proxy = '#9B6BFF'; gate = '#9B6BFF'; db = '#5B8FE8'; starting = '#E6B422'; bad = '#DB4A37' }
# 沙盘的动画是状态的一部分，远程桌面和没有显卡的服务器上也播，只是少画几帧。Windows 服务器版默认关着动画效果，不算用户自己关的
$Moving = -not $Test -and ($Slide -or (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions' -ErrorAction SilentlyContinue).ProductType -ne 'WinNT')
$Frames = if (([Windows.Media.RenderCapability]::Tier -shr 16) -ge 2 -and -not [Windows.SystemParameters]::IsRemoteSession) { 24 } else { 12 }
function Get-Spot([double]$u, [double]$v) { [pscustomobject]@{ X = ($u + $v) * 58; Y = ($u - $v) * 33.5 } }
function Join-Points($points, [bool]$close) { ('M' + (($points | ForEach-Object { [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.##},{1:0.##}', $_[0], $_[1]) }) -join ' L')) + $(if ($close) { ' Z' }) }
# 一个方块的三个面和棱线。$s 是半边长，$h 是高，$lift 是离地高度
function Get-BlockXaml([double]$x, [double]$y, [double]$s, [double]$h, [double]$lift, [string]$tag, [string]$look) {
    $a = 58 * $s; $b = 33.5 * $s; $y -= $lift
    $top = Join-Points @(@($x, ($y - $b - $h)), @(($x + $a), ($y - $h)), @($x, ($y + $b - $h)), @(($x - $a), ($y - $h))) $true
    $left = Join-Points @(@(($x - $a), ($y - $h)), @($x, ($y + $b - $h)), @($x, ($y + $b)), @(($x - $a), $y)) $true
    $right = Join-Points @(@(($x + $a), ($y - $h)), @($x, ($y + $b - $h)), @($x, ($y + $b)), @(($x + $a), $y)) $true
    $edge = "$(Join-Points @(@(($x - $a), ($y - $h)), @($x, ($y + $b - $h)), @(($x + $a), ($y - $h))) $false) $(Join-Points @(@($x, ($y + $b - $h)), @($x, ($y + $b))) $false)"
    "<Path Tag=`"L$tag`" Data=`"$left`" $look/><Path Tag=`"R$tag`" Data=`"$right`" $look/><Path Tag=`"T$tag`" Data=`"$top`" $look/><Path Tag=`"E$tag`" Data=`"$edge`" StrokeThickness=`"1.2`" StrokeLineJoin=`"Round`" $look/>"
}
# 长宽可以不一样的方块，中心在 $u、$v
function Get-BoxXaml([double]$u, [double]$v, [double]$su, [double]$sv, [double]$h, [double]$lift, [string]$look) {
    $c = foreach ($k in @(-1, 1), @(1, 1), @(1, -1), @(-1, -1)) { $p = Get-Spot ($u + $k[0] * $su) ($v + $k[1] * $sv); , @($p.X, ($p.Y - $lift)) }
    $t = foreach ($k in $c) { , @($k[0], ($k[1] - $h)) }
    "<Path Tag=`"L0`" Data=`"$(Join-Points @($t[3], $t[2], $c[2], $c[3]) $true)`" $look/><Path Tag=`"R0`" Data=`"$(Join-Points @($t[1], $t[2], $c[2], $c[1]) $true)`" $look/><Path Tag=`"T0`" Data=`"$(Join-Points $t $true)`" $look/><Path Tag=`"E0`" Data=`"$(Join-Points @($t[3], $t[2], $t[1]) $false) $(Join-Points @($t[2], $c[2]) $false)`" StrokeThickness=`"1`" StrokeLineJoin=`"Round`" $look/>"
}
# 竖着立在 u=0 上的一片，从 $v1 到 $v2，离地 $low 到 $high
function Get-SheetData([double]$v1, [double]$v2, [double]$low, [double]$high) { $a = Get-Spot 0 $v1; $b = Get-Spot 0 $v2; Join-Points @(@($a.X, ($a.Y - $low)), @($b.X, ($b.Y - $low)), @($b.X, ($b.Y - $high)), @($a.X, ($a.Y - $high))) $true }
# 左面上的指示灯：一小段和底边平行的亮线
function Get-LampXaml([double]$lift) { "<Path Tag=`"S`" Data=`"$(Join-Points @(@(-23, (3.5 - $lift)), @(-13, (9.3 - $lift))) $false)`" StrokeThickness=`"3`" StrokeStartLineCap=`"Round`" StrokeEndLineCap=`"Round`" IsHitTestVisible=`"False`"/>" }
# 每种东西的样子：代理是传送门，子服是方块，数据库是三层盘，玩家是四个小人块
function Get-ShapeXaml([string]$kind, [string]$look) {
    switch ($kind) {
        'proxy' {
            Get-BoxXaml 0 0 0.34 0.78 8 0 $look; Get-BoxXaml 0 0.56 0.17 0.17 62 8 $look
            "<Path Tag=`"F`" Data=`"$(Get-SheetData -0.4 0.4 8 71)`" $look/>"
            if (-not $look) { foreach ($k in @(-0.28, 14), @(0.16, 26), @(-0.06, 40), @(0.26, 8)) { "<Path Tag=`"P`" Data=`"$(Get-SheetData $k[0] ($k[0] + 0.08) $k[1] ($k[1] + 6))`" Fill=`"#F6EAFF`" IsHitTestVisible=`"False`"/>" } }
            Get-BoxXaml 0 -0.56 0.17 0.17 62 8 $look; Get-BoxXaml 0 0 0.17 0.73 15 70 $look
        }
        'db' { foreach ($i in 0..2) { Get-BlockXaml 0 0 0.5 13 ($i * 18) '0' $look; if (-not $look) { Get-LampXaml ($i * 18 + 6.5) } } }
        'people' { $n = 0; foreach ($p in @(-0.3, 0.3), @(-0.3, -0.3), @(0.3, 0.3), @(0.3, -0.3)) { $at = Get-Spot $p[0] $p[1]; Get-BlockXaml $at.X $at.Y 0.2 24 0 "$n" $look; $n++ } }
        default { Get-BlockXaml 0 0 0.5 48 0 '0' $look; if (-not $look) { foreach ($i in 0..2) { Get-LampXaml ($i * 9 + 15) } } }
    }
}
# ---------- 沙盘的动画 ----------
# 每个方块和每条连线把自己的动画记在 Resources 里，看不见沙盘时一起停掉，不白占 CPU
$script:Playing = $false
function New-Swing([double]$from, [double]$to, [double]$long, [double]$wait = 0, [bool]$back = $true) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation $from, $to, ([Windows.Duration][TimeSpan]::FromSeconds($long)); $a.AutoReverse = $back; $a.RepeatBehavior = 'Forever'
    # 开始时间放到过去，各个方块就不会同时亮灭
    $a.BeginTime = [TimeSpan]::FromSeconds(-$wait); if ($back) { $a.EasingFunction = New-Object Windows.Media.Animation.SineEase -Property @{ EasingMode = 'EaseInOut' } }
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, $Frames); $a
}
function Add-Move($c, $e, $prop, $a) {
    if (-not $c.Resources.Contains('moves')) { $c.Resources['moves'] = New-Object Collections.ArrayList }
    [void]$c.Resources['moves'].Add(@($e, $prop, $a)); if ($script:Playing) { $e.BeginAnimation($prop, $a) }
}
function Clear-Moves($c) { if ($c.Resources.Contains('moves')) { foreach ($m in $c.Resources['moves'].ToArray()) { $m[0].BeginAnimation($m[1], $null) }; $c.Resources['moves'].Clear() } }
function Switch-Motion {
    $on = $Moving -and $ui.NavHome.IsChecked -and $Window.IsVisible -and $Window.WindowState -ne 'Minimized'
    if ($on -eq $script:Playing) { return }; $script:Playing = $on
    foreach ($c in @($Cubes.Values) + @($Wires.Values)) { if ($c.Resources.Contains('moves')) { foreach ($m in $c.Resources['moves'].ToArray()) { $m[0].BeginAnimation($m[1], $(if ($on) { $m[2] } else { $null })) } } }
}
# 运行中：指示灯轮流亮，地上荡开一圈。代理的光幕缓亮缓灭，启动时从全暗到全亮。启动和重启的方块明暗起伏，出问题的急闪
function Start-Cube($c, [string]$state, [int]$lit) {
    Clear-Moves $c; if (-not $Moving -or $state -eq 'down') { return }
    $op = [Windows.UIElement]::OpacityProperty; $n = 0; $shift = ([Math]::Abs($c.FindName('N').Text.GetHashCode()) % 30) / 10
    foreach ($p in $c.Children) {
        $t = "$($p.Tag)"; if (-not $t) { continue }
        switch ($t[0]) {
            'G' { $a = switch ($state) { 'proxy' { New-Swing 1 0.35 2.4 } 'gate' { New-Swing 0 1 1.8 } 'starting' { New-Swing 1 0.2 0.8 } 'bad' { New-Swing 1 0.1 0.4 } default { New-Swing 1 0.55 2.2 $shift } }; Add-Move $c $p $op $a }
            'F' { if ($state -eq 'proxy') { Add-Move $c $p $op (New-Swing 1 0.4 2.4) } elseif ($state -eq 'gate') { Add-Move $c $p $op (New-Swing 0.05 1 1.8) } }
            'P' { if ($state -eq 'proxy') { if (-not ($p.RenderTransform -is [Windows.Media.TranslateTransform]) -or $p.RenderTransform.IsFrozen) { $p.RenderTransform = New-Object Windows.Media.TranslateTransform }; $long = 2.6 + 0.5 * ($n % 3); Add-Move $c $p.RenderTransform ([Windows.Media.TranslateTransform]::YProperty) (New-Swing 0 -22 $long ($n * 0.9) $false); Add-Move $c $p $op (New-Swing 0.9 0 $long ($n * 0.9) $false); $n++ } }
            'S' { if ($state -in 'up', 'db') { Add-Move $c $p $op (New-Swing 1 0.15 0.7 ($shift + 0.45 * (2 - $n))); $n++ } }
            'O' { if ($state -in 'up', 'db', 'proxy') { $long = 3.2; Add-Move $c $p $op (New-Swing 0.7 0 $long $shift $false); foreach ($q in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) { Add-Move $c $p.RenderTransform $q (New-Swing 0.95 1.7 $long $shift $false) } } }
            default {
                if ($state -eq 'starting') { Add-Move $c $p $op (New-Swing 1 0.55 0.8) }
                # 在线的小人轻轻跳
                elseif ($state -eq 'people' -and [int]"$($t[1])" -lt $lit) { if (-not ($p.RenderTransform -is [Windows.Media.TranslateTransform]) -or $p.RenderTransform.IsFrozen) { $p.RenderTransform = New-Object Windows.Media.TranslateTransform }; Add-Move $c $p.RenderTransform ([Windows.Media.TranslateTransform]::YProperty) (New-Swing 0 -5 0.7 (0.35 * [int]"$($t[1])")) }
            }
        }
    }
}
function New-Cube([string]$name, [string]$kind) {
    $c = New-Part ('<Canvas><Ellipse Tag="G" Canvas.Left="-88" Canvas.Top="-51" Width="176" Height="102" IsHitTestVisible="False"/>' + $(if ($kind -ne 'people') { "<Path Tag=`"O`" Data=`"$(Join-Points @(@(0, -20.1), @(34.8, 0), @(0, 20.1), @(-34.8, 0)) $true)`" StrokeThickness=`"2`" Opacity=`"0`" IsHitTestVisible=`"False`"><Path.RenderTransform><ScaleTransform/></Path.RenderTransform></Path>" }) + ((Get-ShapeXaml $kind '') -join '') + '<StackPanel Canvas.Left="-70" Canvas.Top="24" Width="140"><TextBlock x:Name="N" HorizontalAlignment="Center" FontSize="14" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock x:Name="D" HorizontalAlignment="Center" FontSize="12.5" Foreground="{DynamicResource SandNote}" Margin="0,1,0,0"/></StackPanel></Canvas>')
    $c.FindName('N').Text = $name; if ($kind -eq 'proxy') { [Windows.Controls.Canvas]::SetTop($c.FindName('N').Parent, 40) }; $c
}
$GateFill = New-Part '<LinearGradientBrush StartPoint="0,0" EndPoint="0.6,1"><GradientStop Color="#E3C8FF" Offset="0"/><GradientStop Color="#A855F7" Offset="0.45"/><GradientStop Color="#6D28D9" Offset="1"/></LinearGradientBrush>'
# $lit 只对玩家有用：亮几个
function Set-Cube($c, [string]$state, [string]$detail, [int]$lit = 9) {
    $c.FindName('D').Text = $detail
    if ($c.Tag -eq "$state$lit$Theme") { return }
    $c.Tag = "$state$lit$Theme"
    foreach ($p in $c.Children) {
        $t = "$($p.Tag)"; if (-not $t) { continue }
        if ($t -eq 'G') { $p.Fill = if ($CubeGlow[$state]) { New-Part "<RadialGradientBrush Opacity=`"0.3`"><GradientStop Color=`"$($CubeGlow[$state])`" Offset=`"0`"/><GradientStop Color=`"$($CubeGlow[$state].Replace('#', '#00'))`" Offset=`"1`"/></RadialGradientBrush>" } else { $null }; continue }
        $own = $CubeColors[$state]
        if ($t -eq 'O') { $p.Stroke = if ($CubeGlow[$state]) { $CubeGlow[$state] }; continue }
        if ($t -eq 'S') { $p.Stroke = $own[3]; Set-Show $p ($state -ne 'down'); continue }
        if ($t -eq 'P') { Set-Show $p ($state -eq 'proxy'); continue }
        if ($t -eq 'F') { if ($state -in 'proxy', 'gate') { $p.Fill = $GateFill } else { $p.Fill = $(if ($state -eq 'down') { if ($Theme -eq 'light') { '#C4C0B4' } else { '#38362F' } } else { $own[1] }) }; continue }
        $look = if ([int]"$($t[1])" -lt $lit) { $state } else { 'down' }; $colors = if ($Theme -eq 'light' -and $LightCubes[$look]) { $LightCubes[$look] } else { $CubeColors[$look] }
        if ($t[0] -eq 'E') { $p.Stroke = $colors[3] } else { $p.Fill = $colors['TLR'.IndexOf($t[0])] }
    }
    Start-Cube $c $state $lit
}
# 地上的连线：底下一条暗线，通的时候上面亮起那一头的颜色
function New-Wire($routes, [switch]$Back) {
    $d = ($routes | ForEach-Object { Join-Points @($_ | ForEach-Object { $p = Get-Spot $_[0] $_[1]; , @($p.X, $p.Y) }) $false }) -join ' '
    $w = New-Part "<Canvas><Path Data=`"$d`" Stroke=`"{DynamicResource WireOff}`" StrokeThickness=`"2.5`" StrokeLineJoin=`"Round`"/><Path Data=`"$d`" StrokeThickness=`"2.5`" StrokeLineJoin=`"Round`" StrokeDashArray=`"3 4`" StrokeDashCap=`"Round`"/></Canvas>"
    if ($Moving) { Add-Move $w $w.Children[1] ([Windows.Shapes.Shape]::StrokeDashOffsetProperty) $(if ($Back) { New-Swing 0 7 1.1 0 $false } else { New-Swing 7 0 1.1 0 $false }) }
    $w
}
function Set-Wire($w, [string]$state) { if ($w.Tag -ne $state) { $w.Tag = $state; $w.Children[1].Stroke = if ($WireColors[$state]) { $WireColors[$state] } else { 'Transparent' } } }
# 摆好所有东西。$nodes 每项是 名字, 种类, u, v
function Show-Scene($canvas, $nodes, $wires, [scriptblock]$make) {
    $spots = @($nodes | ForEach-Object { Get-Spot $_[2] $_[3] }); $x = $spots | Measure-Object X -Minimum -Maximum; $y = $spots | Measure-Object Y -Minimum -Maximum
    $left = $x.Minimum - 74; $top = $y.Minimum - 104; $canvas.Width = [Math]::Max(480, $x.Maximum - $x.Minimum + 148); $canvas.Height = [Math]::Max(300, $y.Maximum - $y.Minimum + 178)
    # 比最小尺寸小时放在中间
    $left -= ($canvas.Width - ($x.Maximum - $x.Minimum + 148)) / 2; $top -= ($canvas.Height - ($y.Maximum - $y.Minimum + 178)) / 2
    $zoom = [Math]::Min(1, [Math]::Min(880 / $canvas.Width, 296 / $canvas.Height)); $canvas.Children.Clear(); $u1 = -3; $u2 = [int]($nodes | ForEach-Object { $_[2] } | Measure-Object -Maximum).Maximum + 3; $far = [int][Math]::Ceiling(($nodes | ForEach-Object { [Math]::Abs($_[3]) } | Measure-Object -Maximum).Maximum) + 3
    $grid = @(foreach ($i in $u1..$u2) { $a = Get-Spot $i (-$far); $b = Get-Spot $i $far; Join-Points @(@($a.X, $a.Y), @($b.X, $b.Y)) $false }; foreach ($i in (-$far)..$far) { $a = Get-Spot $u1 $i; $b = Get-Spot $u2 $i; Join-Points @(@($a.X, $a.Y), @($b.X, $b.Y)) $false }) -join ' '
    $all = @(New-Part "<Path Data=`"$grid`" Stroke=`"{DynamicResource SandLine}`" StrokeThickness=`"1`" IsHitTestVisible=`"False`"><Path.OpacityMask><RadialGradientBrush><GradientStop Color=`"#FF000000`" Offset=`"0.25`"/><GradientStop Color=`"#00000000`" Offset=`"0.85`"/></RadialGradientBrush></Path.OpacityMask></Path>") + @($wires)
    foreach ($e in $all) { [Windows.Controls.Canvas]::SetLeft($e, -$left); [Windows.Controls.Canvas]::SetTop($e, -$top); [void]$canvas.Children.Add($e) }
    # 靠后的先画
    foreach ($n in $nodes | Sort-Object { $_[2] - $_[3] }) { $c = & $make $n; $p = Get-Spot $n[2] $n[3]; [Windows.Controls.Canvas]::SetLeft($c, $p.X - $left); [Windows.Controls.Canvas]::SetTop($c, $p.Y - $top); [void]$canvas.Children.Add($c)
        # 东西多了整张图会缩小，字相应放大，免得看不清；太挤时不写端口
        if ($c.FindName('D')) { $c.FindName('N').FontSize = [Math]::Max(14, [Math]::Min(19, 13.5 / $zoom)); $c.FindName('D').FontSize = [Math]::Max(12.5, [Math]::Min(16.5, 12 / $zoom)); Set-Show $c.FindName('D') ($nodes.Count -le 7 -or $n[1] -eq 'people') }
    }
}
# 新项目：用虚线画出部署后会有的东西
function Show-Blueprint {
    $nodes = @('玩家', 'people', 0, 0), @('代理', 'proxy', 2.1, 0), @('大厅', 'backend', 4.3, 0.9), @('子服', 'backend', 4.3, -0.9)
    $wire = New-Wire @(@(@(0, 0), @(3.2, 0)), @(@(4.3, 0.9), @(3.2, 0.9), @(3.2, -0.9), @(4.3, -0.9))); $wire.Children[0].StrokeDashArray = '3 4'; $wire.Children[0].SetResourceReference([Windows.Shapes.Shape]::StrokeProperty, 'PlanLine'); $wire.Children[1].Visibility = 'Collapsed'
    Show-Scene $ui.BlueprintPlan $nodes $wire { param($n) $c = New-Part ('<Canvas>' + ((Get-ShapeXaml $n[1] 'Fill="{DynamicResource Plan}" Stroke="{DynamicResource PlanLine}" StrokeDashArray="4 3"') -join '') + '<TextBlock x:Name="N" Canvas.Left="-60" Canvas.Top="28" Width="120" TextAlignment="Center" FontSize="13.5" Foreground="{DynamicResource SandInk}"/></Canvas>'); $c.FindName('N').Text = $n[0]; $c }
}

$RowXaml = '<Border CornerRadius="8" Padding="12,9"><Border.Style><Style TargetType="Border"><Setter Property="Background" Value="Transparent"/><Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource Hover}"/></Trigger></Style.Triggers></Style></Border.Style><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="1.7*" MinWidth="190"/><ColumnDefinition Width="0.7*"/><ColumnDefinition Width="0.9*"/><ColumnDefinition Width="0.6*"/><ColumnDefinition Width="1*"/><ColumnDefinition Width="176"/></Grid.ColumnDefinitions>
<DockPanel><Ellipse x:Name="Dot" Width="9" Height="9" VerticalAlignment="Center" Margin="0,0,13,0"/><StackPanel VerticalAlignment="Center" Margin="0,0,12,0"><TextBlock x:Name="Name" FontWeight="SemiBold"/><TextBlock x:Name="State" FontSize="12.5" TextWrapping="Wrap" Margin="0,1,0,0"/></StackPanel></DockPanel>
<TextBlock x:Name="Players" Grid.Column="1" VerticalAlignment="Center" FontFamily="Bahnschrift, Segoe UI" FontSize="16"/>
<StackPanel Grid.Column="2" VerticalAlignment="Center" Margin="0,0,26,0"><TextBlock x:Name="Memory" FontFamily="Bahnschrift, Segoe UI" FontSize="16"/><ProgressBar x:Name="Use" Style="{DynamicResource Meter}" Height="4" Margin="0,5,0,0"/></StackPanel>
<TextBlock x:Name="Cpu" Grid.Column="3" VerticalAlignment="Center" FontFamily="Bahnschrift, Segoe UI" FontSize="16"/>
<StackPanel Grid.Column="4" VerticalAlignment="Center"><TextBlock x:Name="Uptime"/><TextBlock x:Name="Since" FontSize="12.5" Foreground="{DynamicResource Soft}"/><Border x:Name="Wait" Background="{DynamicResource WaitBg}" CornerRadius="6" Padding="7,1" Margin="0,2,8,0" HorizontalAlignment="Left" Visibility="Collapsed"><TextBlock x:Name="WaitText" FontSize="12.5" TextWrapping="Wrap" Foreground="{DynamicResource Wait}"/></Border></StackPanel>
<StackPanel Grid.Column="5" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center"><Button x:Name="Log" Style="{DynamicResource Ghost}" Margin="0" Content="日志"/><Button x:Name="Start" Style="{DynamicResource Small}" Content="启动"/><Button x:Name="Restart" Style="{DynamicResource Ghost}" Margin="0" Content="重启"/><Button x:Name="Stop" Style="{DynamicResource GhostDanger}" Margin="0" Content="关闭"/></StackPanel></Grid></Border>'
# 左边列表的一行
$SideXaml = '<Grid Margin="0,0,0,2"><Button x:Name="Go" Style="{DynamicResource SideRow}"><DockPanel><Ellipse x:Name="Dot" Width="9" Height="9" VerticalAlignment="Center" Margin="0,0,13,0"/><StackPanel><TextBlock x:Name="Name" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock x:Name="Note" FontSize="12.5" Foreground="{DynamicResource Soft}" TextTrimming="CharacterEllipsis"/></StackPanel></DockPanel></Button><Button x:Name="Power" Style="{DynamicResource Power}"/></Grid>'
$Icons = @{ On = 'M2,1 L11,6.5 L2,12 Z'; Off = 'M7,0 V6 M3.6,2.6 A5.6,5.6 0 1 0 10.4,2.6' }
$Sides = @{}
# 分四组：服务器、代理、数据库、面板
function Initialize-Sides($list) {
    $ui.SideList.Children.Clear(); $Sides.Clear()
    $groups = @('服务器', @($list | Where-Object Kind -eq 'backend')), @('代理', @($list | Where-Object Kind -eq 'proxy')), @('数据库', @(if ($Sync.Snapshot.Db.Used) { [pscustomobject]@{ Id = 'db'; Name = 'PostgreSQL'; Kind = 'db' } })), @('面板', @($list | Where-Object Kind -eq 'console'))
    foreach ($g in $groups) {
        if (-not $g[1].Count) { continue }
        $h = New-Part '<TextBlock Style="{DynamicResource Group}"/>'; $h.Text = $g[0]; [void]$ui.SideList.Children.Add($h)
        foreach ($s in $g[1]) {
            $r = New-Part $SideXaml; $r.FindName('Name').Text = if ($s.Kind -eq 'proxy') { 'Velocity' } else { $s.Name }; $r.FindName('Go').Tag = $s.Id; $r.FindName('Power').Tag = $s.Id; [Windows.Automation.AutomationProperties]::SetName($r.FindName('Go'), $s.Name)
            $r.FindName('Go').Add_Click({ $id = $this.Tag; if ($id -eq 'db') { $ui.NavDb.IsChecked = $true } elseif ($id -ne 'console') { Open-Server $id } elseif ((Get-Svc $id).State -eq 'up') { Open-Panel } else { Show-Toast '远程控制面板没有运行，点右边的三角启动' $false } })
            $r.FindName('Power').Add_Click({ $id = $this.Tag; if ($id -eq 'db') { if ($Sync.Snapshot.Db.Up) { Stop-Db } else { Add-Job @{ Kind = 'db-start' } } } elseif ((Get-Svc $id).State -eq 'down') { Add-Job @{ Kind = 'start'; Id = $id } } else { Confirm-Stop $id 'stop' } })
            $Sides[$s.Id] = $r; [void]$ui.SideList.Children.Add($r)
        }
    }
}
# ---------- 每个服务现在的样子 ----------
# up 运行，down 停着，starting 正在启动或重启，bad 出了问题。沙盘、列表和左边栏都用它
$Looks = @{}; $LookNotes = @{}; $SeenUp = @{}; $Crashed = @{}
# 日志末尾有没有正常关闭的记录
function Test-CleanStop([string]$dir) {
    try {
        $f = New-Object IO.FileStream (Join-Path $dir 'logs\latest.log'), 'Open', 'Read', 'ReadWrite, Delete'
        try { $n = [int][Math]::Min($f.Length, 32768); [void]$f.Seek(-$n, 'End'); $b = New-Object byte[] $n; $n = $f.Read($b, 0, $n); [Text.Encoding]::UTF8.GetString($b, 0, $n) -match 'Stopping (the )?server|Shutting down the proxy' } finally { $f.Close() }
    } catch { $true }
}
function Update-Looks($snap) {
    $steps = $Sync.Steps.ToArray(); $busy = [bool]$Sync.Job
    foreach ($s in $snap.Services) {
        $id = $s.Id; $open = $steps | Where-Object Name -in $s.Name, "启动$($s.Name)" | Select-Object -Last 1; $shut = $steps | Where-Object Name -eq "关闭$($s.Name)" | Select-Object -Last 1
        $look = $s.State; $note = ''
        if ($busy -and $shut -and $open -and $shut.State -ne 'wait' -and $open.State -in 'wait', 'run') { $look = 'starting'; $note = '正在重启' }
        elseif ($s.State -eq 'starting' -or ($busy -and $open.State -eq 'run')) { $look = 'starting'; $note = '正在启动' }
        elseif ($s.State -eq 'up') {
            $SeenUp[$id] = $true; $Crashed.Remove($id)
            if ($s.Problem) { $look = 'bad'; $note = '需要处理' } elseif ($s.Kind -eq 'proxy' -and $Sync.Doors.Java -in 'blocked', 'down') { $look = 'bad'; $note = '玩家连不上' }
        }
        else {
            # 刚才还在运行，没有人关它，日志里也没有正常关闭的记录，就是崩了
            if ($SeenUp[$id]) { $SeenUp.Remove($id); if (-not $busy -and $s.Kind -ne 'console' -and -not $s.Plan.Rest -and -not (Test-CleanStop $s.Dir)) { $Crashed[$id] = $true } }
            if ($Crashed[$id]) { $look = 'bad'; $note = '意外停止' } elseif ($open.State -eq 'fail') { $look = 'bad'; $note = '启动失败' } elseif ($s.Problem) { $look = 'bad'; $note = '需要处理' }
        }
        $Looks[$id] = $look; $LookNotes[$id] = $note
    }
    $Looks.db = if ($busy -and ($steps | Where-Object { $_.Name -in '数据库', '启动数据库' -and $_.State -eq 'run' }) -and -not $snap.Db.Up) { 'starting' } elseif ($snap.Db.Up) { 'up' } else { 'down' }
}
function Get-StateBrush($s) { Get-Brush $(switch ($Looks[$s.Id]) { 'up' { 'Good' } 'starting' { 'Wait' } 'bad' { 'Bad' } default { 'Off' } }) }
function Update-Sides($snap) {
    $all = @($snap.Services) + @(if ($snap.Db.Used) { [pscustomobject]@{ Id = 'db'; Name = '数据库'; Kind = 'db'; State = $(if ($snap.Db.Up) { 'up' } else { 'down' }) } })
    foreach ($s in $all) {
        $r = $Sides[$s.Id]; if (-not $r) { continue }
        $r.FindName('Dot').Fill = Get-StateBrush $s
        $r.FindName('Note').Text = if ($s.Problem) { $s.Problem } elseif ($s.State -eq 'starting') { '正在启动' } elseif ($s.State -eq 'down') { if ($s.Plan.Next) { "$(Format-When $s.Plan.Next (Get-Beijing)) 开放" } else { '没有运行' } } elseif ($s.Kind -eq 'console') { '点一下打开网页' } elseif ($s.Kind -eq 'db') { "运行中，端口 $($snap.Db.Port)" } else { "$($s.Online) 人，$(Format-Gb $s.Memory)" }
        $r.FindName('Go').ToolTip = if ($s.Problem) { $s.Problem }
        if (($ui.NavLog.IsChecked -and $Log.Id -eq $s.Id) -or ($ui.NavDb.IsChecked -and $s.Kind -eq 'db')) { $r.FindName('Go').SetResourceReference([Windows.Controls.Control]::BackgroundProperty, 'Sel') } else { $r.FindName('Go').ClearValue([Windows.Controls.Control]::BackgroundProperty) }
        $b = $r.FindName('Power'); $down = $s.State -eq 'down'; $b.Content = $Icons[$(if ($down) { 'On' } else { 'Off' })]; $b.Foreground = Get-Brush $(if ($down) { 'Good' } else { 'Soft' }); $b.ToolTip = "$(if ($down) { '启动' } else { '关闭' })$($s.Name)"
        [Windows.Automation.AutomationProperties]::SetName($b, $b.ToolTip); $b.IsEnabled = -not $Sync.Job; Set-Show $b ($s.State -ne 'starting' -and -not ($down -and $s.Blocked))
    }
}
# 总览右边“需要处理”：每条写清楚是什么、怎么办，能点一下解决的就给按钮
function Get-Problems($snap) {
    $list = $snap.Services; $fresh = [bool]$snap.Fresh; $first = -not ($list | Where-Object Kind -eq 'proxy')
    # 新项目：这里变成三步引导
    if ($first -and ($fresh -or -not ($list | Where-Object Kind -eq 'backend'))) {
        @{ Guide = $true; Title = '1. 放进子服'; Text = '新建一个，或把已有的整个文件夹放进 servers'; Button = '新建'; Do = { $New.Named = $false; $New.Page = 1; $ui.NavNew.IsChecked = $true } }
        @{ Guide = $true; Title = '2. 一键部署'; Text = '自动接好代理、端口、跨版本和基岩版'; Button = $(if ($fresh) { '部署' }); Do = { Click-Deploy } }
        @{ Guide = $true; Title = '3. 叫朋友进来'; Text = '部署好以后，下面会出现进服地址，点复制发给朋友' }
        return
    }
    if ($snap.Db.Used -and -not $snap.Db.Up) { @{ Bad = $true; Title = '数据库没有运行'; Text = '登录和权限组都要用它，现在新玩家进不来'; Button = '启动'; Do = { Add-Job @{ Kind = 'db-start' } } } }
    foreach ($s in $list | Where-Object { $_.Problem }) { @{ Bad = $true; Title = "玩家进不了$($s.Name)"; Text = $s.Problem; Button = $(if ($fresh) { '自动处理' }); Do = { Click-Deploy } } }
    $down = @($list | Where-Object { $_.State -eq 'down' -and -not $_.Plan.Rest -and -not $_.Problem })
    if ($down.Count -eq 1) { @{ Bad = $true; Title = "$($down[0].Name)没有运行"; Text = "端口 $($down[0].Port)"; Button = '启动'; Do = { param($d) Add-Job @{ Kind = 'start'; Id = $d } }; Data = $down[0].Id } }
    elseif ($down) { @{ Bad = $true; Title = "$($down.Count) 个没有运行"; Text = $down.Name -join '、'; Button = '全部启动'; Do = { Add-Job @{ Kind = 'start-all' } } } }
    foreach ($k in @('Java', 'Java 版'), @('Bedrock', '基岩版')) {
        if ($k[0] -eq 'Bedrock' -and -not $snap.Bedrock -or ($list | Where-Object Kind -eq 'proxy').State -ne 'up') { continue }
        switch ($Sync.Doors.($k[0])) {
            'blocked' { @{ Bad = $true; Title = "$($k[1])从外网连不上"; Text = '服务器在运行，请检查域名和端口映射' } }
            'down' { @{ Bad = $true; Title = "$($k[1])的入口没有启动"; Text = '重启一次代理通常能恢复'; Button = '重启代理'; Do = { Confirm-Stop 'proxy' 'restart' } } }
        }
    }
    foreach ($s in $list | Where-Object { $_.State -eq 'up' -and ($_.ConfigWait -or $null -ne $_.LimitWait) }) { @{ Title = "$($s.Name)有改动等待重启"; Text = "$(@(if ($s.ConfigWait) { "$($s.ConfigWait) 项配置" }; if ($null -ne $s.LimitWait) { "内存改为 $($s.LimitWait) GB" }) -join '，')，重启后生效"; Button = '重启'; Do = { param($d) Confirm-Stop $d 'restart' }; Data = $s.Id } }
    foreach ($s in $list | Where-Object { $_.State -eq 'up' -and $_.Tune -and $_.Tune.mspt -ge 45 }) { @{ Title = "$($s.Name)有点卡"; Text = "每刻 $([int]$s.Tune.mspt) 毫秒，超过 50 毫秒玩家会感觉到"; Button = '看性能'; Do = { $ui.NavMemory.IsChecked = $true } } }
    if ($snap.Host.DiskTotal -and $snap.Host.DiskUsed / $snap.Host.DiskTotal -gt 0.9) { @{ Title = '磁盘快满了'; Text = "$($snap.Host.Drive) 盘还剩 $(Format-Gb ($snap.Host.DiskTotal - $snap.Host.DiskUsed))，存满后存档会写不进去" } }
}
function Click-Deploy { $ui.Deploy.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
# 没有待办时的大对号：先画一圈，再弹出底色、画出对号，最后荡开一圈
function Show-Done {
    if (-not $Slide) { return }
    $dash = [Windows.Shapes.Shape]::StrokeDashOffsetProperty; $op = [Windows.UIElement]::OpacityProperty; $sx = [Windows.Media.ScaleTransform]::ScaleXProperty; $sy = [Windows.Media.ScaleTransform]::ScaleYProperty
    $ui.DoneRing.BeginAnimation($dash, (New-Move 48 0 0.6))
    $ui.DoneFill.BeginAnimation($op, (New-Move 0 1 0.25 0.4)); foreach ($p in $sx, $sy) { $ui.DoneFill.RenderTransform.BeginAnimation($p, (New-Move 0.6 1 0.4 0.4)) }
    $ui.DoneTick.BeginAnimation($op, (New-Move 0 1 0.02 0.55)); $ui.DoneTick.BeginAnimation($dash, (New-Move 9 0 0.35 0.55))
    $ui.DoneWave.BeginAnimation($op, (New-Fade 0.7 0.6 0.85)); foreach ($p in $sx, $sy) { $ui.DoneWave.RenderTransform.BeginAnimation($p, (New-Move 1 1.4 0.6 0.85)) }
    Move-In $ui.DoneText 0.7 0 10
}
$ui.TodoDone.Add_IsVisibleChanged({ if ($this.IsVisible) { Show-Done } })
function Update-Problems($snap) {
    # 做任务时状态一直在变，等做完再说
    $all = @(if (-not $Sync.Job) { Get-Problems $snap }); $key = ($all | ForEach-Object { "$($_.Title)|$($_.Text)|$($_.Button)" }) -join "`n"
    $count = @($all | Where-Object { -not $_.Guide }).Count; $script:Todo = $count
    Set-Show $ui.HomeBadge ($count -gt 0); $ui.HomeCount.Text = "$count"; Set-Show $ui.TodoBusy ([bool]$Sync.Job); Set-Show $ui.TodoDone (-not $Sync.Job); Set-Show $ui.TodoNone (-not $all); $ui.TodoTitle.Text = if ($all -and -not $count) { '三步开服' } elseif ($count) { "需要处理 $count" } else { '需要处理' }
    if ($ui.Problems.Tag -eq "k$key") { return }
    $ui.Problems.Tag = "k$key"; $ui.Problems.Children.Clear()
    foreach ($p in $all) {
        $r = New-Part '<Border CornerRadius="8" Padding="12,9,9,9" Margin="0,0,0,7"><DockPanel><Button DockPanel.Dock="Right" Style="{DynamicResource Small}" Height="30" Padding="10,0" Margin="10,0,0,0" VerticalAlignment="Center"/><StackPanel VerticalAlignment="Center"><TextBlock FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock FontSize="12.5" Foreground="{DynamicResource Soft}" TextWrapping="Wrap"/></StackPanel></DockPanel></Border>'
        $r.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, $(if ($p.Guide) { 'Well' } elseif ($p.Bad) { 'BadBg' } else { 'WaitBg' }))
        $b = $r.Child.Children[0]; $b.Content = $p.Button; $b.Tag = $p; Set-Show $b ([bool]$p.Button); $b.Add_Click({ $t = $this.Tag; & $t.Do $t.Data }); $r.Child.Children[1].Children[0].Text = $p.Title; $r.Child.Children[1].Children[1].Text = $p.Text
        [void]$ui.Problems.Children.Add($r)
    }
}
$Rows = @{}; $Cubes = @{}; $Wires = @{}
function Get-OnlineText($s) { if ($s.Online -gt 0) { "现在有 $($s.Online) 人在线，会先公告倒计时 10 秒，然后断开连接。" } else { '现在没有人在线。' } }
function Get-PlayerCount { [int](($Sync.Snapshot.Services | Where-Object Kind -eq 'backend' | Measure-Object Online -Sum).Sum) }
function Confirm-Stop([string]$id, [string]$kind) {
    $s = Get-Svc $id; $verb = if ($kind -eq 'stop') { '关闭' } else { '重启' }
    $text = switch ($s.Kind) {
        'backend' {
            $main = $Sync.Snapshot.Services | Where-Object Kind -eq 'backend' | Select-Object -First 1; $proxy = $Sync.Snapshot.Services | Where-Object Kind -eq 'proxy'
            if ($s.Online -gt 0 -and $main.Id -ne $id -and $main.State -eq 'up' -and $proxy.State -eq 'up') { "现在有 $($s.Online) 人在线，会先公告倒计时 10 秒，把他们送到$($main.Name)$(if ($kind -eq 'restart') { '，重启好再送回来' })。存档会先保存好。" } else { "$(Get-OnlineText $s)存档会先保存好。" }
        }
        'proxy' { "所有玩家都会断开$(if (Get-PlayerCount) { "（现在 $(Get-PlayerCount) 人），会先公告倒计时 10 秒" })。子服不会关闭。" }
        default { '网页会断开几秒，用网页的人要重新登录。不影响游戏服。' }
    }
    Show-Dialog "$verb$($s.Name)" $text $verb { param($d) Add-Job $d } @{ Kind = $kind; Id = $id }
}
function Initialize-Services($list) {
    $ui.Services.Children.Clear(); $ui.Chain.Children.Clear(); $Rows.Clear(); $Cubes.Clear(); $Wires.Clear(); Initialize-Sides $list
    foreach ($s in $list) {
        $r = New-Part $RowXaml; $r.FindName('Name').Text = $s.Name
        foreach ($b in 'Log', 'Start', 'Restart', 'Stop') { $r.FindName($b).Tag = $s.Id }
        $r.FindName('Log').Add_Click({ Open-Server $this.Tag })
        $r.FindName('Start').Add_Click({ Add-Job @{ Kind = 'start'; Id = $this.Tag } })
        $r.FindName('Restart').Add_Click({ Confirm-Stop $this.Tag 'restart' })
        $r.FindName('Stop').Add_Click({ Confirm-Stop $this.Tag 'stop' })
        if ($s.Kind -eq 'console') { Set-Show $r.FindName('Log') $false }
        $Rows[$s.Id] = $r; [void]$ui.Services.Children.Add($r)
    }
    # 沙盘：玩家 → 代理 → 子服 → 数据库。子服多于四个时排两排，多于八个时合成一个
    $backends = @($list | Where-Object Kind -eq 'backend'); $start = @(0, 0); $keys = @{}; $nodes = @(, @('people', 'people', 0, 0))
    if ($list | Where-Object Kind -eq 'proxy') { $nodes += , @('proxy', 'proxy', 2.1, 0); $keys.proxy = '代理'; $Wires.proxy = New-Wire @(, @(@(0, 0), @(2.1, 0))); $start = @(2.1, 0) }
    $keys.people = '玩家'; $show = @(if ($backends.Count -gt 8) { , @('backends', "$($backends.Count) 个子服") } else { foreach ($b in $backends) { , @($b.Id, $b.Name) } })
    $per = if ($show.Count -gt 4) { [int][Math]::Ceiling($show.Count / 2) } else { [Math]::Max(1, $show.Count) }; $gap = if ($show.Count -gt 4) { 2.1 } else { 1.75 }; $bus = $start[0] + 1.1; $end = $bus; $back = @()
    for ($i = 0; $i -lt $show.Count; $i++) {
        $row = [int][Math]::Floor($i / $per); $u = $bus + 1.1 + 2.4 * $row; $v = (($per - 1) / 2 - ($i % $per)) * $gap - $gap / 2 * $row; $end = [Math]::Max($end, $u); $k = $show[$i][0]
        $nodes += , @($k, 'backend', $u, $v); $keys[$k] = $show[$i][1]; $Wires[$k] = New-Wire @(, @($start, @($bus, 0), @($bus, $v), @($u, $v))); $back += , @(@($u, $v), @(-1, $v), @(-1, 0))
    }
    if ($Sync.Snapshot.Db.Used -and $show) {
        $join = $end + 1.1; $nodes += , @('db', 'db', ($join + 1.2), 0); $keys.db = '数据库'
        # 都从数据库那头画起，重合的一段虚线才对得齐；流动方向再反过来
        $Wires.db = New-Wire -Back @(foreach ($r in $back) { , @(@(($join + 1.2), 0), @($join, 0), @($join, $r[0][1]), $r[0]) })
    }
    Show-Scene $ui.Chain $nodes @(@($Wires.db) + @($Wires.Keys | Where-Object { $_ -ne 'db' } | ForEach-Object { $Wires[$_] }) | Where-Object { $_ }) {
        param($n) $c = New-Cube $keys[$n[0]] $n[1]; $Cubes[$n[0]] = $c
        # 点方块直接去看它
        if ($n[0] -eq 'db') { $c.Cursor = 'Hand'; $c.Add_MouseLeftButtonUp({ $ui.NavDb.IsChecked = $true }) }
        elseif ($n[0] -notin 'people', 'backends') { $c.Cursor = 'Hand'; $c.Uid = $n[0]; $c.ToolTip = '看它的日志'; $c.Add_MouseLeftButtonUp({ Open-Server $this.Uid }) }
        $c
    }
    # 日志页和内存页也按服务生成
    $ui.LogTargets.Children.Clear(); $ui.MemoryRows.Children.Clear(); $MemoryRows.Clear(); $first = $true
    Initialize-Times $list
    foreach ($s in $list | Where-Object Kind -ne 'console') {
        $t = New-Part '<RadioButton GroupName="log" Style="{DynamicResource DarkSeg}"/>'; $t.Content = $s.Name; $t.Tag = $s.Id
        $t.Add_Checked({ Open-Log $this.Tag }); [void]$ui.LogTargets.Children.Add($t)
        $m = New-Part $MemoryXaml; $m.FindName('Name').Text = $s.Name; $m.FindName('Save').Tag = $s.Id; $m.FindName('Restart').Tag = $s.Id; $m.FindName('Value').Tag = '16'; $m.FindName('Auto').Tag = $s.Id
        $m.FindName('Auto').Add_Click({ Switch-Auto $this.Tag }); $m.FindName('Elastic').Tag = $s.Id; $m.FindName('Elastic').Add_Click({ Switch-Elastic $this.Tag }); Set-Show $m.FindName('Elastic') ($s.Kind -eq 'backend')
        if (-not $first) { $m.BorderThickness = '0,1,0,0' }; $first = $false
        $m.FindName('Save').Add_Click({ Save-Memory $this.Tag }); $m.FindName('Restart').Add_Click({ Confirm-Stop $this.Tag 'restart' })
        $MemoryRows[$s.Id] = $m; [void]$ui.MemoryRows.Children.Add($m)
    }
}
$MemoryXaml = '<Border BorderBrush="{DynamicResource Line}" Padding="0,14"><DockPanel><StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="Elastic" Style="{DynamicResource Small}" Height="38"/><Button x:Name="Auto" Style="{DynamicResource Small}" Height="38"/><TextBox x:Name="Value" Style="{DynamicResource Input}" Width="86" Margin="12,0,0,0"/><TextBlock x:Name="Unit" Text="GB" Foreground="{DynamicResource Soft}" VerticalAlignment="Center" Margin="9,0,8,0"/><Button x:Name="Save" Style="{DynamicResource Small}" Height="38" Content="保存"/><Button x:Name="Restart" Style="{DynamicResource Small}" Height="38" Content="现在重启"/></StackPanel>
<StackPanel VerticalAlignment="Center"><StackPanel Orientation="Horizontal"><TextBlock x:Name="Name" FontSize="15" FontWeight="SemiBold"/><Border x:Name="Tag" CornerRadius="6" Padding="7,1" Margin="10,0,0,0"><TextBlock x:Name="TagText" FontSize="12"/></Border></StackPanel><TextBlock x:Name="Now" FontSize="13" Foreground="{DynamicResource Soft}" Margin="0,3,0,0" TextWrapping="Wrap"/><TextBlock x:Name="Load" FontSize="13" Foreground="{DynamicResource Soft}" Margin="0,2,0,0" TextWrapping="Wrap"/></StackPanel></DockPanel></Border>'
$MemoryRows = @{}
function Switch-Auto([string]$id) {
    $s = Get-Svc $id
    if ($s.Auto) { $Sync.Commands.Enqueue(@{ Kind = 'auto'; Id = $id; Value = $false }); return }
    $text = if ($s.Kind -eq 'proxy') { '代理的内存以后由部署器决定，重启代理后生效。' } else { '部署器会重新分配它的内存，按这台机器的 CPU 设置视距和模拟距离（只会调低，不会调高），改三项不影响玩法的区块和爆炸设置，再装上插件 JinkraTune，卡顿时自动降距离。改动过的配置会留备份，重启它以后生效。' }
    Show-Dialog "自动优化$($s.Name)" $text '改为自动' { param($d) $Sync.Commands.Enqueue(@{ Kind = 'auto'; Id = $d; Value = $true }) } $id
}
function Switch-Elastic([string]$id) {
    $s = Get-Svc $id
    if ($s.Elastic) { $Sync.Commands.Enqueue(@{ Kind = 'elastic'; Id = $id; Value = $false }); return }
    Show-Dialog "$($s.Name)用动态内存" '内存在运行中自动伸缩：别的子服开着时让出来，关了再用回去，不用重启。设置里的大小变成上限。会换一套启动参数（ZGC，原来的留备份），并装上插件 JinkraTune。重启它以后生效。' '开启' { param($d) $Sync.Commands.Enqueue(@{ Kind = 'elastic'; Id = $d; Value = $true }) } $id
}

# ---------- 定时开放 ----------
$TimeXaml = '<Border BorderBrush="{DynamicResource Line}" Padding="0,16"><DockPanel><StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="More" Style="{DynamicResource Small}" Height="38" Content="延长 30 分钟"/><Button x:Name="Save" Style="{DynamicResource Small}" Height="38" Content="保存"/></StackPanel>
<StackPanel><StackPanel Orientation="Horizontal"><CheckBox x:Name="On" Style="{DynamicResource Switch}" Margin="0,0,13,0" VerticalAlignment="Center"/><TextBlock x:Name="Name" FontSize="15" FontWeight="SemiBold" VerticalAlignment="Center"/><TextBlock x:Name="Now" FontSize="13" Foreground="{DynamicResource Soft}" VerticalAlignment="Center" Margin="14,0,0,0"/></StackPanel>
<StackPanel x:Name="From" Orientation="Horizontal" Margin="0,12,0,0"/><StackPanel Orientation="Horizontal" Margin="0,8,0,0"><StackPanel x:Name="To" Orientation="Horizontal"/><TextBlock x:Name="Next" Foreground="{DynamicResource Soft}" FontSize="13" VerticalAlignment="Center" Margin="12,0,0,0"/></StackPanel></StackPanel></DockPanel></Border>'
$TimeRows = @{}; $TimeSeen = @{}
# 一行“X 年 X 月 X 日 X 点 X 分”的输入框
function Add-TimeBoxes($panel, [string]$title) {
    $l = New-Part '<TextBlock Width="42" Foreground="{DynamicResource Soft}" VerticalAlignment="Center"/>'; $l.Text = $title; [void]$panel.Children.Add($l)
    foreach ($u in '年', '月', '日', '点', '分') {
        $b = New-Part '<TextBox Style="{DynamicResource Input}" MaxLength="2" Width="52"/>'; if ($u -eq '年') { $b.MaxLength = 4; $b.Width = 72 }
        $b.Add_GotKeyboardFocus({ $this.SelectAll() }); [void]$panel.Children.Add($b)
        $l = New-Part '<TextBlock Foreground="{DynamicResource Soft}" VerticalAlignment="Center" Margin="7,0,10,0"/>'; $l.Text = $u; [void]$panel.Children.Add($l)
    }
}
function Get-TimeBoxes($panel) { $panel.Children | Where-Object { $_ -is [Windows.Controls.TextBox] } }
function Set-TimeText($panel, [string]$t) { $n = $t -split '[- :]'; $i = 0; foreach ($b in Get-TimeBoxes $panel) { $b.Text = $n[$i++] } }
# 填得不对时返回空
function Get-TimeText($panel) {
    $n = @(Get-TimeBoxes $panel | ForEach-Object { $_.Text.Trim() }); if (@($n | Where-Object { $_ -notmatch '^\d+$' }).Count -or $n[0].Length -ne 4) { return '' }
    try { (New-Object DateTime ([int]$n[0]), ([int]$n[1]), ([int]$n[2]), ([int]$n[3]), ([int]$n[4]), 0).ToString('yyyy-MM-dd HH:mm') } catch { '' }
}
function Set-TimeRow([string]$id, $p) { $r = $TimeRows[$id]; $r.FindName('On').IsChecked = $p.On; Set-TimeText $r.FindName('From') $p.From; Set-TimeText $r.FindName('To') $p.To; $TimeSeen[$id] = "$($p.On)|$($p.From)|$($p.To)" }
function Initialize-Times($list) {
    $ui.TimeRows.Children.Clear(); $TimeRows.Clear(); $TimeSeen.Clear(); $game = @($list | Where-Object Kind -eq 'backend' | Select-Object -Skip 1)
    if (-not $game) { $t = New-Part '<TextBlock Foreground="{DynamicResource Soft}" Margin="0,12" TextWrapping="Wrap"/>'; $t.Text = '除了大厅还没有别的子服。'; [void]$ui.TimeRows.Children.Add($t) }
    $day = (Get-Beijing).ToString('yyyy-MM-dd')
    foreach ($s in $game) {
        $r = New-Part $TimeXaml; $r.FindName('Name').Text = $s.Name; if ($TimeRows.Count) { $r.BorderThickness = '0,1,0,0' }
        Add-TimeBoxes $r.FindName('From') '开始'; Add-TimeBoxes $r.FindName('To') '结束'; $TimeRows[$s.Id] = $r
        Set-TimeRow $s.Id $(if ($s.Plan) { $s.Plan } else { [pscustomobject]@{ On = $false; From = "$day 19:00"; To = "$day 23:00" } })
        $r.FindName('Save').Tag = $s.Id; $r.FindName('More').Tag = $s.Id
        $r.FindName('Save').Add_Click({ Save-Time $this.Tag }); $r.FindName('More').Add_Click({ $Sync.Commands.Enqueue(@{ Kind = 'extend'; Id = $this.Tag; Value = 30 }) })
        [void]$ui.TimeRows.Children.Add($r)
    }
}
function Get-TimeInput([string]$id) { $r = $TimeRows[$id]; @{ On = [bool]$r.FindName('On').IsChecked; From = Get-TimeText $r.FindName('From'); To = Get-TimeText $r.FindName('To') } }
function Save-Time([string]$id) { $Sync.Commands.Enqueue(@{ Kind = 'schedule'; Id = $id; Value = Get-TimeInput $id }) }
function Get-TimeNote($s) {
    $p = $s.Plan; $now = Get-Beijing
    if (-not $p.On) { "没有定时，$(if ($s.State -eq 'up') { '一直开着' } else { '没有运行' })" } elseif ($p.Until) { "$(if ($s.State -eq 'down') { '在开放时间里，但没有运行' } else { '开放中' })，$(Format-When $p.Until $now) 关服" } else { "$(if ($s.State -eq 'up') { '手动开着，' })$(if ($p.Next) { "$(Format-When $p.Next $now) 开放" } else { '开放时间已结束' })" }
}
function Update-Times($snap) {
    foreach ($id in @($TimeRows.Keys)) {
        $s = Get-Svc $id; $r = $TimeRows[$id]; $p = $s.Plan
        # 已保存的设置变了（保存、延长），输入框跟着变
        if ($p -and $TimeSeen[$id] -ne "$($p.On)|$($p.From)|$($p.To)") { Set-TimeRow $id $p }
        $v = Get-TimeInput $id
        $r.FindName('Now').Text = Get-TimeNote $s
        $r.FindName('Next').Text = if (-not $v.From -or -not $v.To) { '日期或时间不对' } elseif ((Read-Time $v.To) -le (Read-Time $v.From)) { '结束要晚于开始' } else { '北京时间' }
        # 和已保存的不一样时，保存按钮变成金色
        $changed = "$($v.On)|$($v.From)|$($v.To)" -ne $TimeSeen[$id]
        $b = $r.FindName('Save'); $b.IsEnabled = $changed; $b.Style = Get-Brush $(if ($changed) { 'SmallMain' } else { 'Small' })
        Set-Show $r.FindName('More') ([bool]$p.Until)
    }
}
function Save-Memory([string]$id) {
    $v = 0.0; $t = $MemoryRows[$id].FindName('Value').Text.Trim()
    $total = $Sync.Snapshot.Host.MemTotal / 1GB
    if (-not [double]::TryParse($t, [ref]$v) -or $v -lt 0.5 -or $v -gt $total -or ($v * 1024) -ne [Math]::Floor($v * 1024)) { Show-Toast ('内存要填 0.5 到 {0:0} 之间的数字' -f [Math]::Floor($total)) $true; return }
    $Sync.Commands.Enqueue(@{ Kind = 'memory'; Id = $id; Value = $v })
}

$PlotFill = New-Part '<LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#40FFC83D" Offset="0"/><GradientStop Color="#00FFC83D" Offset="1"/></LinearGradientBrush>'
$CpuHistory = New-Object Collections.Generic.List[double]; $MemHistory = New-Object Collections.Generic.List[double]
function Update-Plot($canvas, $values) {
    $w = $canvas.ActualWidth; $h = $canvas.ActualHeight; $canvas.Children.Clear()
    if ($w -le 0 -or $values.Count -lt 2) { return }
    $line = New-Object Windows.Shapes.Polyline; $area = New-Object Windows.Shapes.Polygon
    # 数据少的时候先画一分钟，再慢慢拉长到五分钟
    $span = [Math]::Max(30, $values.Count)
    for ($i = 0; $i -lt $values.Count; $i++) { $p = New-Object Windows.Point (($w * ($span - $values.Count + $i) / ($span - 1)), (2 + ($h - 4) * (1 - $values[$i]))); $line.Points.Add($p); $area.Points.Add($p) }
    $area.Points.Add((New-Object Windows.Point $w, $h)); $area.Points.Add((New-Object Windows.Point $line.Points[0].X, $h))
    $line.Stroke = Get-Brush 'Gold'; $line.StrokeThickness = 1.8; $line.StrokeLineJoin = 'Round'; $area.Fill = $PlotFill
    [void]$canvas.Children.Add($area); [void]$canvas.Children.Add($line)
}

function Update-Home($snap) {
    $list = $snap.Services; $game = @($list | Where-Object { $_.Kind -eq 'proxy' -or ($_.Kind -eq 'backend' -and -not $_.Blocked -and ($_.Joined -or -not ($list | Where-Object Kind -eq 'proxy'))) }); $down = @($game | Where-Object { $_.State -eq 'down' -and -not $_.Plan.Rest }); $starting = @($game | Where-Object State -eq 'starting'); $players = Get-PlayerCount
    if ($snap.Db.Used -and -not $snap.Db.Up) { $down += [pscustomobject]@{ Name = '数据库' } }
    $shut = @(if ($Sync.Doors.Java -in 'blocked', 'down') { 'Java 版' }; if ($snap.Bedrock -and $Sync.Doors.Bedrock -in 'blocked', 'down') { '基岩版' })
    $busy = [bool]$Sync.Job
    $empty = -not $snap.Fresh -and -not ($list | Where-Object Kind -eq 'backend'); $first = -not ($list | Where-Object Kind -eq 'proxy')
    $title = if ($busy) { $Sync.Job } elseif ($empty) { '还没有服务器' } elseif ($snap.Fresh -and $first) { "找到 $($snap.Fresh.Count) 个子服" } elseif (-not $down -and -not $starting) { if ($shut) { "$($shut -join '、')未连接" } else { '全部运行正常' } } elseif ($starting -and -not $down) { '正在启动' } elseif ($down.Count -gt $game.Count) { '服务器没有运行' } else { ($down.Name -join '、') -replace '([A-Za-z0-9])$', '$1 ' -replace '$', '没有运行' }
    $ui.Title.Text = $title
    $up = $list | Where-Object { $_.Kind -eq 'backend' -and $_.Started } | Sort-Object Started | Select-Object -First 1
    $ui.Subtitle.Text = if ($busy) { '进度在下面，完成前先不要关这个窗口。' } elseif ($empty) { '点“新建服务器”，选好核心和版本，剩下的自动完成。已经有子服的话，把整个文件夹放进 servers。' } elseif ($snap.Fresh) { "$($snap.Fresh -join '、')还没有部署。点`“一键部署`”会自动接好代理、端口、跨版本和基岩版。" } elseif ($down) { '点“一键启动”会按顺序启动没在运行的服务，已经在运行的不受影响。' } elseif ($up) { "$players 人在线，已连续运行 $(Format-Span $up.Started)。" } else { '' }
    $ui.StartAll.IsEnabled = -not $busy; Set-Show $ui.StartAll (-not $empty -and -not ($snap.Fresh -and $first) -and ([bool]$down -or [bool]($list | Where-Object { $_.State -eq 'down' -and $_.Kind -eq 'console' })))
    $ui.Deploy.IsEnabled = -not $busy; Set-Show $ui.Deploy ([bool]$snap.Fresh); Set-Show $ui.OpenServers ($empty -or ($first -and [bool]$snap.Fresh))
    $ui.NewServer.IsEnabled = -not $busy; $ui.NewServer.Style = Get-Brush $(if ($empty) { 'SmallMain' } else { 'Small' })
    $ui.StartAll.Style = Get-Brush $(if ($snap.Fresh) { 'Btn' } else { 'Main' })
    # 新项目部署前，方块、子服和地址都还没有意义，只留说明和按钮
    $raw = $first -and ($empty -or [bool]$snap.Fresh); Set-Show $ui.Stage (-not $raw); if ($raw -and -not $ui.BlueprintPlan.Children.Count) { Show-Blueprint }; Set-Show $ui.Blueprint $raw; Set-Show $ui.AddressCard (-not $raw)
    $ui.StopAll.IsEnabled = -not $busy; Set-Show $ui.StopAll ([bool]($game | Where-Object State -eq 'up'))
    $ui.StopExport.IsEnabled = -not $busy; Set-Show $ui.StopExport $snap.Db.Used
    Set-Show $ui.OpenPanel ([bool]($list | Where-Object { $_.Kind -eq 'console' -and $_.State -eq 'up' }))
    $ui.LiveText.Text = if ($Sync.MonitorError) { "读取状态出错：$($Sync.MonitorError)" } else { "$title    $players 人在线" }
    $ui.LiveDot.Fill = Get-Brush $(if ($Sync.MonitorError) { 'Bad' } elseif ($busy -or $starting) { 'Wait' } elseif ($down -or $shut) { 'Bad' } else { 'Good' })
    $ui.Clock.Text = '更新于 {0:HH:mm:ss}' -f $snap.Time

    $proxy = $list | Where-Object Kind -eq 'proxy'
    Set-Cube $Cubes.people $(if ($players) { 'people' } else { 'down' }) "$players 人在线" ([Math]::Min(4, $players))
    if ($proxy) { $k = $Looks[$proxy.Id]; Set-Cube $Cubes.proxy $(switch ($k) { 'up' { 'proxy' } 'starting' { 'gate' } default { $k } }) $(if ($LookNotes[$proxy.Id]) { $LookNotes[$proxy.Id] } else { ":$($proxy.Port)" }) }
    foreach ($b in $list | Where-Object Kind -eq 'backend') { if ($Cubes[$b.Id]) { Set-Cube $Cubes[$b.Id] $Looks[$b.Id] $(if ($LookNotes[$b.Id]) { $LookNotes[$b.Id] } else { ":$($b.Port)" }) } }
    if ($Cubes.backends) { $bs = @($list | Where-Object Kind -eq 'backend'); $n = @($bs | Where-Object State -eq 'up').Count; Set-Cube $Cubes.backends $($all = @($bs | ForEach-Object { $Looks[$_.Id] }); if ($all -contains 'bad') { 'bad' } elseif ($all -contains 'starting') { 'starting' } elseif ($n) { 'up' } else { 'down' }) "$n 个在运行" }
    if ($Cubes.db) { Set-Cube $Cubes.db $(if ($Looks.db -eq 'up') { 'db' } else { $Looks.db }) ":$($snap.Db.Port)" }
    foreach ($k in @($Wires.Keys)) { Set-Wire $Wires[$k] ($Cubes[$k].Tag -replace '\d+\w*$') }

    foreach ($s in $list) {
        $r = $Rows[$s.Id]; $on = $s.State -eq 'up'; Set-Show $r (-not ($raw -and $s.Kind -eq 'backend'))
        $r.FindName('Dot').Fill = Get-StateBrush $s
        $r.FindName('State').Text = $(switch ($s.State) { 'up' { '运行中' } 'starting' { '正在启动' } default { '没有运行' } }) + "，端口 $($s.Port)"
        if ($s.Plan.On) { $r.FindName('State').Text += if ($s.Plan.Until) { "，$(Format-When $s.Plan.Until (Get-Beijing)) 关服" } elseif ($s.Plan.Next) { "，$(Format-When $s.Plan.Next (Get-Beijing)) 开放" } else { '，开放时间已结束' } }
        if ($s.Problem) { $r.FindName('State').Text = $s.Problem }
        $r.FindName('State').Foreground = Get-Brush $(if ($s.Problem) { 'Wait' } else { 'Soft' })
        $r.FindName('Players').Text = if ($on -and $s.Kind -ne 'console') { "$($s.Online) / $($s.Max)" } else { '' }
        $r.FindName('Memory').Text = if ($on) { Format-Gb $s.Memory } else { '' }
        $r.FindName('Cpu').Text = if ($on -and $null -ne $s.Cpu) { '{0:0}%' -f ($s.Cpu * 100) } else { '' }
        Set-Show $r.FindName('Use') $on; if ($on) { $u = [Math]::Min(1.0, $s.Memory / $snap.Host.MemTotal); $r.FindName('Use').Value = $u; $r.FindName('Use').ToolTip = '占整机内存的 {0:0}%' -f ($u * 100) }
        $r.FindName('Uptime').Text = if ($on -and $s.Started) { Format-Span $s.Started } else { '' }
        # 有改动等着重启时，用标签代替启动时间
        $why = @(if ($s.ConfigWait) { "$($s.ConfigWait) 项配置" }; if ($null -ne $s.LimitWait) { '内存' })
        Set-Show $r.FindName('Wait') ($on -and $why.Count); $r.FindName('WaitText').Text = "$($why -join '、')等待重启"
        Set-Show $r.FindName('Since') ($on -and -not $why.Count); $r.FindName('Since').Text = if ($s.Started) { '{0:M/d HH:mm} 启动' -f $s.Started } else { '' }
        Set-Show $r.FindName('Start') ($s.State -eq 'down' -and -not $s.Blocked); Set-Show $r.FindName('Restart') $on; Set-Show $r.FindName('Stop') $on
        foreach ($b in 'Start', 'Restart', 'Stop') { $r.FindName($b).IsEnabled = -not $busy }
    }
    $h = $snap.Host; $m = $h.MemUsed / $h.MemTotal; $d = $h.DiskUsed / $h.DiskTotal
    $ui.CpuText.Text = '{0:0}%' -f ($h.Cpu * 100); $ui.MemText.Text = '{0:0}%' -f ($m * 100); $ui.MemNote.Text = "$(Format-Gb $h.MemUsed) / $(Format-Gb $h.MemTotal)"
    $ui.DiskName.Text = "$($h.Drive) 盘".Replace(':', ''); $ui.DiskText.Text = '{0:0}%' -f ($d * 100); $ui.DiskBar.Value = $d; $ui.DiskNote.Text = "还剩 $(Format-Gb ($h.DiskTotal - $h.DiskUsed))"
    $ui.DiskBar.Foreground = Get-Brush $(if ($d -gt 0.9) { 'Bad' } else { 'Fill' })
    if ($script:LastTime -ne $snap.Time) {
        $script:LastTime = $snap.Time
        foreach ($p in @($CpuHistory, $h.Cpu), @($MemHistory, $m)) { $p[0].Add($p[1]); if ($p[0].Count -gt 150) { $p[0].RemoveAt(0) } }
    }
    Update-Plot $ui.CpuPlot $CpuHistory; Update-Plot $ui.MemPlot $MemHistory
    Update-Addresses $list
    $bs = @($list | Where-Object Kind -eq 'backend'); $live = @($bs | Where-Object State -eq 'up'); $most = ($live | Measure-Object Max -Maximum).Maximum
    $ui.SumPlayers.Text = "$players"; $ui.SumPlayersNote.Text = if ($proxy.State -eq 'up' -and $proxy.Max) { "最多 $($proxy.Max) 人" } elseif ($most) { "最多 $most 人" } else { '没有服务器在运行' }
    $ui.SumUp.Text = "$($live.Count) / $($bs.Count)"; $ui.SumUpNote.Text = if ($up) { "最久 $(Format-Span $up.Started)" } else { '都没有运行' }; $ui.CpuNoteHome.Text = "$($snap.Machine.Cores) 线程"
}

$DoorText = @{}
function Update-Addresses($list) {
    $door = @($list | Where-Object Kind -eq 'proxy') + @($list | Where-Object Kind -eq 'backend') | Select-Object -First 1; $be = $Sync.Snapshot.Bedrock; $play = $Sync.Doors.Address; $key = "$($Sync.Address) $play $($door.Port) $be"
    if (-not $Sync.Address -and -not $play) { return }
    if ($ui.Addresses.Tag -eq $key) { Update-Doors; return }
    $ui.Addresses.Tag = $key; $ui.Addresses.Children.Clear(); $DoorText.Clear(); $items = @()
    if ($door) { $items += , @('Java 版', $(if ($play) { $play } else { "$($Sync.Address):$($door.Port)" }), 'Java') }
    if ($be) { $items += , @('基岩版', "$(if ($play) { ($play -split ':')[0] } else { $Sync.Address }):$be", 'Bedrock') }
    if ($PanelUrl) { $items += , @('控制面板', $PanelUrl) }
    foreach ($i in $items) {
        $r = New-Part '<Grid Margin="0,0,28,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><Grid.RowDefinitions><RowDefinition/><RowDefinition/></Grid.RowDefinitions><TextBlock Foreground="{DynamicResource Soft}" FontSize="13"/><Button Grid.Column="1" Grid.RowSpan="2" Style="{DynamicResource Small}" Margin="12,0,0,0" VerticalAlignment="Center" Content="复制"/><StackPanel Orientation="Horizontal" Margin="72,0,0,0"><Ellipse Width="7" Height="7" Margin="0,1,7,0"/><TextBlock FontSize="13"/></StackPanel><TextBlock Grid.Row="1" FontFamily="Cascadia Mono, Consolas" FontSize="14.5" Margin="0,5,0,0" TextTrimming="CharacterEllipsis"/></Grid>'
        $r.Children[0].Text = $i[0]; $r.Children[1].Tag = $i[1]; $r.Children[3].Text = $i[1]; $r.Children[3].ToolTip = $i[1]
        if ($i[2]) { $DoorText[$i[2]] = $r.Children[2] } else { Set-Show $r.Children[2] $false }
        $r.Children[1].Add_Click({ try { [Windows.Clipboard]::SetText($this.Tag); Show-Toast "已复制 $($this.Tag)" $false } catch { Show-Toast '剪贴板正被别的程序占用，请再点一次' $true } })
        [void]$ui.Addresses.Children.Add($r)
    }
    Update-Doors
}
# 地址旁边写玩家从外网能不能连上
function Update-Doors {
    foreach ($k in @($DoorText.Keys)) {
        $now = switch ($Sync.Doors.$k) {
            'up' { 'Good', '已连接', '从外网测的，和玩家走同一条路' } 'local' { 'Good', '已连接', '没有写外网地址，只查了本机。把玩家用的地址写进 deploy\address.txt 就会从外网查' }
            'blocked' { 'Bad', '未连接', '服务器在运行，但从外网进不来，请检查域名和端口映射' } 'down' { 'Bad', '未连接', '代理没有运行，或这个入口没有启动。代理在运行时，重启一次代理通常能恢复' } default { 'Wait', '正在检查', '' }
        }
        $p = $DoorText[$k]; $p.Children[0].Fill = Get-Brush $now[0]; $p.Children[1].Text = $now[1]; $p.ToolTip = if ($now[2]) { $now[2] }; $p.Background = 'Transparent'
        $p.Children[1].Foreground = Get-Brush $(if ($now[0] -eq 'Bad') { 'Bad' } else { 'Soft' })
    }
}
$PanelUrl = & { $f = Join-Path $Root 'console\config.properties'; if (Test-Path $f) { foreach ($l in [IO.File]::ReadAllLines($f)) { if ($l -match '^\s*origins\s*=\s*(.+?)\s*$') { return $Matches[1].Split(',')[-1].Trim() } } } }
# 面板还没设置账号时，把设置码带在 # 后面，省得手动去找。# 后面的内容浏览器不会发出去
function Get-SetupMark { $f = Join-Path $Root 'console\data\setup-code.txt'; if (Test-Path -LiteralPath $f) { $c = [IO.File]::ReadAllText($f).Trim(); if ($c -match '^\w{6,20}$') { return "/#setup=$c" } }; '' }
function Open-Panel { if ($Demo) { Show-Toast '演示模式：这里会打开控制面板' $false } elseif ($PanelUrl -match '^https?://') { Start-Process "$PanelUrl$(Get-SetupMark)" } }
$ui.OpenPanel.Add_Click({ Open-Panel })
$ui.StartAll.Add_Click({ Add-Job @{ Kind = 'start-all' } })
$ui.Deploy.Add_Click({
    $snap = $Sync.Snapshot; $first = -not ($snap.Services | Where-Object Kind -eq 'proxy')
    Show-Dialog '一键部署' "$(if ($first) { '会从官网下载代理 Velocity，' } else { '会把新的子服接到现在的代理上，' })给每个子服分配端口，装上跨版本插件 ViaVersion 和基岩版互通 Geyser，最后全部启动。改动过的配置会留备份。`n`n点`“开始部署`”表示你已阅读并同意 Minecraft 最终用户许可协议（EULA）。" '开始部署' { Add-Job @{ Kind = 'deploy' } }
    Set-DialogLink '查看 Minecraft 最终用户许可协议' 'https://aka.ms/MinecraftEULA'
})
$ui.OpenServers.Add_Click({ $d = Join-Path $Root 'servers'; [void](New-Item -ItemType Directory $d -Force); if (-not ($Demo -and $Test)) { Start-Process explorer.exe "`"$d`"" } })
$ui.StopExport.Add_Click({ $n = Get-PlayerCount; Show-Dialog '停服并导出数据库' "会保存存档，关闭所有子服和代理，再把数据库导出到 deploy\backups。$(if ($n) { "现在有 $n 人在线，会先公告倒计时 10 秒。" } else { '现在没有人在线。' })之后可以用`“一键启动`”恢复。" '停服并导出' { Add-Job @{ Kind = 'export'; Close = $true; Proxy = $true } } })
$ui.StopAll.Add_Click({ $n = Get-PlayerCount; Show-Dialog '关闭全部服务' "会关闭所有子服和代理，$(if ($n) { "现在有 $n 人在线，会先公告倒计时 10 秒。" } else { '现在没有人在线。' })存档会先保存好。$(if ($Sync.Snapshot.Db.Used) { '数据库和' })网页控制台保持运行。" '全部关闭' { Add-Job @{ Kind = 'stop-all' } } })
$ui.StepsClose.Add_Click({ $ui.StepsCard.Tag = ''; Set-Show $ui.StepsCard $false })

# ---------- 新建服务器 ----------
$New = @{ Page = 1; Named = $false; Filling = $false; Shown = ''; All = $false; Version = '' }
$Uses = @{
    lobby = @{ Name = 'lobby'; Mode = 'adventure'; Hard = 'peaceful'; World = 'flat'; Fly = $false; Players = 60 }
    survival = @{ Name = 'survival'; Mode = 'survival'; Hard = 'normal'; World = 'normal'; Fly = $false; Players = 20 }
    creative = @{ Name = 'creative'; Mode = 'creative'; Hard = 'peaceful'; World = 'flat'; Fly = $true; Players = 20 }
    other = @{ Name = 'server'; Mode = 'survival'; Hard = 'easy'; World = 'normal'; Fly = $false; Players = 20 }
}
$CoreNotes = @{ paper = '最常用，插件兼容最好，拿不准就选它'; purpur = '在 Paper 上多了很多玩法开关'; leaf = '在 Paper 上更看重性能' }
function Get-Pick($panel) { ($panel.Children | Where-Object IsChecked | Select-Object -First 1).Tag }
function Get-PickText($panel) { ($panel.Children | Where-Object IsChecked | Select-Object -First 1).Content }
function Set-Pick($panel, [string]$tag) { foreach ($c in $panel.Children) { if ($c.Tag -eq $tag) { $c.IsChecked = $true } } }
# 换用途时把整套设置换掉。名字没改过才跟着换
function Set-Use([string]$use) {
    $u = $Uses[$use]; Set-Pick $ui.NewMode $u.Mode; Set-Pick $ui.NewHard $u.Hard; Set-Pick $ui.NewWorld $u.World; $ui.NewFly.IsChecked = $u.Fly; $ui.NewPlayers.Text = "$($u.Players)"
    if ($New.Named) { return }
    $n = $u.Name; $i = 2; while (Test-NewName $n) { $n = "$($u.Name)$i"; $i++ }
    $New.Filling = $true; $ui.NewName.Text = $n; $New.Filling = $false
}
function Reset-New {
    $New.Page = 1; $New.Named = $false; $ui.NewSeed.Text = ''; $ui.NewWhite.IsChecked = $false; Set-Pick $ui.NewMemory 'auto'
    $has = [bool](@('lobby', 'hub') | Where-Object { Test-Path -LiteralPath (Join-Path $Root "servers\$_") })
    $ui.UseLobby.IsEnabled = -not $has; $ui.UseLobbyNote.Text = if ($has) { '已经有大厅了' } else { '玩家进服先到这里。冒险模式，超平坦，没有怪物' }
    $to = if ($has) { 'survival' } else { 'lobby' }
    foreach ($b in $ui.UseLobby, $ui.UseSurvival, $ui.UseCreative, $ui.UseOther) { $b.IsChecked = $b.Tag -eq $to }
    Set-Use $to; Show-New
}
function Show-New {
    foreach ($i in 1..3) {
        Set-Show $ui["New$i"] ($i -eq $New.Page); $now = $i -eq $New.Page; $done = $i -lt $New.Page
        $ui["NewDot$i"].Background = if ($now) { Get-Brush 'Solid' } else { 'Transparent' }; $ui["NewDot$i"].BorderBrush = Get-Brush $(if ($now -or $done) { 'Solid' } else { 'Edge' })
        $ui["NewNum$i"].Foreground = Get-Brush $(if ($now) { 'OnMain' } elseif ($done) { 'Ink' } else { 'Faint' }); $ui["NewTab$i"].Foreground = Get-Brush $(if ($now) { 'Ink' } else { 'Faint' })
    }
    Set-Show $ui.NewBack ($New.Page -gt 1); Set-Show $ui.NewImport ($New.Page -eq 1); Set-Show $ui.NewKeep ($New.Page -eq 3)
    $ui.NewNext.Content = if ($New.Page -eq 3) { '创建并启动' } else { '下一步' }
    $ui.NewError.Text = ''; if ($New.Page -eq 3) { Show-Summary }
    Update-New
}
function Get-NewInput {
    @{
        Name = $ui.NewName.Text.Trim(); Core = Get-Pick $ui.NewCore; Version = $New.Version; Mode = Get-Pick $ui.NewMode; Difficulty = Get-Pick $ui.NewHard; World = Get-Pick $ui.NewWorld
        Seed = $ui.NewSeed.Text.Trim(); Players = $ui.NewPlayers.Text.Trim(); Fly = [bool]$ui.NewFly.IsChecked; White = [bool]$ui.NewWhite.IsChecked
        Memory = $(if ((Get-Pick $ui.NewMemory) -eq 'own') { $ui.NewGb.Text.Trim() } else { 0 })
    }
}
# 当前这一步哪里没填好。没问题时返回空
function Test-NewPage {
    $n = Get-NewInput
    if ($New.Page -eq 1) { $bad = Test-NewName $n.Name; if ($bad) { return $bad }; if (-not $n.Version) { return '先选一个游戏版本' } }
    if ($New.Page -eq 2) {
        if ($n.Players -notmatch '^\d{1,4}$' -or [int]$n.Players -lt 1) { return '人数上限要填 1 到 9999 的整数' }
        $most = if ($Sync.Snapshot) { [int][Math]::Floor($Sync.Snapshot.Host.MemTotal / 1GB) } else { 999 }
        if ($n.Memory -and ($n.Memory -notmatch '^\d{1,3}$' -or [int]$n.Memory -lt 1 -or [int]$n.Memory -gt $most)) { return "内存要填 1 到 $most 的整数" }
        if ("$($n.Memory)" -eq '') { return '填一下内存大小' }
    }
}
function Show-Summary {
    $n = Get-NewInput; $java = Get-JavaNeed ([version]$n.Version); $ui.NewSummary.Children.Clear()
    $more = @(if ($n.Fly) { '允许飞行' }; if ($n.White) { '开启白名单' })
    $rows = @('名字', "$($n.Name)$(if ($n.Name -eq 'lobby') { '（大厅）' })"), @('核心', "$($CoreNames[$n.Core]) $($n.Version)"), @('Java', $(if ($java) { "Java $java，自动下载，只给它用" } else { 'Java 25，没有时自动安装' })),
        @('玩法', "$(Get-PickText $ui.NewMode)，$(Get-PickText $ui.NewHard)，$(Get-PickText $ui.NewWorld)地形$(if ($more) { '，' + ($more -join '，') })"), @('种子', $(if ($n.Seed) { $n.Seed } else { '随机' })), @('人数上限', "$($n.Players) 人"), @('内存', $(if ($n.Memory) { "$($n.Memory) GB" } else { '自动分配，卡顿时自动降视距' })), @('位置', "servers\$($n.Name)")
    foreach ($r in $rows) { $p = New-Part '<DockPanel Margin="0,8"><TextBlock Width="112" Foreground="{DynamicResource Soft}"/><TextBlock TextWrapping="Wrap"/></DockPanel>'; $p.Children[0].Text = $r[0]; $p.Children[1].Text = $r[1]; [void]$ui.NewSummary.Children.Add($p) }
    $first = -not ($Sync.Snapshot.Services | Where-Object Kind -eq 'proxy')
    $ui.NewPlan.Text = if ($first) { '创建后会接着部署：下载代理 Velocity，装好跨版本和基岩版互通，放行防火墙，然后启动。缺 Java 25 时会弹一次管理员授权。' } else { '创建后会接到现在的代理上并启动。已经在运行的子服不受影响。' }
}
function Update-Versions([string]$type) {
    $got = $Sync.Cores[$type]; $key = "$type|$($New.All)|$($got.State)|$(@($got.List).Count)"
    $ok = $got.State -eq 'ok'; Set-Show $ui.NewVersions $ok; Set-Show $ui.NewVersionWait (-not $ok); Set-Show $ui.NewRetry ($got.State -eq 'failed')
    $ui.NewVersionText.Text = if ($got.State -eq 'failed') { "没读到版本：$($got.Text)" } else { '正在读取可用的版本' }
    if ($New.Shown -eq $key) { return }
    $New.Shown = $key; $ui.NewVersions.Children.Clear(); if (-not $ok) { $New.Version = ''; return }
    $list = @($got.List); if ($list -notcontains $New.Version) { $New.Version = $list[0] }
    # 选中的在后面时也要显示出来
    $show = if ($New.All) { $list } else { @($list | Select-Object -First 8) + @($New.Version) | Select-Object -Unique }
    foreach ($v in $show) {
        $b = New-Part '<RadioButton GroupName="version" Style="{DynamicResource Seg}" Margin="0,0,2,4"/>'; $b.Content = $v; $b.Tag = $v; $b.IsChecked = $v -eq $New.Version
        $b.Add_Checked({ $New.Version = $this.Tag; Update-New }); [void]$ui.NewVersions.Children.Add($b)
    }
    if (@($show).Count -lt $list.Count) { $b = New-Part '<Button Style="{DynamicResource Small}" Content="更早的版本"/>'; $b.Add_Click({ $New.All = $true; Update-New }); [void]$ui.NewVersions.Children.Add($b) }
}
function Update-New {
    $type = Get-Pick $ui.NewCore; $ui.NewCoreNote.Text = $CoreNotes[$type]
    if (-not $Sync.Cores[$type]) { $Sync.Cores[$type] = @{ State = 'loading' }; $Sync.CoreAsk = $type }
    Update-Versions $type
    $bad = Test-NewName $ui.NewName.Text.Trim(); $ui.NewNameNote.Text = if ($bad) { $bad } else { "文件夹是 servers\$($ui.NewName.Text.Trim())" }; $ui.NewNameNote.Foreground = Get-Brush $(if ($bad) { 'Wait' } else { 'Soft' })
    $java = if ($New.Version) { Get-JavaNeed ([version]$New.Version) }
    $ui.NewJavaNote.Text = if (-not $New.Version) { '' } elseif ($java) { "这个版本要用 Java $java，会自动下载一份只给它用，不影响电脑上别的程序。" } else { '用 Java 25，电脑上没有时会自动安装。' }
    $own = (Get-Pick $ui.NewMemory) -eq 'own'; Set-Show $ui.NewGb $own; Set-Show $ui.NewGbUnit $own
    $ui.NewMemoryNote.Text = if ($own) { '' } else { '每次启动前按机器配置、插件数和在线高峰来分' }
    $ui.NewNext.IsEnabled = -not ($New.Page -eq 3 -and $Sync.Job); $ui.NewKeep.IsEnabled = -not $Sync.Job
}
function Start-New([bool]$deploy) {
    $n = Get-NewInput; $bad = Test-NewName $n.Name
    if ($bad) { $ui.NewError.Text = $bad; return }
    if ($Sync.Job) { Show-Toast "$($Sync.Job)，请等它完成" $true; return }
    $n.Players = [int]$n.Players; $n.Memory = [int]$n.Memory; $n.Deploy = $deploy
    Add-Job @{ Kind = 'create'; New = $n }; $New.Page = 0; $New.Named = $false; $ui.NavHome.IsChecked = $true
}
$ui.NavNew.Add_Checked({ if ($New.Page -in 0, 1 -and -not $New.Named) { Reset-New } else { Show-New } })
$ui.NewServer.Add_Click({ $New.Named = $false; $New.Page = 1; $ui.NavNew.IsChecked = $true })
foreach ($b in $ui.UseLobby, $ui.UseSurvival, $ui.UseCreative, $ui.UseOther) { $b.Add_Click({ Set-Use $this.Tag; Update-New }) }
$ui.NewName.Add_TextChanged({ $ui.NewError.Text = ''; if (-not $New.Filling) { $New.Named = [bool]$ui.NewName.Text }; if ($ui.NavNew.IsChecked) { Update-New } })
foreach ($p in $ui.NewCore, $ui.NewMemory) { foreach ($b in $p.Children) { $b.Add_Click({ $New.All = $false; Update-New }) } }
$ui.NewRetry.Add_Click({ $Sync.Cores.Remove((Get-Pick $ui.NewCore)); Update-New })
$ui.NewImport.Add_Click({ $d = Join-Path $Root 'servers'; [void](New-Item -ItemType Directory $d -Force); if (-not ($Demo -and $Test)) { Start-Process explorer.exe "`"$d`"" }; Show-Toast '把整个子服文件夹放进来，再回总览点“一键部署”。放之前先把它关掉' $false })
$ui.NewEula.Add_Click({ Open-Page 'https://aka.ms/MinecraftEULA' })
$ui.NewBack.Add_Click({ $New.Page--; Show-New; Move-In $ui["New$($New.Page)"] 0 -36 0 })
$ui.NewNext.Add_Click({
    if ($New.Page -eq 3) { Start-New $true; return }
    $ui.NewError.Text = "$(Test-NewPage)"; if ($ui.NewError.Text) { return }
    $New.Page++; Show-New; Move-In $ui["New$($New.Page)"] 0 36 0
})
$ui.NewKeep.Add_Click({ Start-New $false })

# ---------- 步骤 ----------
function Update-Steps {
    $steps = $Sync.Steps.ToArray(); $busy = [bool]$Sync.Job
    if ($busy) { $ui.StepsCard.Tag = 'open'; $script:JobTitle = $Sync.Job }
    Set-Show $ui.StepsCard ($ui.StepsCard.Tag -eq 'open' -and $steps.Count -gt 0); Set-Show $ui.StepsClose (-not $busy)
    if ($ui.StepsCard.Visibility -ne 'Visible') { return }
    $done = @($steps | Where-Object State -in 'ok', 'skip', 'warn').Count
    $ui.StepsTitle.Text = if ($busy) { "$($Sync.Job)，第 $([Math]::Min($done + 1, $steps.Count)) 步，共 $($steps.Count) 步" } elseif ($Sync.JobFailed) { '没有完成' } else { "已完成$($script:JobTitle -replace '^正在', '：')" }
    $ui.StepsBar.Value = $done / $steps.Count; $ui.StepsBar.Foreground = Get-Brush $(if ($Sync.JobFailed -and -not $busy) { 'Bad' } else { 'Fill' })
    while ($ui.StepsList.Children.Count -gt $steps.Count) { $ui.StepsList.Children.RemoveAt($steps.Count) }
    while ($ui.StepsList.Children.Count -lt $steps.Count) { [void]$ui.StepsList.Children.Add((New-Part '<DockPanel Margin="0,4"><Grid Width="26"><Path x:Name="I" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" HorizontalAlignment="Left" VerticalAlignment="Center"/></Grid><TextBlock x:Name="N" Width="150" TextTrimming="CharacterEllipsis"/><TextBlock x:Name="T" DockPanel.Dock="Right" Foreground="{DynamicResource Faint}" FontSize="12.5" VerticalAlignment="Center"/><TextBlock x:Name="D" Foreground="{DynamicResource Soft}" FontSize="13" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,16,0"/></DockPanel>')) }
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $s = $steps[$i]; $r = $ui.StepsList.Children[$i]
        $look = switch ($s.State) { 'ok' { 'M1,6 L5,10 L12,2', 'Good' } 'skip' { 'M1,6 H11', 'Faint' } 'run' { 'M6,1 V6 L9,8 M6,0 A6,6 0 1 1 5.900,0', 'Gold' } 'fail' { 'M1,1 L10,10 M10,1 L1,10', 'Bad' } 'warn' { 'M6,0 V7 M6,10.5 V11', 'Wait' } default { 'M5,5.5 H6', 'Edge' } }
        $r.FindName('I').Data = $look[0]; $r.FindName('I').Stroke = Get-Brush $look[1]
        $r.FindName('N').Text = $s.Name; $r.FindName('N').Foreground = Get-Brush $(if ($s.State -eq 'wait') { 'Faint' } else { 'Ink' })
        $r.FindName('D').Text = $s.Detail; $r.FindName('D').Foreground = Get-Brush $(if ($s.State -eq 'fail') { 'Bad' } elseif ($s.State -eq 'warn') { 'Wait' } else { 'Soft' })
        $r.FindName('T').Text = if ($s.Began) { '{0:0.0} 秒' -f ($(if ($s.Ended) { $s.Ended } else { Get-Date }) - $s.Began).TotalSeconds } else { '' }
    }
}

# ---------- 日志与命令 ----------
$LogItems = New-Object 'Collections.ObjectModel.ObservableCollection[object]'; $ui.LogList.ItemsSource = $LogItems
$LogView = [Windows.Data.CollectionViewSource]::GetDefaultView($LogItems)
$Log = @{ Id = ''; File = ''; Pos = [long]0; Created = $null; Level = 'info'; Rest = '' }
$Quick = @{ proxy = @(@('在线列表', 'glist all'), @('插件', 'velocity plugins'), @('版本', 'velocity version')); other = @(@('在线列表', 'minecraft:list'), @('TPS', 'tps'), @('每刻耗时', 'mspt'), @('保存世界', 'minecraft:save-all')) }
$History = New-Object Collections.Generic.List[string]; $script:HistoryAt = 0
function Select-Log([string]$id) { foreach ($t in $ui.LogTargets.Children) { if ($t.Tag -eq $id) { $t.IsChecked = $true } } }
function Open-Log([string]$id) {
    $s = Get-Svc $id; $LogItems.Clear()
    $Log.Id = $id; $Log.File = Join-Path $s.Dir 'logs\latest.log'; $Log.Pos = [long]-1; $Log.Level = 'info'; $Log.Rest = ''; $Log.Created = $null
    $ui.CommandText.Tag = "向$($s.Name)发送命令，回车发送，上下键翻历史"
    $ui.Quick.Children.Clear()
    foreach ($q in $(if ($Quick[$id]) { $Quick[$id] } else { $Quick.other })) { $b = New-Part '<Button Style="{DynamicResource Dark}"/>'; $b.Content = $q[0]; $b.Tag = $q[1]; $b.ToolTip = $q[1]; $b.Add_Click({ Send-Line $this.Tag }); [void]$ui.Quick.Children.Add($b) }
    Update-Log
}
function Add-Line([string]$text, [string]$level) { $LogItems.Add([pscustomobject]@{ Text = $text; Level = $level }) }
function Update-Log {
    if (-not $Log.Id) { return }
    $end = $false; $sv = $null
    if ([Windows.Media.VisualTreeHelper]::GetChildrenCount($ui.LogList)) { $sv = [Windows.Media.VisualTreeHelper]::GetChild($ui.LogList, 0); while ($sv -and $sv -isnot [Windows.Controls.ScrollViewer]) { $sv = if ([Windows.Media.VisualTreeHelper]::GetChildrenCount($sv)) { [Windows.Media.VisualTreeHelper]::GetChild($sv, 0) } } }
    $end = -not $sv -or $sv.VerticalOffset -ge $sv.ScrollableHeight - 30; $before = $LogItems.Count
    if (Test-Path $Log.File) {
        try {
            $f = New-Object IO.FileStream $Log.File, 'Open', 'Read', 'ReadWrite, Delete'
            try {
                # 服务器重启会换一个新文件
                if ($Log.Pos -gt $f.Length) { Add-Line '—— 服务器重新启动，以下是新日志 ——' 'info'; $Log.Pos = [long]0; $Log.Rest = '' }
                $cut = $false
                if ($Log.Pos -lt 0) { $Log.Pos = [Math]::Max([long]0, $f.Length - 131072); $cut = $Log.Pos -gt 0 }
                $n = [int][Math]::Min($f.Length - $Log.Pos, 262144)
                if ($n -gt 0) {
                    $buf = New-Object byte[] $n; [void]$f.Seek($Log.Pos, 'Begin'); $n = $f.Read($buf, 0, $n)
                    # 只取到最后一个换行，半行留到下次，免得把一个汉字切开
                    $last = [Array]::LastIndexOf($buf, [byte]10, $n - 1)
                    if ($last -ge 0) {
                        $Log.Pos += $last + 1; $lines = [Text.Encoding]::UTF8.GetString($buf, 0, $last) -split "`r?`n"
                        if ($cut) { $lines = $lines | Select-Object -Skip 1 }
                        foreach ($l in $lines) {
                            # 报错的后续行没有时间，沿用上一行的级别
                            if ($l -match '^\[[^\]]*\](?: \[[^\]]*/(\w+)\])?') { $Log.Level = if ($l -match '^\[[^\]]*[ /]?WARN\]|/WARN\]') { 'warn' } elseif ($l -match '^\[[^\]]*(ERROR|FATAL)\]|/(ERROR|FATAL)\]') { 'error' } else { 'info' } }
                            Add-Line ($l -replace '§.', '' -replace "`t", '    ' -replace '\x1b\[[0-9;]*m', '') $Log.Level
                        }
                    }
                }
            } finally { $f.Close() }
        } catch { if (-not $LogItems.Count) { Add-Line "读不了日志：$($_.Exception.Message)" 'error' } }
    } elseif (-not $LogItems.Count) { Add-Line '还没有日志，启动后会出现在这里。' 'info' }
    $reply = $null
    while ($Sync.Replies.TryDequeue([ref]$reply)) { if ($reply.Id -eq $Log.Id) { Add-Line "> $($reply.Command)" 'sent'; if ($reply.Text) { foreach ($l in $reply.Text -split "`n") { Add-Line $l 'sent' } } } }
    while ($LogItems.Count -gt 3000) { $LogItems.RemoveAt(0) }
    if ($end -and $LogItems.Count -ne $before) { $shown = $ui.LogList.Items.Count; if ($shown) { $ui.LogList.ScrollIntoView($ui.LogList.Items[$shown - 1]) } }
}
function Update-Filter {
    $script:FilterText = $ui.LogFilter.Text.Trim(); $script:FilterLevel = if ($ui.LevelError.IsChecked) { 'error' } elseif ($ui.LevelWarn.IsChecked) { 'warn' } else { '' }
    if (-not $FilterText -and -not $FilterLevel) { $LogView.Filter = $null }
    else { $LogView.Filter = [Predicate[object]] { param($i) (-not $FilterLevel -or $i.Level -eq 'error' -or ($FilterLevel -eq 'warn' -and $i.Level -eq 'warn')) -and (-not $FilterText -or $i.Text.IndexOf($FilterText, [StringComparison]::OrdinalIgnoreCase) -ge 0) } }
    if ($ui.LogList.Items.Count) { $ui.LogList.ScrollIntoView($ui.LogList.Items[$ui.LogList.Items.Count - 1]) }
}
$ui.LogFilter.Add_TextChanged({ Update-Filter }); foreach ($n in 'LevelAll', 'LevelWarn', 'LevelError') { $ui[$n].Add_Checked({ Update-Filter }) }
$ui.LogList.Add_KeyDown({ if ($_.Key -eq 'C' -and [Windows.Input.Keyboard]::Modifiers -eq 'Control') { $picked = @($LogItems | Where-Object { $ui.LogList.SelectedItems.Contains($_) }); if ($picked) { try { [Windows.Clipboard]::SetText($picked.Text -join "`r`n"); Show-Toast "已复制 $($picked.Count) 行" $false } catch {} } } })
function Send-Now([string]$text) { $Sync.Commands.Enqueue(@{ Kind = 'command'; Id = $Log.Id; Text = $text }); if (-not $History.Count -or $History[$History.Count - 1] -ne $text) { $History.Add($text) }; $script:HistoryAt = $History.Count; $ui.CommandText.Text = '' }
function Send-Line([string]$text) {
    $text = $text.Trim() -replace '^/', ''
    if (-not $text) { return }
    if ((Get-Svc $Log.Id).State -ne 'up') { Show-Toast "$((Get-Svc $Log.Id).Name)没有运行，不能发命令" $true; return }
    if ($text -match '^(minecraft:|bukkit:)?(stop|restart|reload|end|shutdown|op|deop|kill|ban|whitelist)\b|\brun (stop|op|kill)\b') { Show-Dialog '这条命令影响较大' "确定在$((Get-Svc $Log.Id).Name)执行吗？`n$text" '执行' { param($d) Send-Now $d } $text; return }
    Send-Now $text
}
$ui.SendCommand.Add_Click({ Send-Line $ui.CommandText.Text })
$ui.CommandText.Add_PreviewKeyDown({
    if ($_.Key -eq 'Return') { Send-Line $ui.CommandText.Text; $_.Handled = $true }
    if ($_.Key -eq 'Up' -or $_.Key -eq 'Down') { $script:HistoryAt = [Math]::Max(0, [Math]::Min($History.Count, $script:HistoryAt + $(if ($_.Key -eq 'Up') { -1 } else { 1 }))); $ui.CommandText.Text = if ($script:HistoryAt -lt $History.Count) { $History[$script:HistoryAt] } else { '' }; $ui.CommandText.CaretIndex = $ui.CommandText.Text.Length; $_.Handled = $true }
})

# 日志页的标题和右边一列：正在看的这个服务器
$OpenFolder = { param($d) if ($Demo -and $Test) { $script:Opened = $d } else { Start-Process explorer.exe "`"$d`"" } }
$ui.LogFolder.Add_Click({ & $OpenFolder (Get-Svc $Log.Id).Dir }); $ui.LogStart.Add_Click({ Add-Job @{ Kind = 'start'; Id = $Log.Id } }); $ui.LogRestart.Add_Click({ Confirm-Stop $Log.Id 'restart' }); $ui.LogStop.Add_Click({ Confirm-Stop $Log.Id 'stop' })
$ui.OneAuto.Add_Click({ Switch-Auto $Log.Id; Update-One }); $ui.OneElastic.Add_Click({ Switch-Elastic $Log.Id; Update-One })
$ui.OneMemoryMore.Add_Click({ $ui.NavMemory.IsChecked = $true }); $ui.OneTimeSet.Add_Click({ $ui.NavTime.IsChecked = $true }); $ui.OneTimeMore.Add_Click({ $Sync.Commands.Enqueue(@{ Kind = 'extend'; Id = $Log.Id; Value = 30 }) })
function Update-One {
    $s = Get-Svc $Log.Id; if (-not $s) { return }
    $up = $s.State -eq 'up'; $busy = [bool]$Sync.Job; $game = $s.Kind -eq 'backend'
    $ui.LogTitle.Text = $s.Name; $ui.LogState.Text = "$(if ($s.Problem) { $s.Problem } else { switch ($s.State) { 'up' { '运行中' } 'starting' { '正在启动' } default { '没有运行' } } })，端口 $($s.Port)$(if ($up -and $s.Started) { "，已运行 $(Format-Span $s.Started)" })"
    Set-Show $ui.LogStart ($s.State -eq 'down' -and -not $s.Blocked); Set-Show $ui.LogRestart $up; Set-Show $ui.LogStop $up; foreach ($b in 'LogStart', 'LogRestart', 'LogStop') { $ui[$b].IsEnabled = -not $busy }
    $ui.OneOnline.Text = if ($up) { "$($s.Online)" } else { '–' }; $ui.OneMax.Text = if ($up) { "在线，上限 $($s.Max)" } else { '在线' }; $ui.OneTps.Text = if ($up -and $s.Tune) { "$($s.Tune.tps)" } else { '–' }; $ui.OneCpu.Text = if ($up -and $null -ne $s.Cpu) { '{0:0}%' -f ($s.Cpu * 100) } else { '–' }
    $ui.OneMemory.Text = if ($up) { "$(Format-Gb $s.Memory) / $($s.Limit) GB" } elseif ($s.Limit) { "上限 $($s.Limit) GB" } else { '' }; $ui.OneMemoryBar.Value = if ($up -and $s.Limit) { [Math]::Min(1.0, $s.Memory / 1GB / $s.Limit) } else { 0 }
    $ui.OneAuto.IsChecked = [bool]$s.Auto; $ui.OneElastic.IsChecked = [bool]$s.Elastic; Set-Show $ui.OneElasticRow $game
    $timed = [bool]$TimeRows[$s.Id]; Set-Show $ui.OneTimeCard $timed; if ($timed) { $ui.OneTime.Text = Get-TimeNote $s; Set-Show $ui.OneTimeMore ([bool]$s.Plan.Until) }
    $names = @($s.Names | Where-Object { $_ }); Set-Show $ui.OnePlayersCard ($up -and [bool]$names)
    if ($ui.OnePlayers.Tag -ne "$names") {
        $ui.OnePlayers.Tag = "$names"; $ui.OnePlayers.Children.Clear()
        foreach ($n in $names) { $r = New-Part '<TextBlock Margin="0,3"/>'; $r.Text = $n; [void]$ui.OnePlayers.Children.Add($r) }
        if ($s.Online -gt $names.Count) { $r = New-Part '<TextBlock Margin="0,3" Foreground="{DynamicResource Soft}"/>'; $r.Text = "还有 $($s.Online - $names.Count) 人"; [void]$ui.OnePlayers.Children.Add($r) }
    }
}
# 不在总览时，任务进度显示在右下角
$ui.JobFloat.Add_Click({ $ui.NavHome.IsChecked = $true })
function Update-Float {
    $on = [bool]$Sync.Job -and -not $ui.NavHome.IsChecked; $was = $ui.JobFloat.Visibility -eq 'Visible'; Set-Show $ui.JobFloat $on; if (-not $on) { return }
    $steps = $Sync.Steps.ToArray(); $done = @($steps | Where-Object State -in 'ok', 'skip', 'warn').Count; $ui.JobName.Text = $Sync.Job; $ui.JobStep.Text = "$(($steps | Where-Object State -eq 'run' | Select-Object -First 1).Name)"; $ui.JobBar.Value = $done / [Math]::Max(1, $steps.Count)
    if (-not $was) { Move-In $ui.JobFloat 0 0 20 }
}

# ---------- 内存、数据库、运行记录 ----------
function Update-Memory($snap) {
    $sum = 0
    foreach ($s in $snap.Services | Where-Object Kind -ne 'console') {
        $m = $MemoryRows[$s.Id]; $wait = $null -ne $s.LimitWait; $goal = if ($wait) { $s.LimitWait } else { $s.Limit }; $live = $s.ElasticNow -and $s.State -ne 'down'; $sum += if ($live -and $s.Goal) { $s.Goal } elseif (($s.Elastic -or $s.Plan.Rest) -and $s.State -eq 'down') { 0 } else { $goal }; $on = $s.State -ne 'down'
        $m.FindName('Now').Text = $(if ($s.Limit) { "现在 $($s.Limit) GB" } else { '启动脚本里没有认出内存设置' }) + $(if ($wait) { "，重启后改为 $($s.LimitWait) GB" })
        if ($s.ElasticNow) { $m.FindName('Now').Text = $(if ($live -and $s.Goal) { "现在分到 $($s.Goal) GB，" }) + "上限 $($s.Limit) GB" + $(if ($wait) { "，重启后改为 $($s.LimitWait) GB" }) }
        $box = $m.FindName('Value'); if ($m.Tag -ne "$goal") { $m.Tag = "$goal"; $box.Text = "$goal" }
        $m.FindName('TagText').Text = if ($wait) { '等待重启' } elseif ($on) { "需重启$($s.Name)" } else { '下次启动生效' }
        $m.FindName('Tag').Background = Get-Brush $(if ($wait) { 'WaitBg' } else { 'Hover' })
        $m.FindName('TagText').Foreground = Get-Brush $(if ($wait) { 'Wait' } else { 'Soft' })
        Set-Show $m.FindName('Tag') ($wait -or ($s.Elastic -ne $s.ElasticNow -and $on) -or (-not $s.Auto -and -not $s.Elastic))
        foreach ($n in 'Value', 'Unit', 'Save') { Set-Show $m.FindName($n) ($s.Elastic -or -not $s.Auto) }
        $m.FindName('Auto').Content = if ($s.Auto) { '改为手动' } else { '改为自动' }
        $m.FindName('Now').Text += if ($s.Elastic -and $s.ElasticNow) { '，动态内存' } elseif ($s.Elastic) { '，启动后改用动态内存' } elseif ($s.ElasticNow) { '，启动后改回固定内存' } elseif ($s.Auto) { '，自动分配' } else { '，手动设置' }
        $m.FindName('Elastic').Content = if ($s.Elastic) { '关闭动态内存' } else { '动态内存' }; $turn = $s.Elastic -ne $s.ElasticNow; if ($turn -and $on) { $m.FindName('TagText').Text = '等待重启'; $m.FindName('Tag').Background = Get-Brush 'WaitBg'; $m.FindName('TagText').Foreground = Get-Brush 'Wait' }
        $level = switch ($s.Priority) { 'AboveNormal' { '优先级高' } 'BelowNormal' { '优先级低，给忙的子服让路' } 'Normal' { '优先级正常' } default { '' } }
        $t = $s.Tune; $m.FindName('Load').Text = (@(if ($s.State -eq 'up' -and $t) { "TPS $($t.tps)，每刻 $($t.mspt) 毫秒，视距 $($t.view)，模拟距离 $($t.simulation)$(if ($t.view -lt $t.fullView -or $t.simulation -lt $t.fullSimulation) { '（正在降低以缓解卡顿）' })" }) + @($level | Where-Object { $_ })) -join '，'
        $m.FindName('Load').Foreground = Get-Brush $(if ($t -and $t.mspt -ge 45) { 'Wait' } else { 'Soft' }); Set-Show $m.FindName('Load') ([bool]$m.FindName('Load').Text)
        $m.FindName('Save').IsEnabled = [bool]$s.Limit; $box.IsEnabled = [bool]$s.Limit
        Set-Show $m.FindName('Restart') (($wait -or $turn) -and $s.State -eq 'up'); $m.FindName('Restart').IsEnabled = -not $Sync.Job
    }
    $total = $snap.Host.MemTotal / 1GB; $tight = $sum -gt $total - 4
    $ui.PlanText.Text = '{0:0.#} / {1:0} GB' -f $sum, $total; $ui.PlanBar.Value = [Math]::Min(1.0, $sum / $total); $ui.PlanBar.Foreground = Get-Brush $(if ($tight) { 'Bad' } else { 'Fill' })
    $c = $snap.Machine; $ui.CpuNote.Text = "$($c.Name)，$($c.Cores) 线程，单核速度$(@('', '偏慢', '中等', '较快')[$c.Grade])。Minecraft 主要吃单核。"
    $ui.PlanNote.Text = if ($tight) { '占用太多了。至少给系统和数据库留 4 GB，不然整机会变卡。' } else { '给系统和数据库留 {0:0.#} GB，够用。' -f ($total - $sum) }
}
function Update-Db($snap) {
    $ui.DbDot.Fill = Get-Brush $(if ($snap.Db.Up) { 'Good' } else { 'Bad' }); $ui.DbState.Text = if ($snap.Db.Up) { '数据库运行中' } else { '数据库没有运行' }; $ui.DbName.Text = if ($snap.Db.Name) { "$($snap.Db.Name)，端口 $($snap.Db.Port)" } else { '没找到 PostgreSQL 服务' }
    Set-Show $ui.DbStart (-not $snap.Db.Up); Set-Show $ui.DbStop $snap.Db.Up; foreach ($b in 'DbStart', 'DbStop', 'Export') { $ui[$b].IsEnabled = -not $Sync.Job }
    $key = "n$($snap.Backups.Name -join '|')"
    if ($ui.BackupRows.Tag -eq $key) { return }
    $ui.BackupRows.Tag = $key; $ui.BackupRows.Children.Clear()
    if (-not $snap.Backups.Count) { $t = New-Part '<TextBlock Foreground="{DynamicResource Soft}" Margin="0,10"/>'; $t.Text = '还没有备份。活动前建议导出一份。'; [void]$ui.BackupRows.Children.Add($t) }
    foreach ($b in $snap.Backups) { $r = New-Part '<DockPanel Margin="0,7"><TextBlock DockPanel.Dock="Right" Foreground="{DynamicResource Soft}"/><TextBlock Width="170"/><TextBlock Foreground="{DynamicResource Soft}" FontFamily="Cascadia Mono, Consolas" FontSize="13"/></DockPanel>'; $r.Children[0].Text = '{0:0.0} MB' -f ($b.Size / 1MB); $r.Children[1].Text = '{0:M月d日 HH:mm:ss}' -f $b.Time; $r.Children[2].Text = $b.Name; [void]$ui.BackupRows.Children.Add($r) }
}
$ui.DbStart.Add_Click({ Add-Job @{ Kind = 'db-start' } })
function Stop-Db { Show-Dialog '停止数据库' '登录、权限组都要用数据库。停止后新玩家进不来，权限也会失效。只在搬家或关机前停止。' '停止' { Add-Job @{ Kind = 'db-stop' } } }
$ui.DbStop.Add_Click({ Stop-Db })
$ui.Export.Add_Click({
    $job = @{ Kind = 'export'; Close = [bool]$ui.ExportClose.IsChecked; StopDb = [bool]$ui.ExportStop.IsChecked }
    if (-not $job.Close -and -not $job.StopDb) { Add-Job $job; $ui.NavHome.IsChecked = $true; return }
    $n = Get-PlayerCount
    Show-Dialog '导出数据库' ($(if ($job.Close) { "会先关闭子服，$(if ($n) { "现在有 $n 人在线，会公告倒计时 10 秒。" } else { '现在没有人在线。' })" }) + $(if ($job.StopDb) { '导出后停止数据库。' }) + '完成后可以用“一键启动”恢复。') '开始' { param($d) Add-Job $d; $ui.NavHome.IsChecked = $true } $job
})
$ui.OpenBackups.Add_Click({ $d = Join-Path $Here 'backups'; [void](New-Item -ItemType Directory $d -Force); Start-Process explorer.exe "`"$d`"" })
function Update-History {
    $all = $Sync.Log.ToArray()
    if ($ui.HistoryRows.Tag -eq $all.Count -and $ui.HistoryRows.Children.Count) { return }
    $ui.HistoryRows.Tag = $all.Count; $ui.HistoryRows.Children.Clear()
    if (-not $all.Count) { $t = New-Part '<TextBlock Foreground="{DynamicResource Soft}" Margin="0,12"/>'; $t.Text = '还没有做过操作。'; [void]$ui.HistoryRows.Children.Add($t) }
    foreach ($l in $all | Select-Object -Last 200 | Sort-Object Time -Descending) { $r = New-Part '<DockPanel Margin="0,7"><TextBlock Width="92" Foreground="{DynamicResource Soft}"/><TextBlock TextWrapping="Wrap"/></DockPanel>'; $r.Children[0].Text = '{0:HH:mm:ss}' -f $l.Time; $r.Children[1].Text = $l.Text; if ($l.Level -eq 'error') { $r.Children[1].SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Bad') }; [void]$ui.HistoryRows.Children.Add($r) }
}

# ---------- 更新 ----------
$ui.VersionText.Text = "版本 $Version · "
$ui.CheckUpdate.Add_Click({ if ($Sync.Update.State -eq 'ready') { Show-Update } else { $Sync.CheckNow = $true } })
$ui.UpdateGo.Add_Click({ Show-Update })
function Show-Update {
    $u = $Sync.Update
    Show-Dialog "更新到 $($u.Version)" "$(if ($u.Changes) { "$($u.Changes)`n`n" })部署器窗口会关掉再打开，控制面板有变化时会断开几秒，要重新登录。子服和代理不停，玩家不会掉线，设置都保留。" '更新' { Add-Job @{ Kind = 'update' }; $ui.NavHome.IsChecked = $true }
    Set-DialogLink '在 GitHub 上看完整说明' $u.Page
}
function Update-Version {
    $u = $Sync.Update; $ready = $u.State -eq 'ready' -and -not $Sync.Restart
    Set-Show $ui.UpdateCard $ready; if ($ready) { $ui.UpdateText.Text = "新版 $($u.Version) 已经下载好"; $ui.UpdateGo.IsEnabled = -not $Sync.Job }
    $say = if ($Sync.CheckNow -and $u.State -ne 'loading') { '正在检查' } elseif ($u.State -eq 'loading') { "正在下载 $($u.Version)$(if ($u.Text) { "：$($u.Text)" })" } else { '检查更新' }
    if ($ui.CheckUpdate.Tag -ne $say) { $ui.CheckUpdate.Tag = $say; $ui.CheckUpdate.Inlines.Clear(); [void]$ui.CheckUpdate.Inlines.Add($say) }
}
# 更新装好后，等手上的任务都做完再换新窗口。连着两次都空闲才算，免得漏掉刚取出来的任务
$script:Idle = 0
function Open-Again {
    $script:Idle = if ($Sync.Job -or $Sync.Jobs.Count) { 0 } else { $script:Idle + 1 }
    if ($script:Idle -lt 2) { return }
    $go = "-NoProfile -STA -ExecutionPolicy Bypass -File `"$(Join-Path $Source 'launcher.ps1')`" -Updated"
    if ($Test) { $script:Reopened = $go; return }
    $script:Quit = $true; $app = Join-Path $Root 'JMSL.exe'
    try { if ($Exe -and (Test-Path -LiteralPath $app)) { Start-Process $app -WorkingDirectory $Root -ArgumentList '-Updated' } else { Start-Process powershell.exe -WorkingDirectory $Root -ArgumentList $go }; $Window.Close() }
    catch { $Sync.Restart = $false; Show-Toast '新版已经装好，请自己关掉这个窗口再打开' $true }
}

# ---------- 刷新 ----------
$script:Started = $false; $script:Shape = ''
# 换页、换主题也会触发刷新，可能插进还没画完的一次里。同一时间只画一次，漏掉的由半秒后的下一次补上
function Update-Window {
    if ($script:Drawing) { return }
    $script:Drawing = $true; try { Update-All } finally { $script:Drawing = $false }
}
function Update-All {
    $t = $null
    while ($Sync.Toasts.TryDequeue([ref]$t)) { Show-Toast $t.Text $t.Bad; if ($Tray -and -not $Window.IsVisible) { $Tray.ShowBalloonTip(6000, $Brand.Name, $t.Text, $(if ($t.Bad) { 'Warning' } else { 'Info' })) } }
    if ($ShowMe -and $ShowMe.WaitOne(0)) { Show-Window }
    foreach ($e in @($ui.Toasts.Children)) { if ($e.Tag -lt (Get-Date)) { $ui.Toasts.Children.Remove($e) } }
    Update-Version; if ($Sync.Restart) { Open-Again }
    $snap = $Sync.Snapshot
    if (-not $snap) { if ($Sync.MonitorError) { $ui.LiveText.Text = $Sync.MonitorError; $ui.Subtitle.Text = $Sync.MonitorError }; return }
    # velocity.toml 增删子服后重新生成
    $shape = "$($snap.Db.Used)|" + (($snap.Services | ForEach-Object { "$($_.Id):$($_.Port)" }) -join ',')
    if ($shape -ne $script:Shape) { $script:Shape = $shape; Initialize-Services $snap.Services; if ($snap.Services.Count) { Select-Log ($snap.Services[0].Id) }; Set-Show $ui.NavDb $snap.Db.Used }
    Update-Looks $snap; Switch-Motion; Update-Taskbar $snap
    if ($ui.NavHome.IsChecked) { Update-Home $snap; Update-Steps }
    else { $ui.LiveText.Text = if ($Sync.Job) { $Sync.Job } else { "$(Get-PlayerCount) 人在线$(if ($script:Todo) { "，$($script:Todo) 个问题" })" }; $ui.LiveDot.Fill = Get-Brush $(if ($Sync.Job) { 'Wait' } elseif ($script:Todo) { 'Bad' } else { 'Good' }); $ui.Clock.Text = '更新于 {0:HH:mm:ss}' -f $snap.Time }
    if ($ui.NavNew.IsChecked) { Update-New }
    Update-Problems $snap; Update-Sides $snap; Update-Float; if ($ui.NavLog.IsChecked) { Update-Log; Update-One }
    if ($ui.NavMemory.IsChecked) { Update-Memory $snap }
    if ($ui.NavTime.IsChecked) { Update-Times $snap }
    if ($ui.NavDb.IsChecked) { Update-Db $snap }
    if ($ui.NavHistory.IsChecked) { Update-History }
    # 打开就自动启动还没运行的服务。新项目要先由用户点“一键部署”
    if (-not $script:Started) { $script:Started = $true; if ($Updated) { Show-Toast "已更新到 $Version" $false } elseif (-not $Demo -and -not $Test -and ($snap.Services | Where-Object Kind -eq 'backend') -and (-not $snap.Fresh -or ($snap.Services | Where-Object Kind -eq 'proxy'))) { $Sync.Jobs.Enqueue(@{ Kind = 'start-all' }) } }
}
$Timer = New-Object Windows.Threading.DispatcherTimer; $Timer.Interval = [TimeSpan]::FromMilliseconds(500);
# 错误要在这里面接住，抛出去的话定时器就不再走了，画面会一直停着
$Timer.Add_Tick({ try { Update-Window } catch { Save-Error $_.Exception $_.ScriptStackTrace } })
# 界面上出一次错不该让整个窗口退出：记下准确位置，接着用。同一个错只记一次
$Errors = @{}
function Save-Error($e, [string]$at) {
    if (-not $at) { $at = if ($e.ErrorRecord) { $e.ErrorRecord.ScriptStackTrace } else { $e.StackTrace } }; $text = "界面出错：$($e.Message)`r`n$at"
    if ($Errors[$text]) { return }; $Errors[$text] = $true
    [void]$Sync.Log.Add([pscustomobject]@{ Time = Get-Date; Text = "界面出错：$($e.Message)"; Level = 'error' })
    try { [IO.File]::AppendAllText((Join-Path $Here 'launcher.log'), ('[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $text) + "`r`n", (New-Object Text.UTF8Encoding $true)) } catch {}
    $Sync.Toasts.Enqueue([pscustomobject]@{ Text = '界面刚才出了点错，不影响服务器。详情在 deploy\launcher.log'; Bad = $true })
}
if (-not $Test) { $Window.Dispatcher.Add_UnhandledException({ $_.Handled = $true; Save-Error $_.Exception }) }

$ui.Min.Add_Click({ $Window.WindowState = 'Minimized' })
$ui.Max.Add_Click({ $Window.WindowState = if ($Window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
# 无边框窗口最大化时会超出屏幕一圈，用边距补回来
$Window.Add_StateChanged({ $ui.Root.Margin = if ($Window.WindowState -eq 'Maximized') { '7' } else { '0' } })
# ---------- 屏幕自适应 ----------
# 内容比例：窗口小于 1100×720 时整体等比缩小，很大时放大，中间保持原样
function Get-Fit([double]$w, [double]$h) {
    $s = [Math]::Min($w / 1100, $h / 720); if ($s -ge 1) { $s = [Math]::Max(1.0, [Math]::Min($w / 1700, $h / 1060)) }
    [Math]::Round([Math]::Max(0.55, [Math]::Min(1.6, $s)), 3)
}
function Set-Fit([double]$w, [double]$h) {
    $s = Get-Fit $w $h; if ($s -eq $script:Fit) { return }; $script:Fit = $s
    $ui.Root.LayoutTransform = New-Object Windows.Media.ScaleTransform $s, $s
    # Display 模式只适合原尺寸，缩放后字距会乱
    [Windows.Media.TextOptions]::SetTextFormattingMode($ui.Root, $(if ($s -eq 1) { 'Display' } else { 'Ideal' }))
    [Windows.Shell.WindowChrome]::GetWindowChrome($Window).CaptionHeight = 42 * $s
}
# 窗口不超过屏幕去掉任务栏以后的部分，居中。打开时和分辨率变化时调用
function Set-WindowSize($area) {
    $script:ScreenKey = "$area"
    $Window.MaxWidth = $area.Width + 14; $Window.MaxHeight = $area.Height + 14
    $Window.MinWidth = [Math]::Min(640, $area.Width); $Window.MinHeight = [Math]::Min(420, $area.Height)
    $Window.Width = [Math]::Min(1240, $area.Width - 16); $Window.Height = [Math]::Min(820, $area.Height - 16)
    $Window.Left = $area.Left + ($area.Width - $Window.Width) / 2; $Window.Top = $area.Top + ($area.Height - $Window.Height) / 2
}
Set-WindowSize ([Windows.SystemParameters]::WorkArea); Set-Fit $Window.Width $Window.Height
$Window.Add_SizeChanged({ $m = if ($Window.WindowState -eq 'Maximized') { 14 } else { 0 }; Set-Fit ($Window.ActualWidth - $m) ($Window.ActualHeight - $m) })
$ScreenTimer = New-Object Windows.Threading.DispatcherTimer; $ScreenTimer.Interval = '0:0:1'
$ScreenTimer.Add_Tick({ $a = [Windows.SystemParameters]::WorkArea; if ("$a" -ne $script:ScreenKey) { Set-WindowSize $a } }); $ScreenTimer.Start()
$ui.Close.Add_Click({ $Window.Close() })
# ---------- 任务栏和右下角 ----------
$script:Quit = $false; $script:Told = $false; $Tray = $null
function Show-Window { if (-not $Window.IsVisible) { $Window.Show() }; if ($Window.WindowState -eq 'Minimized') { $Window.WindowState = 'Normal' }; [void]$Window.Activate() }
function New-Picture([string]$data, [string]$fill) { $d = New-Object Windows.Media.GeometryDrawing((New-Object Windows.Media.BrushConverter).ConvertFromString($fill), $null, [Windows.Media.Geometry]::Parse($data)); $p = New-Object Windows.Media.DrawingImage $d; $p.Freeze(); $p }
# 图标角上的小圆点，和缩略图下面的两个按钮
$Badge = @{ bad = New-Picture 'M8,0 A8,8 0 1 1 7.99,0 Z' '#FF766C'; wait = New-Picture 'M8,0 A8,8 0 1 1 7.99,0 Z' '#FFA05C' }
$ThumbStart = New-Object Windows.Shell.ThumbButtonInfo; $ThumbStart.Description = '一键启动'; $ThumbStart.ImageSource = New-Picture 'M3,1 L15,8 L3,15 Z' '#FFDA4D'
$ThumbStart.Add_Click({ Add-Job @{ Kind = 'start-all' } })
$ThumbPanel = New-Object Windows.Shell.ThumbButtonInfo; $ThumbPanel.Description = '打开控制面板'; $ThumbPanel.ImageSource = New-Picture 'M1,2 H15 V14 H1 Z M3,6 V12 H13 V6 Z' '#F5F2EA'; $ThumbPanel.Add_Click({ Open-Panel })
[void]$ui.Task.ThumbButtonInfos.Add($ThumbStart); [void]$ui.Task.ThumbButtonInfos.Add($ThumbPanel)
function Update-Taskbar($snap) {
    $game = @($snap.Services | Where-Object { $_.Kind -eq 'proxy' -or ($_.Kind -eq 'backend' -and $_.Joined) }); $down = @($game | Where-Object { $_.State -eq 'down' -and -not $_.Plan.Rest }); $wait = @($game | Where-Object State -eq 'starting')
    # 做任务时图标上走进度条，失败变红，看过窗口才消掉
    $steps = $Sync.Steps.ToArray()
    if ($Sync.Job) { $done = @($steps | Where-Object State -in 'ok', 'skip', 'warn').Count; $ui.Task.ProgressState = if ($done) { 'Normal' } else { 'Indeterminate' }; $ui.Task.ProgressValue = $done / [Math]::Max(1, $steps.Count); $script:Seen = $false }
    elseif ($Sync.JobFailed -and -not $script:Seen) { $ui.Task.ProgressState = 'Error'; $ui.Task.ProgressValue = 1; if ($Window.IsActive) { $script:Seen = $true } }
    else { $ui.Task.ProgressState = 'None' }
    $ui.Task.Overlay = if ($Sync.Job) { $null } elseif ($wait) { $Badge.wait } elseif ($down) { $Badge.bad } else { $null }
    $ThumbStart.IsEnabled = [bool]$down -and -not $Sync.Job; $ThumbPanel.IsEnabled = [bool]($snap.Services | Where-Object { $_.Kind -eq 'console' -and $_.State -eq 'up' })
    $say = if ($Sync.Job) { $Sync.Job } elseif (-not $game) { '还没有服务器' } elseif ($wait) { '正在启动' } elseif ($down) { "$($down.Count) 个没有运行" } else { "全部运行正常，$(Get-PlayerCount) 人在线" }
    $ui.Task.Description = $say
    if ($Tray) { $Tray.Text = "JMSL：$say".Substring(0, [Math]::Min(60, "JMSL：$say".Length)); $TrayItems.Start.Enabled = $ThumbStart.IsEnabled; $TrayItems.Panel.Enabled = $ThumbPanel.IsEnabled }
}
$TrayItems = @{}
function New-Tray {
    $n = New-Object Windows.Forms.NotifyIcon; $b = New-Object Drawing.Bitmap (Join-Path $Source 'tray.png'); $n.Icon = [Drawing.Icon]::FromHandle($b.GetHicon()); $n.Text = $Brand.Title
    $m = New-Object Windows.Forms.ContextMenuStrip; $m.ShowImageMargin = $false
    $a = $m.Items.Add('打开 JMSL'); $a.Font = New-Object Drawing.Font($a.Font, [Drawing.FontStyle]::Bold); $a.Add_Click({ Show-Window })
    $TrayItems.Start = $m.Items.Add('一键启动'); $TrayItems.Start.Add_Click({ Add-Job @{ Kind = 'start-all' } })
    $TrayItems.Panel = $m.Items.Add('打开控制面板'); $TrayItems.Panel.Add_Click({ Open-Panel })
    [void]$m.Items.Add('-'); $a = $m.Items.Add('退出（服务器继续运行）'); $a.Add_Click({ $script:Quit = $true; $Window.Close() })
    $n.ContextMenuStrip = $m; $n.Add_DoubleClick({ Show-Window }); $n.Visible = $true; $n
}
# exe 装在 jmsl-exe.jar 里随更新一起来：旧版的更新程序只换 deploy 里的几种文件，这样老用户更新后也有 JMSL.exe
function Update-Exe {
    $pack = Join-Path $Source 'jmsl-exe.jar'; $app = Join-Path $Root 'JMSL.exe'
    if ($Source -ne $Here -or -not (Test-Path -LiteralPath $pack)) { return }
    try {
        Remove-Item -LiteralPath "$app.old" -Force -ErrorAction SilentlyContinue
        $z = [IO.Compression.ZipFile]::OpenRead($pack); try { [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('JMSL.exe'), "$app.new", $true) } finally { $z.Dispose() }
        $have = Test-Path -LiteralPath $app
        if ($have -and (Get-FileHash -LiteralPath $app).Hash -eq (Get-FileHash -LiteralPath "$app.new").Hash) { Remove-Item -LiteralPath "$app.new"; return }
        # 正在运行的 exe 不能覆盖，但可以改名
        if ($have) { Move-Item -LiteralPath $app "$app.old" -Force }
        Move-Item -LiteralPath "$app.new" $app
        if (-not $have) { Show-Toast '以后双击 JMSL.exe 就能打开，可以把它固定到任务栏' $false }
    } catch { $Sync.Toasts.Enqueue([pscustomobject]@{ Text = "没能放好 JMSL.exe：$($_.Exception.Message)"; Bad = $true }) }
}
$Window.Add_Closing({
    # 点叉只是收到右下角，从那里的菜单才真正退出
    if ($Tray -and -not $script:Quit) { $_.Cancel = $true; $Window.Hide(); if (-not $script:Told) { $script:Told = $true; $Tray.ShowBalloonTip(5000, 'JMSL 还在运行', '已收到右下角，双击图标打开。右键可以退出。', 'Info') }; return }
    if ($Sync.Job -and -not $script:Force) { $_.Cancel = $true; Show-Window; Show-Dialog '还没做完' "$($Sync.Job)。现在关窗口会停在半路，比如子服关了却没有再启动。" '仍要关闭' { $script:Force = $true; $script:Quit = $true; $Window.Close() }; $script:Quit = $false } })

if ($Test) { . $Test }
else {
    if (-not $Demo) { Update-Exe }
    $Tray = New-Tray; $Timer.Start()
    $Window.Add_Closed({ [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })
    $Window.Show(); [Windows.Threading.Dispatcher]::Run()
    $Timer.Stop(); $Tray.Visible = $false; $Tray.Dispose()
}
$Sync.Exit = $true
# 后台可能正停在等待里，给它们一点时间收尾；服务器是独立进程，不受影响
Start-Sleep -Milliseconds 400
[Environment]::Exit(0)
