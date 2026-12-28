# 动态内存：运行中按实际占用给每个子服调内存，不用重启。由 core.ps1 加载。
# 做法：启动参数换成 ZGC，-Xmx 只当上限；部署器每 10 秒算一次每个子服该用多少，写进 plugins\JinkraTune\heap，
# JinkraTune 据此改 ZGC 的 SoftMaxHeapSize，用不到的内存会还给系统。目标不是硬限制，真不够时子服仍可超过它。
# 哪些子服开了，记在 deploy\tuning.json 的 Elastic。启动脚本在下次启动前改，原来的留在 run.bat.固定内存。

$OldFlags = '\s-(?:Xm[sn]\S+|XX:(?:[+-](?:UseG1GC|UseParallelGC|UseSerialGC|UseShenandoahGC|UseZGC|ZGenerational|ParallelRefProcEnabled|DisableExplicitGC|AlwaysPreTouch|UseStringDeduplication|ExplicitGCInvokesConcurrent)|(?:G1\w+|MaxGCPauseMillis|GCTimeRatio|InitiatingHeapOccupancyPercent|SurvivorRatio|MaxTenuringThreshold|NewRatio|MinHeapFreeRatio|MaxHeapFreeRatio|SoftMaxHeapSize|ZUncommitDelay|ConcGCThreads|ParallelGCThreads)=\S+)|D(?:using\.aikars\.flags|aikars\.new\.flags)=\S+)(?=\s)'
function Convert-ToElastic([string]$text, [double]$cap) {
    # 部署器没接上之前先用上限的一半，免得启动时就把内存占满
    $soft = [int]([Math]::Max(1.5, $cap / 2) * 1024); $done = $false
    $lines = foreach ($l in $text -split '(?<=\n)') {
        if (-not $done -and $l -notmatch '^\s*(rem\b|::)' -and $l -match '\s-Xmx\S+' -and $l -match '\s-jar\s') {
            $l = [regex]::Replace($l, $OldFlags, ''); $l = [regex]::new('(\s-Xmx\S+)').Replace($l, " -Xms1G`$1 -XX:+UseZGC -XX:SoftMaxHeapSize=${soft}M -XX:ZUncommitDelay=20", 1); $done = $true
        }
        $l
    }
    if ($done) { -join $lines }
}
function Test-Elastic([string]$dir) { $f = Get-StartBat $dir; [bool]($f -and [IO.File]::ReadAllText($f, $Latin1) -match '(?m)^[^\r\n]*\s-XX:SoftMaxHeapSize=') }
# 动态内存的子服启动时至少要空出这么多 GB：最低堆 1.5，加上堆外的和系统的余量
$ElasticStart = 3.0
function Get-Floor([bool]$main, [double]$cap) { [Math]::Min($(if ($main) { 4.0 } else { 1.5 }), $cap) }

