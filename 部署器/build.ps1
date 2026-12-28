# 打包成品：dist\SLATT团队服务器部署器，复制到任何电脑都能用。先编译好 ..\控制台（它的 build.ps1）
param([string]$Out = "$PSScriptRoot\dist\SLATT团队服务器部署器")
$ErrorActionPreference = 'Stop'
# 编译 JinkraTune。要兼容 1.18.2 以上，按 Java 17 编译
$jdk = @((Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue | Where-Object Name -match '^jdk-2[5-9]' | Select-Object -First 1 -ExpandProperty FullName), "$PSScriptRoot\..\openjdk-26") | Where-Object { $_ -and (Test-Path "$_\bin\javac.exe") } | Select-Object -First 1
if (-not $jdk) { throw '找不到 JDK 25 以上版本' }
$tmp = Join-Path $env:TEMP "slatt-tune-build-$PID"; [void](New-Item -ItemType Directory "$tmp\out" -Force)
try {
    $libs = Get-ChildItem "$PSScriptRoot\..\slatt\servers\lobby\libraries" -Recurse -Filter *.jar | ForEach-Object FullName
    [IO.File]::WriteAllText("$tmp\args.txt", ("--release 17 -proc:none -encoding UTF-8 -Xlint:deprecation -cp `"$($libs -join ';')`" -d `"$tmp\out`" `"$PSScriptRoot\tune-plugin\src\cn\slatt\tune\JinkraTune.java`"" -replace '\\', '/'), (New-Object Text.UTF8Encoding $false))
    $said = & "$jdk\bin\javac.exe" '-J-Dstderr.encoding=UTF-8' "@$tmp\args.txt" 2>&1
    if ($LASTEXITCODE) { throw "JinkraTune 编译失败：$($said -join "`n")" }
    Copy-Item "$PSScriptRoot\tune-plugin\resources\*" "$tmp\out"
    & "$jdk\bin\jar.exe" --create --file "$PSScriptRoot\JinkraTune.jar" -C "$tmp\out" .
    if ($LASTEXITCODE) { throw 'JinkraTune 打包失败' }
} finally { Remove-Item $tmp -Recurse -Force }

$panel = Resolve-Path "$PSScriptRoot\..\控制台\dist"
foreach ($d in 'deploy', 'console\lib', 'servers') { [void](New-Item -ItemType Directory "$Out\$d" -Force) }
Copy-Item "$PSScriptRoot\start-all.bat" $Out -Force
foreach ($f in 'launcher.ps1', 'core.ps1', 'deploy.ps1', 'tune.ps1', 'elastic.ps1', 'schedule.ps1', 'update.ps1', 'JinkraTune.jar', 'setup-server.ps1', 'ui.ps1', 'find-java.bat', 'window.xaml', 'logo.png') { Copy-Item "$PSScriptRoot\$f" "$Out\deploy" -Force }
Copy-Item "$panel\JinkraConsole.jar" "$Out\deploy" -Force
Copy-Item "$panel\console\console.jar", "$panel\console\run.bat" "$Out\console" -Force
Copy-Item "$panel\console\lib\*.jar" "$Out\console\lib" -Force
Copy-Item "$PSScriptRoot\新项目说明.txt" "$Out\使用说明.txt" -Force
"已生成 $Out"
Get-ChildItem $Out -Recurse -File | ForEach-Object { '{0,10:N0}  {1}' -f $_.Length, $_.FullName.Substring($Out.Length + 1) }
