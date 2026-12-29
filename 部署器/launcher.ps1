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

# 界面只用里面的时间函数、版本号和新建时的检查
. (Join-Path $Source 'schedule.ps1'); . (Join-Path $Source 'update.ps1'); . (Join-Path $Source 'create.ps1')
function Get-Brush([string]$key) { $ui.Root.FindResource($key) }
function New-Part([string]$xaml) { [Windows.Markup.XamlReader]::Parse(($xaml -replace '^<(\w+)', '<$1 xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"')) }
function Set-Show($element, [bool]$on) { $element.Visibility = if ($on) { 'Visible' } else { 'Collapsed' } }
function Format-Gb([double]$bytes) { '{0:0.0} GB' -f ($bytes / 1GB) }
function Format-Span($from) { $s = (Get-Date) - $from; if ($s.TotalDays -ge 1) { '{0} 天 {1} 小时' -f [int][Math]::Floor($s.TotalDays), $s.Hours } elseif ($s.TotalHours -ge 1) { '{0} 小时 {1} 分' -f $s.Hours, $s.Minutes } else { '{0} 分钟' -f [Math]::Max(0, $s.Minutes) } }
function Get-Svc([string]$id) { $Sync.Snapshot.Services | Where-Object Id -eq $id | Select-Object -First 1 }

# 弹窗：确认后把任务交给后台。$Then 是脚本块，用到的数据放在 $Data 里
function Show-Dialog([string]$title, [string]$text, [string]$yes, [scriptblock]$then, $data) {
    $ui.DialogTitle.Text = $title; $ui.DialogText.Text = $text; $ui.DialogYes.Content = $yes; $ui.DialogYes.Tag = @{ Then = $then; Data = $data }
    Set-Show $ui.DialogLink $false; Set-Show $ui.Dialog $true; [void]$ui.DialogNo.Focus()
}
function Open-Page([string]$url) { if ($Demo -and $Test) { $script:Opened = $url } else { try { Start-Process $url } catch { Show-Toast "打不开浏览器，请手动访问 $url" $true } } }
$ui.Author.Add_Click({ Open-Page $Brand.Author }); $ui.DialogUrl.Add_Click({ Open-Page $ui.DialogUrl.Tag })
function Set-DialogLink([string]$text, [string]$url) { $ui.DialogUrl.Inlines.Clear(); [void]$ui.DialogUrl.Inlines.Add($text); $ui.DialogUrl.Tag = $url; Set-Show $ui.DialogLink $true }
$ui.DialogNo.Add_Click({ Set-Show $ui.Dialog $false })
$ui.DialogYes.Add_Click({ Set-Show $ui.Dialog $false; $t = $ui.DialogYes.Tag; & $t.Then $t.Data })
$ui.Dialog.Add_KeyDown({ if ($_.Key -eq 'Escape') { Set-Show $ui.Dialog $false } })
function Show-Toast([string]$text, [bool]$bad) {
    $t = New-Part '<Border Background="#1E1D1B" BorderThickness="1" CornerRadius="10" Padding="16,11" Margin="0,8,0,0"><TextBlock TextWrapping="Wrap"/></Border>'
    $t.Child.Text = $text; $t.BorderBrush = Get-Brush $(if ($bad) { 'Bad' } else { 'Edge' }); $t.Tag = (Get-Date).AddSeconds($(if ($bad) { 10 } else { 4 }))
    [void]$ui.Toasts.Children.Add($t)
}
function Add-Job($job) { if ($Sync.Job) { Show-Toast "$($Sync.Job)，请等它完成" $true; return }; $ui.StepsCard.Tag = 'open'; $Sync.Jobs.Enqueue($job) }

# ---------- 页面切换 ----------
$Pages = [ordered]@{ NavHome = 'PageHome'; NavNew = 'PageNew'; NavLog = 'PageLog'; NavMemory = 'PageMemory'; NavTime = 'PageTime'; NavDb = 'PageDb'; NavHistory = 'PageHistory' }
foreach ($n in $Pages.Keys) { $ui[$n].Add_Checked({ foreach ($k in $Pages.Keys) { Set-Show $ui[$Pages[$k]] $ui[$k].IsChecked }; Update-Window }) }