# 启动前调用（子服已停）：按设置换启动参数，装上能调内存的 JinkraTune
function Update-Elastic($svc) {
    $want = (Edit-Tuning).Elastic -contains $svc.Id; $f = Get-StartBat $svc.Dir; $keep = "$f.固定内存"
    if ($svc.Kind -ne 'backend' -or -not $f) { return }
    if ($want) {
        $old = [IO.File]::ReadAllText($f, $Latin1)
        if (-not (Test-Elastic $svc.Dir)) { Copy-Item -LiteralPath $f $keep -Force }
        $new = Convert-ToElastic $old (Get-RunMemory $svc.Dir)
        if (-not $new) { throw "没认出$($svc.Name)启动脚本里的 -Xmx 和 -jar，不能用动态内存。在`“性能`”页关掉它再启动" }
        if ($new -cne $old) { [IO.File]::WriteAllText($f, $new, $Latin1) }
        $jar = Join-Path $Source 'JinkraTune.jar'; $to = Join-Path $svc.Dir 'plugins\JinkraTune.jar'
        if (-not (Test-Path -LiteralPath $to) -or (Get-FileHash -LiteralPath $to).Hash -ne (Get-FileHash -LiteralPath $jar).Hash) { Install-Plugin $jar $svc.Dir }
        $own = Join-Path $svc.Dir 'plugins\JinkraTune'; [void](New-Item -ItemType Directory $own -Force)
        # 只管内存，不让它顺便改视距
        if (-not (Test-Auto $svc.Id)) { [IO.File]::WriteAllText("$own\off", '') }
        Remove-Item -LiteralPath "$own\heap", "$own\status.json" -ErrorAction SilentlyContinue
    } elseif (Test-Elastic $svc.Dir) {
        # 换回原来的参数，内存大小用现在设置的
        $gb = Get-RunMemory $svc.Dir
        if (-not (Test-Path -LiteralPath $keep)) { throw "找不到 $keep，请手动把启动参数改回来" }
        Copy-Item -LiteralPath $keep $f -Force; Remove-Item -LiteralPath $keep
        if ($gb -ne (Get-RunMemory $svc.Dir)) { $w = Read-Waiting; $w[$svc.Id] = $gb; Save-Waiting $w; Update-RunMemory $svc }
    }
}
function Set-Elastic([string]$id, [bool]$on) {
    $svc = Get-One $id; $f = Get-StartBat $svc.Dir
    if ($on -and (-not $f -or -not (Convert-ToElastic ([IO.File]::ReadAllText($f, $Latin1)) 4))) { throw "没认出$($svc.Name)启动脚本里的 -Xmx 和 -jar，不能用动态内存" }
    if ($on -and (Get-Core $svc.Dir).Number -lt [version]'1.18.2') { throw '动态内存要 1.18.2 以上的 Paper、Purpur 或 Leaf' }
    [void](Edit-Tuning { param($t) $t.Elastic = @(@($t.Elastic | Where-Object { $_ -ne $id }) + @(if ($on) { $id })) })
    Write-Log "$($svc.Name)$(if ($on) { '开启' } else { '关闭' })动态内存"
    "已$(if ($on) { '开启' } else { '关闭' })，$(if (Test-Port $svc.Port) { "重启$($svc.Name)后生效" } else { "下次启动$($svc.Name)时生效" })"
}

# 分内存。$items：Id、Main 是不是大厅、Live 回收后还在用的、Cap 上限、Players（单位都是 GB）；$pool 能分的总数。返回 Id -> GB
function Split-Elastic($items, [double]$pool) {
    $r = @{}; $low = 0.0; $sum = 0.0
    foreach ($i in $items) {
        $floor = Get-Floor $i.Main $i.Cap; $low += $floor
        # ZGC 边跑边回收，要留出差不多一倍的空地方
        $r[$i.Id] = [Math]::Min($i.Cap, [Math]::Max($floor, [Math]::Ceiling(($i.Live * 1.8 + 0.5) * 4) / 4)); $sum += $r[$i.Id]
    }
    if ($sum -gt $pool) {
        # 不够分：每个先保证最低值，剩下的按需要的比例给
        $k = if ($sum -gt $low) { [Math]::Max(0.0, ($pool - $low) / ($sum - $low)) } else { 0.0 }
        foreach ($i in $items) { $floor = Get-Floor $i.Main $i.Cap; $r[$i.Id] = $floor + [Math]::Floor(($r[$i.Id] - $floor) * $k * 4) / 4 }
        return $r
    }
    # 有剩余：大厅占大头，有人玩的子服也分一些，没人的只拿需要的
    $left = $pool - $sum; $weight = @{}
    foreach ($i in $items) { $weight[$i.Id] = $(if ($i.Main) { 2.0 } elseif ($i.Players -gt 0) { 1.0 } else { 0.0 }) + $i.Players / 15 }
    while ($left -ge 0.25) {
        $next = $items | Where-Object { $weight[$_.Id] -gt 0 -and $r[$_.Id] + 0.25 -le $_.Cap } | Sort-Object { $r[$_.Id] / $weight[$_.Id] } | Select-Object -First 1
        if (-not $next) { break }
        $r[$next.Id] += 0.25; $left -= 0.25
    }
    $r
}

