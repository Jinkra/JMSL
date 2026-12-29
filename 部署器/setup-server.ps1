# 安装运行环境（Windows / Windows Server）。一般不用直接运行，部署器需要时会自动调用它
# 做的事：装 Java 25 -> 装 PostgreSQL 17 -> 配置数据库 -> 建库建用户 -> 导入旧数据 -> 改插件配置 -> 开防火墙端口
# 可重复运行：已完成的步骤会跳过。
# 参数：-ConfigOnly   只用 deploy\.db-password 里的密码重写插件配置
#       -SkipImport   不导入旧数据
#       -NoDatabase   没有插件用到数据库，不装 PostgreSQL
#       -JavaPort / -BedrockPort   要在防火墙放行的端口，填 0 不放行
#       -Launched     由 JMSL.exe 调起（成功后自动关闭窗口）
#       -Root <路径>  服务端根目录（默认是本脚本的上一级）
param(
    [switch]$ConfigOnly,
    [switch]$SkipImport,
    [switch]$NoDatabase,
    [int]$JavaPort = 25565,
    [int]$BedrockPort = 19132,
    [switch]$Launched,
    [string]$Root
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PgVersion   = '17.9-1'
# 官方安装包的 SHA-256，换版本时一起改（微软 winget 源里有登记）
$PgHash      = '2166660AAADC7B71ED282F94C85ED047A81513807BDD4B01978ED1B02798A689'
# 本仓库发行版里的同一个文件，能走 GitHub 加速线路
$PgCopy      = "https://github.com/Jinkra/JMSL/releases/download/deps/postgresql-$PgVersion-windows-x64.exe"
$PgMajor     = '17'
$PgPrefix    = "C:\PostgreSQL\$PgMajor"
$PgService   = "postgresql-$PgMajor"

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Root) { $Root = Split-Path -Parent $Here }
. (Join-Path $Here 'ui.ps1')
. (Join-Path $Here 'lines.ps1')
$DbName     = $DbUser = $Brand.Database
$Dump       = Join-Path $Here $Brand.Dump
$PwFile     = Join-Path $Here '.db-password'
$SuPwFile   = Join-Path $Here '.pg-superpassword'
$Stamp      = Get-Date -Format 'yyyyMMdd-HHmmss'

function Die($m) {
    Step-Fail $m
    Write-Host ''
    Write-Host '  部署没有完成。把上面的报错截图发给技术，修好后重新双击 JMSL.exe 即可（已完成的步骤会跳过）。' -ForegroundColor Yellow
    Read-Host '  按回车键退出' | Out-Null
    exit 1
}

function New-Password {
    $chars = [char[]]'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
    $bytes = New-Object byte[] 32
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}

$Utf8NoBom = New-Object Text.UTF8Encoding($false)
function Write-Utf8([string]$path, [string]$text) { [IO.File]::WriteAllText($path, $text, $Utf8NoBom) }

# ---------- 插件配置改写（逐行处理，保留原文件的换行格式） ----------
function Edit-Lines([string]$path, [scriptblock]$fn) {
    if (-not (Test-Path $path)) { Note "没找到 $path"; return }
    Copy-Item $path "$path.bak-$Stamp"
    $raw = [IO.File]::ReadAllText($path)
    $nl = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = $raw -split "`r?`n"
    $out = & $fn $lines
    Write-Utf8 $path (($out) -join $nl)
    Detail "已写入 $($path.Substring($Root.Length).TrimStart('\'))"
}

function Set-LuckPerms([string]$path, [string]$pass) {
    Edit-Lines $path {
        param($lines)
        $in = $false; $done = @{}
        foreach ($l in $lines) {
            if ($l -match '^storage-method:') { 'storage-method: postgresql'; continue }
            if ($l -match '^data:') { $in = $true; $l; continue }
            if ($in -and $l -match '^[^ #\t]') { $in = $false }
            if ($in -and $l -match '^  (address|database|username|password):' -and -not $done[$Matches[1]]) {
                $k = $Matches[1]; $done[$k] = $true
                switch ($k) {
                    'address'  { '  address: 127.0.0.1:5432' }
                    'database' { "  database: $DbName" }
                    'username' { "  username: $DbUser" }
                    'password' { "  password: '$pass'" }
                }
                continue
            }
            $l
        }
    }
}

