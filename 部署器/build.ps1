# 打包成品：dist\JMSL-SLATT，复制到任何电脑都能用。先编译好 ..\控制台（它的 build.ps1）
# -Overlay 定制版的文件夹，里面的文件盖在成品上；-Panel 面板的成品
param([string]$Out = "$PSScriptRoot\dist\JMSL-SLATT", [string]$Overlay, [string]$Panel = "$PSScriptRoot\..\控制台\dist")
$ErrorActionPreference = 'Stop'
# 编译 JinkraTune。要兼容 1.18.2 以上，按 Java 17 编译
$jdk = @((Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue | Where-Object Name -match '^jdk-2[5-9]' | Select-Object -First 1 -ExpandProperty FullName), "$PSScriptRoot\..\openjdk-26") | Where-Object { $_ -and (Test-Path "$_\bin\javac.exe") } | Select-Object -First 1
if (-not $jdk) { throw '找不到 JDK 25 以上版本' }
$tmp = Join-Path $env:TEMP "jmsl-tune-build-$PID"; [void](New-Item -ItemType Directory "$tmp\out" -Force)
try {
    $server = Get-ChildItem "$PSScriptRoot\.." -Directory | Where-Object { Test-Path "$($_.FullName)\servers\lobby\libraries" } | Select-Object -First 1 -ExpandProperty FullName
    if (-not $server) { throw '找不到 servers\lobby\libraries，见 README 的“从源码编译”' }
    $libs = Get-ChildItem "$server\servers\lobby\libraries" -Recurse -Filter *.jar | ForEach-Object FullName
    [IO.File]::WriteAllText("$tmp\args.txt", ("--release 17 -proc:none -encoding UTF-8 -Xlint:deprecation -cp `"$($libs -join ';')`" -d `"$tmp\out`" `"$PSScriptRoot\tune-plugin\src\jinkra\tune\JinkraTune.java`"" -replace '\\', '/'), (New-Object Text.UTF8Encoding $false))
    $said = & "$jdk\bin\javac.exe" '-J-Dstderr.encoding=UTF-8' "@$tmp\args.txt" 2>&1
    if ($LASTEXITCODE) { throw "JinkraTune 编译失败：$($said -join "`n")" }
    Copy-Item "$PSScriptRoot\tune-plugin\resources\*" "$tmp\out"
    & "$jdk\bin\jar.exe" --create --file "$PSScriptRoot\JinkraTune.jar" -C "$tmp\out" .
    if ($LASTEXITCODE) { throw 'JinkraTune 打包失败' }
} finally { Remove-Item $tmp -Recurse -Force }

# 编译 JMSL.exe，用 Windows 自带的编译器。再装进 jmsl-exe.jar，老版本更新时靠它拿到 exe
& "$PSScriptRoot\exe\build.ps1"

$panel = Resolve-Path $Panel
$from = { param($n) if ($Overlay -and (Test-Path "$Overlay\$n")) { "$Overlay\$n" } else { "$PSScriptRoot\$n" } }
foreach ($d in 'deploy', 'console\lib', 'servers') { [void](New-Item -ItemType Directory "$Out\$d" -Force) }
Copy-Item (& $from 'start-all.bat') $Out -Force
Copy-Item "$PSScriptRoot\exe\JMSL.exe" $Out -Force
Copy-Item "$PSScriptRoot\exe\jmsl-exe.jar" "$Out\deploy" -Force
foreach ($f in 'launcher.ps1', 'brand.ps1', 'core.ps1', 'lines.ps1', 'deploy.ps1', 'create.ps1', 'tune.ps1', 'elastic.ps1', 'schedule.ps1', 'update.ps1', 'JinkraTune.jar', 'setup-server.ps1', 'ui.ps1', 'find-java.bat', 'window.xaml', 'logo.png', 'pair-dark.png', 'pair-light.png', 'tray.png') { Copy-Item (& $from $f) "$Out\deploy" -Force }
Copy-Item "$panel\JinkraConsole.jar" "$Out\deploy" -Force
Copy-Item "$panel\console\console.jar", "$panel\console\run.bat" "$Out\console" -Force
Copy-Item "$panel\console\lib\*.jar" "$Out\console\lib" -Force
Copy-Item (& $from '新项目说明.txt') "$Out\使用说明.txt" -Force
# 许可协议存成记事本能直接看的格式；Gson 的许可证要求附上原文
[IO.File]::WriteAllText("$Out\许可协议.txt", ([IO.File]::ReadAllText("$PSScriptRoot\..\LICENSE") -replace "`r?`n", "`r`n"), (New-Object Text.UTF8Encoding $true))
Copy-Item "$PSScriptRoot\..\licenses\gson-LICENSE.txt" "$Out\console\lib" -Force
"已生成 $Out"
Get-ChildItem $Out -Recurse -File | ForEach-Object { '{0,10:N0}  {1}' -f $_.Length, $_.FullName.Substring($Out.Length + 1) }