# ---------- 总览 ----------
$CubeXaml = '<StackPanel Width="104"><Viewbox Width="62" Height="66"><Canvas Width="84" Height="88"><Path x:Name="T" Data="M42,4 L76.6,24 L42,44 L7.4,24 Z"/><Path x:Name="L" Data="M7.4,24 L42,44 V84 L7.4,64 Z"/><Path x:Name="R" Data="M76.600,24 L42,44 V84 L76.600,64 Z"/><Path x:Name="E" Data="M7.4,24 L42,44 L76.600,24 M42,44 V84" StrokeThickness="1.4"/></Canvas></Viewbox><TextBlock x:Name="N" HorizontalAlignment="Center" FontWeight="SemiBold" Margin="0,10,0,0" TextTrimming="CharacterEllipsis"/><TextBlock x:Name="D" HorizontalAlignment="Center" FontSize="12.5" Foreground="#AAA598" Margin="0,2,0,0"/></StackPanel>'
# 顶面、左面、右面、棱线
$CubeColors = @{ db = '#9CC4FF', '#4B80DC', '#294B92', '#E2EDFF'; up = '#FFE27A', '#D8A92A', '#9A7114', '#FFF3BF'; people = '#F5F2EA', '#B9B4A7', '#7F7A6D', '#FFFFFF'; starting = '#FFC08E', '#D9793A', '#8F4A1E', '#FFE3CC'; down = '#262522', '#1C1B19', '#151413', '#403E39' }
function New-Cube([string]$name) {
    $c = New-Part $CubeXaml; $c.FindName('N').Text = $name; $c
}
function Set-Cube($c, [string]$state, [string]$detail) {
    $c.FindName('D').Text = $detail
    if ($c.Tag -eq $state) { return }
    $c.Tag = $state; $colors = $CubeColors[$state]
    foreach ($i in 0..2) { $c.FindName(('T', 'L', 'R')[$i]).Fill = $colors[$i] }
    $c.FindName('E').Stroke = $colors[3]
}
function New-Wire { New-Part '<Line X1="0" X2="26" Y1="0" Y2="0" StrokeThickness="2" StrokeDashArray="2 2" VerticalAlignment="Top" Margin="-13,33,-13,0"/>' }