function Set-AuthMe([string]$path, [string]$pass) {
    $map = [ordered]@{
        backend = 'POSTGRESQL'; mySQLHost = '127.0.0.1'; mySQLPort = "'5432'"; mySQLUseSSL = 'false'
        mySQLUsername = $DbUser; mySQLPassword = $pass; mySQLDatabase = $DbName
    }
    Edit-Lines $path {
        param($lines)
        foreach ($l in $lines) {
            if ($l -match '^    (\w+):' -and $map.Contains($Matches[1])) { "    $($Matches[1]): $($map[$Matches[1]])" } else { $l }
        }
    }
}

function Set-HuskHomes([string]$path, [string]$pass) {
    $map = @{ host = '127.0.0.1'; port = '5432'; database = $DbName; username = $DbUser; password = $pass }
    Edit-Lines $path {
        param($lines)
        $inDb = $false; $inCred = $false
        foreach ($l in $lines) {
            if ($l -match '^database:') { $inDb = $true; $l; continue }
            if ($inDb -and $l -match '^[^ #\t]') { $inDb = $false }
            if ($inDb -and $l -match '^  type:') { '  type: POSTGRESQL'; continue }
            if ($inDb -and $l -match '^  credentials:') { $inCred = $true; $l; continue }
            if ($inCred -and $l -notmatch '^    ') { $inCred = $false }
            if ($inCred -and $l -match '^    (\w+):' -and $map.ContainsKey($Matches[1])) { "    $($Matches[1]): $($map[$Matches[1]])"; continue }
            $l
        }
    }
}

function Set-AllConfigs([string]$pass) {
    Set-LuckPerms (Join-Path $Root 'plugins\luckperms\config.yml') $pass
    # 所有子服：有哪个插件就写哪个（以后加子服不用改这里）
    foreach ($dir in Get-ChildItem (Join-Path $Root 'servers') -Directory) {
        $pl = Join-Path $dir.FullName 'plugins'
        if (Test-Path "$pl\LuckPerms\config.yml") { Set-LuckPerms "$pl\LuckPerms\config.yml" $pass }
        if (Test-Path "$pl\AuthMe\config.yml")    { Set-AuthMe    "$pl\AuthMe\config.yml" $pass }
        if (Test-Path "$pl\HuskHomes\config.yml") { Set-HuskHomes "$pl\HuskHomes\config.yml" $pass }
    }
}

if ($ConfigOnly) {
    Initialize-UI '重写插件数据库配置'
    Start-Steps 1
    Step '写入插件配置'
    if (-not (Test-Path $PwFile)) { Die "没有 $PwFile，请先完整部署一次" }
    Set-AllConfigs ([IO.File]::ReadAllText($PwFile).Trim())
    Step-Ok
    exit 0
}

Initialize-UI '首次部署：安装运行环境'

# ---------- 管理员检查 ----------
$id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Die '需要管理员权限：请双击 JMSL.exe 并在弹窗里点“是”' }

$Tmp = Join-Path $env:TEMP 'jmsl-setup'
New-Item -ItemType Directory -Force $Tmp | Out-Null
$Total = [Diagnostics.Stopwatch]::StartNew()
Start-Steps $(if ($NoDatabase) { 2 } else { 7 })

# 运行安装程序，期间显示转圈
function Invoke-Installer([string]$file, [string[]]$argList, [string]$label) {
    $p = Start-Process $file -PassThru -ArgumentList $argList
    [void](Wait-WithSpinner $label { $false } 1800 $p)
    $p.WaitForExit()
    $p.ExitCode
}

