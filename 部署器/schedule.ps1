# 定时开放：每个子服设一段开放时间（北京时间，到分钟），自动启动、提醒、关闭。由 core.ps1 加载，在状态线程里每两秒看一次。
# 设置记在 deploy\schedule.json。只在“到点”那一刻动作一次：中途手动关掉不会又被打开，时间外手动开着也不会被关。
# 部署器没开着时不会动作；重新打开后，如果错过了关服时间，会补上。大厅的 NPC 显示也读这个文件（deploy\open-expansion）。

function Edit-Schedule([scriptblock]$change) {
    $f = Join-Path $Here 'schedule.json'; [Threading.Monitor]::Enter($Sync.SyncRoot)
    try {
        $h = @{}
        if (Test-Path -LiteralPath $f) { try { foreach ($p in ([IO.File]::ReadAllText($f) | ConvertFrom-Json).PSObject.Properties) { $v = $p.Value; if ($v.From) { $h[$p.Name] = @{ On = [bool]$v.On; From = [string]$v.From; To = [string]$v.To; Last = [string]$v.Last } } } } catch {} }
        if ($change) { & $change $h; [IO.File]::WriteAllText($f, ($h | ConvertTo-Json -Depth 4), $NoBom) }
        $h
    } finally { [Threading.Monitor]::Exit($Sync.SyncRoot) }
}
function Get-Beijing { [DateTime]::SpecifyKind([DateTime]::UtcNow.AddHours(8), 'Unspecified') }
function Read-Time([string]$t) { [DateTime]::ParseExact($t, 'yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
# 现在开放的话返回几点关，否则返回空
function Get-CloseTime($e, [DateTime]$now) { $b = Read-Time $e.To; if ((Read-Time $e.From) -le $now -and $b -gt $now) { $b } }
# 还没到开放时间的话返回几点开，否则返回空
function Get-OpenTime($e, [DateTime]$now) { $a = Read-Time $e.From; if ($a -gt $now) { $a } }
function Format-When([DateTime]$t, [DateTime]$now) {
    $n = ($t.Date - $now.Date).Days; $d = if ($n -eq 0) { '今天' } elseif ($n -eq 1) { '明天' } elseif ($t.Year -eq $now.Year) { "$($t.Month)月$($t.Day)日" } else { "$($t.Year)年$($t.Month)月$($t.Day)日" }
    "$d $($t.ToString('HH:mm'))"
}

function Set-Schedule([string]$id, $v) {
    $svc = Get-One $id; $now = Get-Beijing
    if ($id -eq @(Get-Backends)[0].Id) { throw '大厅不能定时关，玩家要先进大厅' }
    if (-not $v.From -or -not $v.To) { throw '日期或时间不对，请检查年月日和时分' }
    if ((Read-Time $v.To) -le (Read-Time $v.From)) { throw '结束时间要晚于开始时间' }
    if ($v.On -and (Read-Time $v.To) -le $now) { throw '结束时间已经过了' }
    $e = @{ On = [bool]$v.On; From = $v.From; To = $v.To; Last = '' }
    # 保存时还没到时间的，不去关正开着的子服，下一次到点再管
    $end = if ($e.On) { Get-CloseTime $e $now }; if (-not $end) { $e.Last = 'closed' }
    [void](Edit-Schedule { param($h) $h[$id] = $e })
    Write-Log "$($svc.Name)定时开放$(if ($e.On) { "：$($e.From) 到 $($e.To)（北京时间）" } else { '已关闭' })"
    if (-not $e.On) { "$($svc.Name)不再定时" } elseif ($end) { "$($svc.Name)现在就在开放时间里，$(Format-When $end $now) 关服" } else { "$($svc.Name)将在$(Format-When (Get-OpenTime $e $now) $now) 开放" }
}
function Add-OpenTime([string]$id, [int]$minutes) {
    $svc = Get-One $id; $now = Get-Beijing; $e = (Edit-Schedule)[$id]; $end = if ($e -and $e.On) { Get-CloseTime $e $now }
    if (-not $end) { throw "$($svc.Name)现在不在开放时间里" }
    $to = $end.AddMinutes($minutes); [void](Edit-Schedule { param($h) $h[$id].To = $to.ToString('yyyy-MM-dd HH:mm') })
    try { [void](Invoke-Rcon $svc.Dir "say §e[公告] §f开放时间延长到 §a$(Format-When $to $now)") } catch {}
    Write-Log "$($svc.Name)延长到 $(Format-When $to $now)"; "$($svc.Name)延长到 $(Format-When $to $now)"
}

# 界面和 start-all 用的概况。Rest：定了时，但现在不该开（没到或已结束）
function Get-TimePlan([string]$id, $all, [DateTime]$now) {
    $e = $all[$id]; if (-not $e) { return }
    $end = if ($e.On) { Get-CloseTime $e $now }
    [pscustomobject]@{ On = $e.On; From = $e.From; To = $e.To; Until = $end; Next = $(if ($e.On) { Get-OpenTime $e $now }); Rest = [bool]($e.On -and -not $end) }
}

$script:Warned = @{}
function Update-Schedule($snap) {
    $now = Get-Beijing; $all = Edit-Schedule; $main = $snap.Services | Where-Object Kind -eq 'backend' | Select-Object -First 1
    foreach ($id in @($all.Keys)) {
        $e = $all[$id]; $s = $snap.Services | Where-Object { $_.Id -eq $id -and $_.Kind -eq 'backend' }
        if (-not $e.On -or -not $s -or $s.Id -eq $main.Id) { continue }
        $end = Get-CloseTime $e $now; $want = if ($end) { 'open' } else { 'closed' }
        if ($e.Last -ne $want) {
            # 正在启动的关不了，等它启动完
            if ($want -eq 'closed' -and $s.State -eq 'starting') { continue }
            [void](Edit-Schedule { param($h) if ($h[$id]) { $h[$id].Last = $want } })
            if ($want -eq 'open' -and $s.State -eq 'down') { Write-Log "$($s.Name)到开放时间，自动启动"; $Sync.Jobs.Enqueue(@{ Kind = 'start'; Id = $id; Tell = Format-When $end $now }) }
            if ($want -eq 'closed' -and $s.State -ne 'down') { Write-Log "$($s.Name)到关服时间，自动关闭"; $Sync.Jobs.Enqueue(@{ Kind = 'stop'; Id = $id }) }
            continue
        }
        if (-not $end -or $s.State -ne 'up') { continue }
        # 提前 10、5、1 分钟提醒，每次只说一遍。延长后重新算
        $left = ($end - $now).TotalMinutes; $mark = 1, 5, 10 | Where-Object { $left -le $_ } | Select-Object -First 1; $key = "$($end.ToString('dd HH:mm'))|$mark"
        if ($mark -and $script:Warned[$id] -ne $key) {
            $script:Warned[$id] = $key; $n = [Math]::Max(1, [Math]::Round($left)); $go = if ($main.State -eq 'up') { "，到时会送你回$($main.Name)" }
            try {
                [void](Invoke-Rcon $s.Dir "say §e[公告] §f$($s.Name)将在 §c$n 分钟§f后（$($end.ToString('HH:mm'))）关闭$go")
                if ($mark -eq 1) { [void](Invoke-Rcon $s.Dir "minecraft:title @a subtitle {`"text`":`"请收好东西`",`"color`":`"gray`"}"); [void](Invoke-Rcon $s.Dir "minecraft:title @a title {`"text`":`"1 分钟后关服`",`"color`":`"gold`"}") }
                Write-Log "$($s.Name)已提醒：$n 分钟后关服"
            } catch {}
        }
    }
}
# 定时启动好以后，在大厅说一声
function Send-Opened($svc, [string]$until) {
    $main = @(Get-Backends)[0]
    try { [void](Invoke-Rcon $main.Dir "say §e[公告] §f$($svc.Name)开放了，输入 §a/server $($svc.Id) §f进入，开到 $until") } catch {}
}