$RowXaml = '<Border BorderBrush="#2B2A27" Padding="0,12"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="1.5*" MinWidth="168"/><ColumnDefinition Width="0.8*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
<StackPanel Orientation="Horizontal"><Ellipse x:Name="Dot" Width="9" Height="9" VerticalAlignment="Center" Margin="0,0,13,0"/><StackPanel><TextBlock x:Name="Name" FontWeight="SemiBold"/><TextBlock x:Name="State" FontSize="12.5" TextWrapping="Wrap" MaxWidth="260"/></StackPanel></StackPanel>
<StackPanel Grid.Column="1" VerticalAlignment="Center"><TextBlock x:Name="Players"/><TextBlock x:Name="PlayersNote" FontSize="12.5" Foreground="#AAA598"/></StackPanel>
<StackPanel Grid.Column="2" VerticalAlignment="Center"><TextBlock x:Name="Memory"/><TextBlock x:Name="Cpu" FontSize="12.5" Foreground="#AAA598"/></StackPanel>
<StackPanel Grid.Column="3" VerticalAlignment="Center"><TextBlock x:Name="Uptime"/><TextBlock x:Name="Since" FontSize="12.5" Foreground="#AAA598"/><Border x:Name="Wait" Background="#FFA05C" CornerRadius="6" Padding="7,1" HorizontalAlignment="Left" Visibility="Collapsed"><TextBlock x:Name="WaitText" FontSize="12" FontWeight="SemiBold" Foreground="#241102"/></Border></StackPanel>
<StackPanel Grid.Column="4" MinWidth="168" FlowDirection="LeftToRight" VerticalAlignment="Center"><StackPanel Orientation="Horizontal" HorizontalAlignment="Right"><Button x:Name="Log" Style="{DynamicResource Small}" Content="日志"/><Button x:Name="Start" Style="{DynamicResource Small}" Content="启动"/><Button x:Name="Restart" Style="{DynamicResource Small}" Content="重启"/><Button x:Name="Stop" Style="{DynamicResource SmallDanger}" Content="关闭"/></StackPanel></StackPanel></Grid></Border>'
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
    $ui.Services.Children.Clear(); $ui.Chain.Children.Clear(); $Rows.Clear(); $Cubes.Clear(); $Wires.Clear()
    $first = $true
    foreach ($s in $list) {
        $r = New-Part $RowXaml; $r.FindName('Name').Text = $s.Name
        if (-not $first) { $r.BorderThickness = '0,1,0,0' }; $first = $false
        foreach ($b in 'Log', 'Start', 'Restart', 'Stop') { $r.FindName($b).Tag = $s.Id }
        $r.FindName('Log').Add_Click({ Select-Log $this.Tag; $ui.NavLog.IsChecked = $true })
        $r.FindName('Start').Add_Click({ Add-Job @{ Kind = 'start'; Id = $this.Tag } })
        $r.FindName('Restart').Add_Click({ Confirm-Stop $this.Tag 'restart' })
        $r.FindName('Stop').Add_Click({ Confirm-Stop $this.Tag 'stop' })
        if ($s.Kind -eq 'console') { Set-Show $r.FindName('Log') $false }
        $Rows[$s.Id] = $r; [void]$ui.Services.Children.Add($r)
    }
    # 链路：玩家 → 代理 → 子服 → 数据库。子服多于两个时合成一个方块
    $backends = @($list | Where-Object Kind -eq 'backend')
    $nodes = New-Object Collections.ArrayList
    [void]$nodes.Add(@('people', '玩家')); if ($list | Where-Object Kind -eq 'proxy') { [void]$nodes.Add(@('proxy', '代理')) }
    if ($backends.Count -le $(if ($Sync.Snapshot.Db.Used) { 2 } else { 3 })) { foreach ($b in $backends) { [void]$nodes.Add(@($b.Id, $b.Name)) } } else { [void]$nodes.Add(@('backends', "$($backends.Count) 个子服")) }
    if ($Sync.Snapshot.Db.Used) { [void]$nodes.Add(@('db', '数据库')) }
    foreach ($n in $nodes) {
        if ($ui.Chain.Children.Count) { $w = New-Wire; $Wires[$n[0]] = $w; [void]$ui.Chain.Children.Add($w) }
        $Cubes[$n[0]] = New-Cube $n[1]; [void]$ui.Chain.Children.Add($Cubes[$n[0]])
    }
    # 日志页和内存页也按服务生成
    $ui.LogTargets.Children.Clear(); $ui.MemoryRows.Children.Clear(); $MemoryRows.Clear(); $first = $true
    Initialize-Times $list
    foreach ($s in $list | Where-Object Kind -ne 'console') {
        $t = New-Part '<RadioButton GroupName="log" Style="{DynamicResource Seg}"/>'; $t.Content = $s.Name; $t.Tag = $s.Id
        $t.Add_Checked({ Open-Log $this.Tag }); [void]$ui.LogTargets.Children.Add($t)
        $m = New-Part $MemoryXaml; $m.FindName('Name').Text = $s.Name; $m.FindName('Save').Tag = $s.Id; $m.FindName('Restart').Tag = $s.Id; $m.FindName('Value').Tag = '16'; $m.FindName('Auto').Tag = $s.Id
        $m.FindName('Auto').Add_Click({ Switch-Auto $this.Tag }); $m.FindName('Elastic').Tag = $s.Id; $m.FindName('Elastic').Add_Click({ Switch-Elastic $this.Tag }); Set-Show $m.FindName('Elastic') ($s.Kind -eq 'backend')
        if (-not $first) { $m.BorderThickness = '0,1,0,0' }; $first = $false
        $m.FindName('Save').Add_Click({ Save-Memory $this.Tag }); $m.FindName('Restart').Add_Click({ Confirm-Stop $this.Tag 'restart' })
        $MemoryRows[$s.Id] = $m; [void]$ui.MemoryRows.Children.Add($m)
    }
}
$MemoryXaml = '<Border BorderBrush="#2B2A27" Padding="0,14"><DockPanel><StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="Elastic" Style="{DynamicResource Small}" Height="38"/><Button x:Name="Auto" Style="{DynamicResource Small}" Height="38"/><TextBox x:Name="Value" Style="{DynamicResource Input}" Width="86" Margin="12,0,0,0"/><TextBlock x:Name="Unit" Text="GB" Foreground="#AAA598" VerticalAlignment="Center" Margin="9,0,8,0"/><Button x:Name="Save" Style="{DynamicResource Small}" Height="38" Content="保存"/><Button x:Name="Restart" Style="{DynamicResource Small}" Height="38" Content="现在重启"/></StackPanel>
<StackPanel VerticalAlignment="Center"><StackPanel Orientation="Horizontal"><TextBlock x:Name="Name" FontWeight="SemiBold"/><Border x:Name="Tag" CornerRadius="6" Padding="7,1" Margin="10,0,0,0"><TextBlock x:Name="TagText" FontSize="12"/></Border></StackPanel><TextBlock x:Name="Now" FontSize="13" Foreground="#AAA598" Margin="0,3,0,0" TextWrapping="Wrap"/><TextBlock x:Name="Load" FontSize="13" Foreground="#AAA598" Margin="0,2,0,0" TextWrapping="Wrap"/></StackPanel></DockPanel></Border>'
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
$TimeXaml = '<Border BorderBrush="#2B2A27" Padding="0,16"><DockPanel><StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center"><Button x:Name="More" Style="{DynamicResource Small}" Height="38" Content="延长 30 分钟"/><Button x:Name="Save" Style="{DynamicResource Small}" Height="38" Content="保存"/></StackPanel>
<StackPanel><StackPanel Orientation="Horizontal"><CheckBox x:Name="On" Style="{DynamicResource Check}" Margin="0,0,2,0" VerticalAlignment="Center"/><TextBlock x:Name="Name" FontWeight="SemiBold" VerticalAlignment="Center"/><TextBlock x:Name="Now" FontSize="13" Foreground="#AAA598" VerticalAlignment="Center" Margin="14,0,0,0"/></StackPanel>
<StackPanel x:Name="From" Orientation="Horizontal" Margin="0,12,0,0"/><StackPanel Orientation="Horizontal" Margin="0,8,0,0"><StackPanel x:Name="To" Orientation="Horizontal"/><TextBlock x:Name="Next" Foreground="#AAA598" FontSize="13" VerticalAlignment="Center" Margin="12,0,0,0"/></StackPanel></StackPanel></DockPanel></Border>'
$TimeRows = @{}; $TimeSeen = @{}
# 一行“X 年 X 月 X 日 X 点 X 分”的输入框
function Add-TimeBoxes($panel, [string]$title) {
    $l = New-Part '<TextBlock Width="42" Foreground="#AAA598" VerticalAlignment="Center"/>'; $l.Text = $title; [void]$panel.Children.Add($l)
    foreach ($u in '年', '月', '日', '点', '分') {
        $b = New-Part '<TextBox Style="{DynamicResource Input}" MaxLength="2" Width="52"/>'; if ($u -eq '年') { $b.MaxLength = 4; $b.Width = 72 }
        $b.Add_GotKeyboardFocus({ $this.SelectAll() }); [void]$panel.Children.Add($b)
        $l = New-Part '<TextBlock Foreground="#AAA598" VerticalAlignment="Center" Margin="7,0,10,0"/>'; $l.Text = $u; [void]$panel.Children.Add($l)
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
    if (-not $game) { $t = New-Part '<TextBlock Foreground="#AAA598" Margin="0,12" TextWrapping="Wrap"/>'; $t.Text = '除了大厅还没有别的子服。'; [void]$ui.TimeRows.Children.Add($t) }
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
function Update-Times($snap) {
    foreach ($id in @($TimeRows.Keys)) {
        $s = Get-Svc $id; $r = $TimeRows[$id]; $p = $s.Plan; $now = Get-Beijing
        # 已保存的设置变了（保存、延长），输入框跟着变
        if ($p -and $TimeSeen[$id] -ne "$($p.On)|$($p.From)|$($p.To)") { Set-TimeRow $id $p }
        $v = Get-TimeInput $id
        $r.FindName('Now').Text = if (-not $p.On) { "没有定时，$(if ($s.State -eq 'up') { '一直开着' } else { '没有运行' })" } elseif ($p.Until) { "$(if ($s.State -eq 'down') { '在开放时间里，但没有运行' } else { '开放中' })，$(Format-When $p.Until $now) 关服" } else { "$(if ($s.State -eq 'up') { '手动开着，' })$(if ($p.Next) { "$(Format-When $p.Next $now) 开放" } else { '开放时间已结束' })" }
        $r.FindName('Next').Text = if (-not $v.From -or -not $v.To) { '日期或时间不对' } elseif ((Read-Time $v.To) -le (Read-Time $v.From)) { '结束要晚于开始' } else { '北京时间' }
        # 和已保存的不一样时，保存按钮变成金色
        $changed = "$($v.On)|$($v.From)|$($v.To)" -ne $TimeSeen[$id]
        $b = $r.FindName('Save'); $b.IsEnabled = $changed; $b.Foreground = Get-Brush $(if ($changed) { 'Gold' } else { 'Faint' })
        Set-Show $r.FindName('More') ([bool]$p.Until)
    }
}
function Save-Memory([string]$id) {
    $v = 0.0; $t = $MemoryRows[$id].FindName('Value').Text.Trim()
    $total = $Sync.Snapshot.Host.MemTotal / 1GB
    if (-not [double]::TryParse($t, [ref]$v) -or $v -lt 0.5 -or $v -gt $total -or ($v * 1024) -ne [Math]::Floor($v * 1024)) { Show-Toast ('内存要填 0.5 到 {0:0} 之间的数字' -f [Math]::Floor($total)) $true; return }
    $Sync.Commands.Enqueue(@{ Kind = 'memory'; Id = $id; Value = $v })
}

$CpuHistory = New-Object Collections.Generic.List[double]; $MemHistory = New-Object Collections.Generic.List[double]
function Update-Plot($canvas, $values) {
    $w = $canvas.ActualWidth; $h = $canvas.ActualHeight; $canvas.Children.Clear()
    if ($w -le 0 -or $values.Count -lt 2) { return }
    $line = New-Object Windows.Shapes.Polyline; $area = New-Object Windows.Shapes.Polygon
    # 数据少的时候先画一分钟，再慢慢拉长到五分钟
    $span = [Math]::Max(30, $values.Count)
    for ($i = 0; $i -lt $values.Count; $i++) { $p = New-Object Windows.Point (($w * ($span - $values.Count + $i) / ($span - 1)), (2 + ($h - 4) * (1 - $values[$i]))); $line.Points.Add($p); $area.Points.Add($p) }
    $area.Points.Add((New-Object Windows.Point $w, $h)); $area.Points.Add((New-Object Windows.Point $line.Points[0].X, $h))
    $line.Stroke = Get-Brush 'Gold'; $line.StrokeThickness = 2; $line.StrokeLineJoin = 'Round'; $area.Fill = '#26FFDA4D'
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
    $ui.NewServer.IsEnabled = -not $busy; $ui.NewServer.Style = Get-Brush $(if ($empty) { 'Main' } else { 'Btn' })
    $ui.StartAll.Style = Get-Brush $(if ($snap.Fresh) { 'Btn' } else { 'Main' })
    # 新项目部署前，方块、子服和地址都还没有意义，只留说明和按钮
    $raw = $first -and ($empty -or [bool]$snap.Fresh); Set-Show $ui.Chain (-not $raw); Set-Show $ui.AddressCard (-not $raw)
    $ui.StopAll.IsEnabled = -not $busy; Set-Show $ui.StopAll ([bool]($game | Where-Object State -eq 'up'))
    $ui.StopExport.IsEnabled = -not $busy; Set-Show $ui.StopExport $snap.Db.Used
    Set-Show $ui.OpenPanel ([bool]($list | Where-Object { $_.Kind -eq 'console' -and $_.State -eq 'up' }))
    $ui.LiveText.Text = if ($Sync.MonitorError) { "读取状态出错：$($Sync.MonitorError)" } else { "$title    $players 人在线" }
    $ui.LiveDot.Fill = Get-Brush $(if ($Sync.MonitorError) { 'Bad' } elseif ($busy -or $starting) { 'Wait' } elseif ($down -or $shut) { 'Bad' } else { 'Good' })
    $ui.Clock.Text = '更新于 {0:HH:mm:ss}' -f $snap.Time

    # 方块
    $proxy = $list | Where-Object Kind -eq 'proxy'
    Set-Cube $Cubes.people $(if ($players) { 'people' } else { 'down' }) "$players 人在线"
    if ($proxy) { Set-Cube $Cubes.proxy $proxy.State ":$($proxy.Port)" }
    foreach ($b in $list | Where-Object Kind -eq 'backend') { if ($Cubes[$b.Id]) { Set-Cube $Cubes[$b.Id] $b.State ":$($b.Port)" } }
    if ($Cubes.backends) { $bs = @($list | Where-Object Kind -eq 'backend'); $n = @($bs | Where-Object State -eq 'up').Count; Set-Cube $Cubes.backends $(if ($n -eq $bs.Count) { 'up' } elseif ($n) { 'starting' } else { 'down' }) "$n 个在运行" }
    if ($Cubes.db) { Set-Cube $Cubes.db $(if ($snap.Db.Up) { 'db' } else { 'down' }) ":$($snap.Db.Port)" }
    foreach ($k in $Wires.Keys) { $Wires[$k].Stroke = if ($Cubes[$k].Tag -in 'up', 'db') { '#C89A1C' } else { '#403E39' } }

    foreach ($s in $list) {
        $r = $Rows[$s.Id]; $on = $s.State -eq 'up'; Set-Show $r (-not ($raw -and $s.Kind -eq 'backend')); if ($raw) { $r.BorderThickness = '0' }
        $r.FindName('Dot').Fill = Get-Brush $(switch ($s.State) { 'up' { 'Good' } 'starting' { 'Wait' } default { 'Bad' } })
        $r.FindName('State').Text = $(switch ($s.State) { 'up' { '运行中' } 'starting' { '正在启动' } default { '没有运行' } }) + "，端口 $($s.Port)"
        if ($s.Plan.On) { $r.FindName('State').Text += if ($s.Plan.Until) { "，$(Format-When $s.Plan.Until (Get-Beijing)) 关服" } elseif ($s.Plan.Next) { "，$(Format-When $s.Plan.Next (Get-Beijing)) 开放" } else { '，开放时间已结束' } }
        if ($s.Plan.Rest -and -not $on -and $s.State -ne 'starting') { $r.FindName('Dot').Fill = Get-Brush 'Faint' }
        if ($s.Problem) { $r.FindName('State').Text = $s.Problem; if (-not $on) { $r.FindName('Dot').Fill = Get-Brush 'Wait' } }
        $r.FindName('State').Foreground = Get-Brush $(if ($s.Problem) { 'Wait' } else { 'Soft' })
        $r.FindName('Players').Text = if ($on -and $s.Kind -ne 'console') { "$($s.Online) / $($s.Max)" } else { '' }
        $r.FindName('PlayersNote').Text = if ($on -and $s.Kind -ne 'console') { '在线' } else { '' }
        $r.FindName('Memory').Text = if ($on) { Format-Gb $s.Memory } else { '' }
        $r.FindName('Cpu').Text = if ($on -and $null -ne $s.Cpu) { 'CPU {0:0}%' -f ($s.Cpu * 100) } else { '' }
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
    $ui.DiskBar.Foreground = Get-Brush $(if ($d -gt 0.9) { 'Bad' } else { 'Gold' })
    if ($script:LastTime -ne $snap.Time) {
        $script:LastTime = $snap.Time
        foreach ($p in @($CpuHistory, $h.Cpu), @($MemHistory, $m)) { $p[0].Add($p[1]); if ($p[0].Count -gt 150) { $p[0].RemoveAt(0) } }
    }
    Update-Plot $ui.CpuPlot $CpuHistory; Update-Plot $ui.MemPlot $MemHistory
    Update-Addresses $list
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
        $r = New-Part '<DockPanel Margin="0,5"><TextBlock Width="110" Foreground="#AAA598" VerticalAlignment="Center"/><Button DockPanel.Dock="Right" Style="{DynamicResource Small}" Content="复制"/><StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="12,0,16,0"><Ellipse Width="8" Height="8" Margin="0,1,8,0"/><TextBlock/></StackPanel><TextBlock FontFamily="Cascadia Mono, Consolas" VerticalAlignment="Center"/></DockPanel>'
        $r.Children[0].Text = $i[0]; $r.Children[1].Tag = $i[1]; $r.Children[3].Text = $i[1]
        if ($i[2]) { $DoorText[$i[2]] = $r.Children[2] } else { Set-Show $r.Children[2] $false }
        $r.Children[1].Add_Click({ try { [Windows.Clipboard]::SetText($this.Tag); Show-Toast "已复制 $($this.Tag)" $false } catch { Show-Toast '剪贴板正被别的程序占用，请再点一次' $true } })
        [void]$ui.Addresses.Children.Add($r)
    }
    Update-Doors
}
# 地址旁边写玩家从外网能不能连上
function Update-Doors {
    foreach ($k in $DoorText.Keys) {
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
        $ui["NewDot$i"].Background = if ($now) { Get-Brush 'Gold' } else { 'Transparent' }; $ui["NewDot$i"].BorderBrush = Get-Brush $(if ($now -or $done) { 'Gold' } else { 'Edge' })
        $ui["NewNum$i"].Foreground = Get-Brush $(if ($now) { 'OnGold' } elseif ($done) { 'Gold' } else { 'Faint' }); $ui["NewTab$i"].Foreground = Get-Brush $(if ($now) { 'Ink' } else { 'Faint' })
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
    foreach ($r in $rows) { $p = New-Part '<DockPanel Margin="0,8"><TextBlock Width="112" Foreground="#AAA598"/><TextBlock TextWrapping="Wrap"/></DockPanel>'; $p.Children[0].Text = $r[0]; $p.Children[1].Text = $r[1]; [void]$ui.NewSummary.Children.Add($p) }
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
$ui.NewBack.Add_Click({ $New.Page--; Show-New })
$ui.NewNext.Add_Click({
    if ($New.Page -eq 3) { Start-New $true; return }
    $ui.NewError.Text = "$(Test-NewPage)"; if ($ui.NewError.Text) { return }
    $New.Page++; Show-New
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
    $ui.StepsBar.Value = $done / $steps.Count; $ui.StepsBar.Foreground = Get-Brush $(if ($Sync.JobFailed -and -not $busy) { 'Bad' } else { 'Gold' })
    while ($ui.StepsList.Children.Count -gt $steps.Count) { $ui.StepsList.Children.RemoveAt($steps.Count) }
    while ($ui.StepsList.Children.Count -lt $steps.Count) { [void]$ui.StepsList.Children.Add((New-Part '<DockPanel Margin="0,4"><Grid Width="26"><Path x:Name="I" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" HorizontalAlignment="Left" VerticalAlignment="Center"/></Grid><TextBlock x:Name="N" Width="150" TextTrimming="CharacterEllipsis"/><TextBlock x:Name="T" DockPanel.Dock="Right" Foreground="#8B867A" FontSize="12.5" VerticalAlignment="Center"/><TextBlock x:Name="D" Foreground="#AAA598" FontSize="13" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,16,0"/></DockPanel>')) }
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
    foreach ($q in $(if ($Quick[$id]) { $Quick[$id] } else { $Quick.other })) { $b = New-Part '<Button Style="{DynamicResource Small}"/>'; $b.Content = $q[0]; $b.Tag = $q[1]; $b.ToolTip = $q[1]; $b.Add_Click({ Send-Line $this.Tag }); [void]$ui.Quick.Children.Add($b) }
    Update-Log
}
function Add-Line([string]$text, [string]$level) { $LogItems.Add([pscustomobject]@{ Text = $text; Level = $level; Color = Get-Brush $(switch ($level) { 'error' { 'Bad' } 'warn' { 'Wait' } 'sent' { 'Gold' } default { 'Ink' } }) }) }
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

# ---------- 内存、数据库、运行记录 ----------
function Update-Memory($snap) {
    $sum = 0
    foreach ($s in $snap.Services | Where-Object Kind -ne 'console') {
        $m = $MemoryRows[$s.Id]; $wait = $null -ne $s.LimitWait; $goal = if ($wait) { $s.LimitWait } else { $s.Limit }; $live = $s.ElasticNow -and $s.State -ne 'down'; $sum += if ($live -and $s.Goal) { $s.Goal } elseif (($s.Elastic -or $s.Plan.Rest) -and $s.State -eq 'down') { 0 } else { $goal }; $on = $s.State -ne 'down'
        $m.FindName('Now').Text = $(if ($s.Limit) { "现在 $($s.Limit) GB" } else { '启动脚本里没有认出内存设置' }) + $(if ($wait) { "，重启后改为 $($s.LimitWait) GB" })
        if ($s.ElasticNow) { $m.FindName('Now').Text = $(if ($live -and $s.Goal) { "现在分到 $($s.Goal) GB，" }) + "上限 $($s.Limit) GB" + $(if ($wait) { "，重启后改为 $($s.LimitWait) GB" }) }
        $box = $m.FindName('Value'); if ($m.Tag -ne "$goal") { $m.Tag = "$goal"; $box.Text = "$goal" }
        $m.FindName('TagText').Text = if ($wait) { '等待重启' } elseif ($on) { "需重启$($s.Name)" } else { '下次启动生效' }
        $m.FindName('Tag').Background = if ($wait) { Get-Brush 'Wait' } elseif ($on) { Get-Brush 'WaitBg' } else { Get-Brush 'Hover' }
        $m.FindName('TagText').Foreground = if ($wait) { '#241102' } elseif ($on) { Get-Brush 'Wait' } else { Get-Brush 'Soft' }
        Set-Show $m.FindName('Tag') ($wait -or ($s.Elastic -ne $s.ElasticNow -and $on) -or (-not $s.Auto -and -not $s.Elastic))
        foreach ($n in 'Value', 'Unit', 'Save') { Set-Show $m.FindName($n) ($s.Elastic -or -not $s.Auto) }
        $m.FindName('Auto').Content = if ($s.Auto) { '改为手动' } else { '改为自动' }
        $m.FindName('Now').Text += if ($s.Elastic -and $s.ElasticNow) { '，动态内存' } elseif ($s.Elastic) { '，启动后改用动态内存' } elseif ($s.ElasticNow) { '，启动后改回固定内存' } elseif ($s.Auto) { '，自动分配' } else { '，手动设置' }
        $m.FindName('Elastic').Content = if ($s.Elastic) { '关闭动态内存' } else { '动态内存' }; $turn = $s.Elastic -ne $s.ElasticNow; if ($turn -and $on) { $m.FindName('TagText').Text = '等待重启'; $m.FindName('Tag').Background = Get-Brush 'Wait'; $m.FindName('TagText').Foreground = '#241102' }
        $level = switch ($s.Priority) { 'AboveNormal' { '优先级高' } 'BelowNormal' { '优先级低，给忙的子服让路' } 'Normal' { '优先级正常' } default { '' } }
        $t = $s.Tune; $m.FindName('Load').Text = (@(if ($s.State -eq 'up' -and $t) { "TPS $($t.tps)，每刻 $($t.mspt) 毫秒，视距 $($t.view)，模拟距离 $($t.simulation)$(if ($t.view -lt $t.fullView -or $t.simulation -lt $t.fullSimulation) { '（正在降低以缓解卡顿）' })" }) + @($level | Where-Object { $_ })) -join '，'
        $m.FindName('Load').Foreground = Get-Brush $(if ($t -and $t.mspt -ge 45) { 'Wait' } else { 'Soft' }); Set-Show $m.FindName('Load') ([bool]$m.FindName('Load').Text)
        $m.FindName('Save').IsEnabled = [bool]$s.Limit; $box.IsEnabled = [bool]$s.Limit
        Set-Show $m.FindName('Restart') (($wait -or $turn) -and $s.State -eq 'up'); $m.FindName('Restart').IsEnabled = -not $Sync.Job
    }
    $total = $snap.Host.MemTotal / 1GB; $tight = $sum -gt $total - 4
    $ui.PlanText.Text = '{0:0.#} / {1:0} GB' -f $sum, $total; $ui.PlanBar.Value = [Math]::Min(1.0, $sum / $total); $ui.PlanBar.Foreground = Get-Brush $(if ($tight) { 'Bad' } else { 'Gold' })
    $c = $snap.Machine; $ui.CpuNote.Text = "$($c.Name)，$($c.Cores) 线程，单核速度$(@('', '偏慢', '中等', '较快')[$c.Grade])。Minecraft 主要吃单核。"
    $ui.PlanNote.Text = if ($tight) { '占用太多了。至少给系统和数据库留 4 GB，不然整机会变卡。' } else { '给系统和数据库留 {0:0.#} GB，够用。' -f ($total - $sum) }
}
function Update-Db($snap) {
    $ui.DbDot.Fill = Get-Brush $(if ($snap.Db.Up) { 'Good' } else { 'Bad' }); $ui.DbState.Text = if ($snap.Db.Up) { '数据库运行中' } else { '数据库没有运行' }; $ui.DbName.Text = if ($snap.Db.Name) { "$($snap.Db.Name)，端口 $($snap.Db.Port)" } else { '没找到 PostgreSQL 服务' }
    Set-Show $ui.DbStart (-not $snap.Db.Up); Set-Show $ui.DbStop $snap.Db.Up; foreach ($b in 'DbStart', 'DbStop', 'Export') { $ui[$b].IsEnabled = -not $Sync.Job }
    $key = "n$($snap.Backups.Name -join '|')"
    if ($ui.BackupRows.Tag -eq $key) { return }
    $ui.BackupRows.Tag = $key; $ui.BackupRows.Children.Clear()
    if (-not $snap.Backups.Count) { $t = New-Part '<TextBlock Foreground="#AAA598" Margin="0,10"/>'; $t.Text = '还没有备份。活动前建议导出一份。'; [void]$ui.BackupRows.Children.Add($t) }
    foreach ($b in $snap.Backups) { $r = New-Part '<DockPanel Margin="0,7"><TextBlock DockPanel.Dock="Right" Foreground="#AAA598"/><TextBlock Width="170"/><TextBlock Foreground="#AAA598" FontFamily="Cascadia Mono, Consolas" FontSize="13"/></DockPanel>'; $r.Children[0].Text = '{0:0.0} MB' -f ($b.Size / 1MB); $r.Children[1].Text = '{0:M月d日 HH:mm:ss}' -f $b.Time; $r.Children[2].Text = $b.Name; [void]$ui.BackupRows.Children.Add($r) }
}
$ui.DbStart.Add_Click({ Add-Job @{ Kind = 'db-start' } })
$ui.DbStop.Add_Click({ Show-Dialog '停止数据库' '登录、权限组都要用数据库。停止后新玩家进不来，权限也会失效。只在搬家或关机前停止。' '停止' { Add-Job @{ Kind = 'db-stop' } } })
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
    if (-not $all.Count) { $t = New-Part '<TextBlock Foreground="#AAA598" Margin="0,12"/>'; $t.Text = '还没有做过操作。'; [void]$ui.HistoryRows.Children.Add($t) }
    foreach ($l in $all | Select-Object -Last 200 | Sort-Object Time -Descending) { $r = New-Part '<DockPanel Margin="0,7"><TextBlock Width="92" Foreground="#AAA598"/><TextBlock TextWrapping="Wrap"/></DockPanel>'; $r.Children[0].Text = '{0:HH:mm:ss}' -f $l.Time; $r.Children[1].Text = $l.Text; if ($l.Level -eq 'error') { $r.Children[1].Foreground = Get-Brush 'Bad' }; [void]$ui.HistoryRows.Children.Add($r) }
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
    $say = if ($Sync.CheckNow -and $u.State -ne 'loading') { '正在检查' } elseif ($u.State -eq 'loading') { "正在下载 $($u.Version)" } else { '检查更新' }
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
function Update-Window {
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
    Update-Taskbar $snap
    if ($ui.NavHome.IsChecked) { Update-Home $snap; Update-Steps }
    else { $ui.LiveText.Text = if ($Sync.Job) { $Sync.Job } else { "$(Get-PlayerCount) 人在线" }; $ui.Clock.Text = '更新于 {0:HH:mm:ss}' -f $snap.Time }
    if ($ui.NavNew.IsChecked) { Update-New }
    if ($ui.NavLog.IsChecked) { Update-Log }
    if ($ui.NavMemory.IsChecked) { Update-Memory $snap }
    if ($ui.NavTime.IsChecked) { Update-Times $snap }
    if ($ui.NavDb.IsChecked) { Update-Db $snap }
    if ($ui.NavHistory.IsChecked) { Update-History }
    # 打开就自动启动还没运行的服务。新项目要先由用户点“一键部署”
    if (-not $script:Started) { $script:Started = $true; if ($Updated) { Show-Toast "已更新到 $Version" $false } elseif (-not $Demo -and -not $Test -and ($snap.Services | Where-Object Kind -eq 'backend') -and (-not $snap.Fresh -or ($snap.Services | Where-Object Kind -eq 'proxy'))) { $Sync.Jobs.Enqueue(@{ Kind = 'start-all' }) } }
}
$Timer = New-Object Windows.Threading.DispatcherTimer; $Timer.Interval = [TimeSpan]::FromMilliseconds(500); $Timer.Add_Tick({ Update-Window })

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
    [Windows.Shell.WindowChrome]::GetWindowChrome($Window).CaptionHeight = 56 * $s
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