# 状态线程每 10 秒调用一次。$Sync.Opening 是正在等内存、马上要启动的子服
$script:Elastic = @{}
function Update-Balance($snap) {
    $main = $snap.Services | Where-Object Kind -eq 'backend' | Select-Object -First 1; $items = @()
    # 给系统留的。别的程序占多少不用算，都体现在空闲内存里
    $pool = $snap.Host.MemTotal / 1GB; $pool = ($snap.Host.MemTotal - $snap.Host.MemUsed) / 1GB - [Math]::Max(1.2, $pool * 0.06)
    foreach ($s in $snap.Services | Where-Object { $_.Kind -eq 'backend' -and $_.ElasticNow }) {
        $opening = $Sync.Opening -eq $s.Id
        if ($s.State -eq 'down' -and -not $opening) { $script:Elastic.Remove($s.Id); continue }
        $used = $s.Memory / 1GB; $t = $s.Tune
        if ($t -and $t.committed) { $have = [Math]::Min($t.committed / 1GB, [Math]::Max(0.0, $used - 0.5)); $live = $t.live / 1GB }
        else { $have = [Math]::Max(0.0, $used - 0.8); $live = 1.0; $pool -= [Math]::Max(0.0, 0.8 - $used) }   # 还在启动，堆外的内存先预留出来
        $pool += $have
        $items += [pscustomobject]@{ Id = $s.Id; Dir = $s.Dir; Main = $s.Id -eq $main.Id; Live = $live; Cap = [Math]::Max(1.0, $s.Limit); Players = $s.Online }
    }
    if (-not $items) { return }
    $plan = Split-Elastic $items $pool; $tight = ($plan.Values | Measure-Object -Sum).Sum -gt $pool
    foreach ($i in $items) {
        $to = $plan[$i.Id]; $now = $script:Elastic[$i.Id]
        # 差得不多就不动，免得来回跳。内存紧张时往下调要马上做
        if ($now -and [Math]::Abs($to - $now) -lt [Math]::Max(0.2, [Math]::Min(0.5, $now * 0.15)) -and -not ($tight -and $to -lt $now)) { continue }
        $dir = Join-Path $i.Dir 'plugins\JinkraTune'
        try { [void](New-Item -ItemType Directory $dir -Force); [IO.File]::WriteAllText("$dir\heap", [string][long]($to * 1GB)); $script:Elastic[$i.Id] = $to } catch {}
    }
    if ($tight -and -not $script:Tight) { Write-Log '内存紧张，动态内存的子服都已压到最低' 'error'; Send-Toast '内存紧张，建议关掉一个子服' $true }
    $script:Tight = $tight
}
# 启动前调用：让别的子服先让出内存。大厅不等，它必须能启动
function Wait-Memory($svc) {
    $list = @(Get-Backends); $on = @((Edit-Tuning).Elastic); if ($svc.Kind -ne 'backend' -or $svc.Id -eq $list[0].Id -or -not $on -or (Test-Port $svc.Port) -or (Find-Window $svc)) { return }
    $need = if ($on -contains $svc.Id) { $ElasticStart } else { (Get-RunMemory $svc.Dir) * 1.12 + 1 }
    if ((Get-FreeMemory) -ge $need + 1) { return }
    $Sync.Opening = $svc.Id; $end = (Get-Date).AddSeconds(75)
    try {
        while (($f = Get-FreeMemory) -lt $need) {
            if ((Get-Date) -gt $end) { throw ('内存只空出 {0:0.0} GB，启动{1}至少要 {2:0.0} GB。请先关掉别的子服' -f $f, $svc.Name, $need) }
            Set-Detail ('等别的子服让出内存，已空出 {0:0.0} GB，要 {1:0.0} GB' -f $f, $need); Start-Sleep -Seconds 1
        }
    } catch { $Sync.Opening = ''; throw }
}