# ---------- 1. Java 25 ----------
Step '安装 Java 25 运行环境'
$javaOk = Get-ChildItem 'C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Java' -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^jdk-(2[5-9]|[3-9]\d)' -and (Test-Path "$($_.FullName)\bin\java.exe") }
if ($javaOk) {
    Step-Skip "已安装：$($javaOk[0].Name)"
} else {
    try {
        Detail '查询最新版 Eclipse Temurin 25 ...'
        $api = Invoke-RestMethod 'https://api.adoptium.net/v3/assets/latest/25/hotspot?architecture=x64&image_type=jdk&os=windows&vendor=eclipse'
        $msi = Join-Path $Tmp 'temurin25.msi'
        Detail "下载 Java $($api[0].version.semver)"
        $f = $api[0].binary.installer
        if ($f.link -notmatch '^https://github\.com/adoptium/' -or $f.checksum -notmatch '^[0-9a-fA-F]{64}$') { throw '官方接口返回的内容不对' }
        Get-FileWithProgress (Get-Lines $f.link) $msi $f.checksum
    } catch { Die "Java 下载失败：$($_.Exception.Message)" }
    $code = Invoke-Installer 'msiexec.exe' @('/i', "`"$msi`"", '/qn', 'ADDLOCAL=FeatureMain,FeatureEnvironment,FeatureJarFileRunWith,FeatureJavaHome') '正在安装 Java'
    if ($code -ne 0) { Die "Java 安装失败，退出码 $code" }
    Step-Ok 'Java 25 安装完成'
}

if (-not $NoDatabase) {
# ---------- 2. PostgreSQL ----------
Step "安装 PostgreSQL $PgMajor 数据库"
$svc = Get-CimInstance Win32_Service | Where-Object { $_.Name -like 'postgresql*' } | Select-Object -First 1
if ($svc) {
    if (-not (Test-Path $SuPwFile)) {
        Die "这台机器已有 PostgreSQL（$($svc.Name)），但不是本部署器装的。请把 postgres 超级用户密码写进 deploy\.pg-superpassword 后重试"
    }
    $su = [IO.File]::ReadAllText($SuPwFile).Trim()
    Step-Skip "已安装：$($svc.Name)"
} else {
    $su = if (Test-Path $SuPwFile) { [IO.File]::ReadAllText($SuPwFile).Trim() } else { New-Password }
    Write-Utf8 $SuPwFile $su
    $exe = Join-Path $Tmp "postgresql-$PgVersion.exe"
    if ((Test-Path $exe) -and (Test-Hash $exe $PgHash)) {
        Detail '安装包已下载过，直接使用'
    } else {
        Detail "下载 PostgreSQL $PgVersion（约 370MB）"
        try { Get-FileWithProgress (Get-Lines "https://get.enterprisedb.com/postgresql/postgresql-$PgVersion-windows-x64.exe" (@("JMSL 副本|$PgCopy") + @($GitHubRelays.Keys | ForEach-Object { "$_|$($GitHubRelays[$_])$PgCopy" }))) $exe $PgHash }
        catch { Die "PostgreSQL 下载失败：$($_.Exception.Message)" }
    }
    $pgArgs = @('--mode', 'unattended', '--unattendedmodeui', 'none', '--superpassword', $su,
                '--serverport', '5432', '--servicename', $PgService, '--prefix', $PgPrefix,
                '--datadir', "$PgPrefix\data", '--disable-components', 'stackbuilder,pgAdmin')
    $code = Invoke-Installer $exe $pgArgs '正在安装 PostgreSQL（需要几分钟）'
    if ($code -ne 0) { Die "PostgreSQL 安装失败，退出码 $code" }
    $svc = Get-CimInstance Win32_Service | Where-Object { $_.Name -like 'postgresql*' } | Select-Object -First 1
    if (-not $svc) { Die 'PostgreSQL 装完了但找不到服务' }
    Step-Ok "安装到 $PgPrefix"
}

# ---------- 3. 配置数据库服务 ----------
Step '配置数据库服务'
if ($svc.PathName -notmatch '"?([^"]+\\bin)\\pg_ctl\.exe"?') { Die "认不出 PostgreSQL 路径：$($svc.PathName)" }
$PgBin = $Matches[1]
$Psql = Join-Path $PgBin 'psql.exe'
$DataDir = if ($svc.PathName -match '-D\s+"([^"]+)"') { $Matches[1] } elseif ($svc.PathName -match '-D\s+(\S+)') { $Matches[1] } else { $null }
if ($DataDir -and (Test-Path "$DataDir\postgresql.conf")) {
    $conf = [IO.File]::ReadAllText("$DataDir\postgresql.conf")
    if ($conf -notmatch "(?m)^listen_addresses\s*=\s*'localhost'") {
        Copy-Item "$DataDir\postgresql.conf" "$DataDir\postgresql.conf.bak-$Stamp"
        $conf = $conf -replace "(?m)^#?listen_addresses\s*=.*$", "listen_addresses = 'localhost'"
        Write-Utf8 "$DataDir\postgresql.conf" $conf
        Detail '数据库设为只监听本机（外网连不到）'
    }
}
Set-Service $svc.Name -StartupType Automatic
Detail '设为开机自动启动'
Restart-Service $svc.Name
$env:PGCLIENTENCODING = 'UTF8'

function Invoke-Psql([string]$user, [string]$pass, [string]$db, [string[]]$more) {
    $env:PGPASSWORD = $pass
    $ErrorActionPreference = 'Continue'
    $o = & $Psql -h 127.0.0.1 -p 5432 -U $user -d $db -v ON_ERROR_STOP=1 -tA @more 2>&1
    if ($LASTEXITCODE -ne 0) { throw "psql 出错：$o" }
    ($o | Out-String).Trim()
}

$ready = Wait-WithSpinner '等待数据库启动' { try { Invoke-Psql 'postgres' $su 'postgres' @('-c', 'select 1') | Out-Null; $true } catch { Start-Sleep 1; $false } } 60
if (-not $ready) { Die '连不上 PostgreSQL（超级用户密码不对，或服务没起来）' }
Step-Ok "PostgreSQL $(Invoke-Psql 'postgres' $su 'postgres' @('-c', 'show server_version')) 运行中"

# ---------- 4. 建用户、建库 ----------
Step '创建数据库和账号'
if (Test-Path $PwFile) {
    # 部署过：用插件配置里记着的名字
    $old = [IO.File]::ReadAllText($PwFile).Trim()
    foreach ($f in 'LuckPerms', 'AuthMe', 'HuskHomes') {
        # 里面有我们存的密码，才是部署时写的
        $name = Get-ChildItem (Join-Path $Root "servers\*\plugins\$f\config.yml"), (Join-Path $Root "plugins\$f\config.yml"), (Join-Path $Root "*\plugins\$f\config.yml") -ErrorAction SilentlyContinue | ForEach-Object {
            $t = [IO.File]::ReadAllText($_.FullName); if ($old -and $t.Contains($old) -and $t -match '(?m)^[ \t]*(?:mySQLDatabase|database):[ \t]*["'']?([\w-]+)') { $Matches[1] } } | Select-Object -First 1
        if ($name) { $DbName = $DbUser = $name; break }
    }
} else {
    # 同一台机器上别的项目可能已经用了这个名字，不能动它的密码
    $n = 1; $want = $DbName
    while ((Invoke-Psql 'postgres' $su 'postgres' @('-c', "select 1 from pg_roles where rolname='$DbUser' union select 1 from pg_database where datname='$DbName'")) -eq '1') { $n++; $DbName = $DbUser = "$want$n" }
}
$pass = if (Test-Path $PwFile) { [IO.File]::ReadAllText($PwFile).Trim() } else { New-Password }
Write-Utf8 $PwFile $pass
if ((Invoke-Psql 'postgres' $su 'postgres' @('-c', "select 1 from pg_roles where rolname='$DbUser'")) -eq '1') {
    Invoke-Psql 'postgres' $su 'postgres' @('-c', "alter role $DbUser with login password '$pass'") | Out-Null
    Detail "账号 $DbUser 已存在，已更新密码"
} else {
    Invoke-Psql 'postgres' $su 'postgres' @('-c', "create role $DbUser with login password '$pass'") | Out-Null
    Detail "已创建账号 $DbUser"
}
if ((Invoke-Psql 'postgres' $su 'postgres' @('-c', "select 1 from pg_database where datname='$DbName'")) -eq '1') {
    Detail "数据库 $DbName 已存在"
} else {
    Invoke-Psql 'postgres' $su 'postgres' @('-c', "create database $DbName owner $DbUser encoding 'UTF8' template template0") | Out-Null
    Detail "已创建数据库 $DbName"
}
Invoke-Psql 'postgres' $su $DbName @('-c', "alter schema public owner to $DbUser") | Out-Null
Invoke-Psql $DbUser $pass $DbName @('-c', 'select 1') | Out-Null
Step-Ok '连接测试通过'

# ---------- 5. 导入数据 ----------
Step '导入旧数据'
$tables = Invoke-Psql $DbUser $pass $DbName @('-c', "select count(*) from information_schema.tables where table_schema='public'")
if ($SkipImport) {
    Step-Skip '按参数要求不导入'
} elseif (-not (Test-Path $Dump)) {
    Step-Skip "没有 deploy\$($Brand.Dump)，使用空数据库（插件首次启动会自动建表）"
} elseif ($tables -ne '0') {
    Step-Skip "数据库里已有 $tables 张表，为避免覆盖不再导入"
} else {
    Detail "读取 $($Brand.Dump)（$(Format-Size (Get-Item $Dump).Length)）"
    $clean = Join-Path $Tmp 'import-clean.sql'
    $lines = [IO.File]::ReadAllLines($Dump) | Where-Object { $_ -notmatch '^(SET transaction_timeout|\\restrict|\\unrestrict)' }
    [IO.File]::WriteAllLines($clean, [string[]]$lines, $Utf8NoBom)
    $env:PGPASSWORD = $pass
    $errLog = Join-Path $Here 'import-errors.log'
    $p = Start-Process $Psql -PassThru -NoNewWindow -RedirectStandardError $errLog -RedirectStandardOutput (Join-Path $Tmp 'import-out.log') `
        -ArgumentList @('-q', '-h', '127.0.0.1', '-p', '5432', '-U', $DbUser, '-d', $DbName, '-f', "`"$clean`"")
    [void](Wait-WithSpinner '正在导入' { $false } 1800 $p)
    $tables = Invoke-Psql $DbUser $pass $DbName @('-c', "select count(*) from information_schema.tables where table_schema='public'")
    if ((Get-Item $errLog).Length -gt 0) { Note "导入时有报错，详见 deploy\import-errors.log" } else { Remove-Item $errLog }
    Step-Ok "导入了 $tables 张表"
}

# ---------- 6. 插件配置 ----------
Step '写入插件数据库配置'
Set-AllConfigs $pass
Step-Ok '代理和子服的 LuckPerms、AuthMe、HuskHomes 已连上数据库'

}

# ---------- 7. 防火墙 ----------
Step '系统设置（防火墙、电源计划）'
$rules = @(
    @{ Name = "$($Brand.Name) Java $JavaPort";       Proto = 'TCP'; Port = $JavaPort; Desc = 'Java 版' },
    @{ Name = "$($Brand.Name) Bedrock $BedrockPort"; Proto = 'UDP'; Port = $BedrockPort; Desc = '基岩版' }
    # 新版 Geyser 用 NetherNet，玩家先经 TCP 找到服务器
    @{ Name = "$($Brand.Name) Bedrock TCP $BedrockPort"; Proto = 'TCP'; Port = $BedrockPort; Desc = '基岩版' }
) | Where-Object { $_.Port -gt 0 }
foreach ($r in $rules) {
    if (Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue) {
        Detail "$($r.Proto) $($r.Port)（$($r.Desc)）已放行过"
    } else {
        New-NetFirewallRule -DisplayName $r.Name -Direction Inbound -Action Allow -Protocol $r.Proto -LocalPort $r.Port | Out-Null
        Detail "已放行 $($r.Proto) $($r.Port)（$($r.Desc)）"
    }
}
$ErrorActionPreference = 'Continue'
powercfg /setactive SCHEME_MIN 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { Detail '电源计划已切换为“高性能”（CPU 不降频）' } else { Note '电源计划切换失败（云服务器上可能不支持，可忽略）' }
$ErrorActionPreference = 'Stop'
Step-Ok

Write-Utf8 (Join-Path $Here '.setup-done') $Stamp

$line = '=' * $script:UiWidth
Write-Host ''
Write-Host "  $line" -ForegroundColor DarkGreen
Write-Host ('  ' + (Format-Center ("部署完成！总用时 {0:mm\:ss}" -f $Total.Elapsed) $script:UiWidth)) -ForegroundColor Green
Write-Host "  $line" -ForegroundColor DarkGreen
Write-Host ''
if (-not $NoDatabase) {
Write-Host '  - 数据库只监听本机 127.0.0.1:5432，外网连不到' -ForegroundColor Gray
Write-Host '  - 密码保存在 deploy\.db-password 和 deploy\.pg-superpassword（不要外传）' -ForegroundColor Gray
Write-Host "  - 改动过的配置都有备份：*.bak-$Stamp" -ForegroundColor Gray
}
Write-Host "  - 云服务器还要在服务商的安全组里放行 TCP $JavaPort$(if ($BedrockPort) { " 、TCP 和 UDP $BedrockPort" })" -ForegroundColor Yellow
Write-Host ''
if ($Launched) {
    Write-Host '  5 秒后自动关闭本窗口，回到开服器继续开服 ...' -ForegroundColor Cyan
    Start-Sleep 5
}
