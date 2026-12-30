# 运行测试。-Part 是 security（登录、来源、注入、过期）或 features（全部功能），两个可以同时开；restart 会真的重启测试用的大厅和代理，要单独跑；guard 是登录防护，不用开服。其他几个先启动 testserver\servers\lobby 里的本地测试服（端口 25590）。features 还要启动 testserver 的代理，测试服里要有 PlaceholderAPI 和 JinkraLoad.jar。
param([ValidateSet('security','features','restart','guard')][string]$Part = 'features', [string]$Dist)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot; if (-not $Dist) { $Dist = "$here\dist" }
if ($Part -eq 'guard') {
  & "$here\..\openjdk-26\bin\java.exe" '-Dstdout.encoding=UTF-8' -cp ((@("$Dist\test.jar", "$Dist\console\console.jar") + (Get-ChildItem "$Dist\console\lib\*.jar").FullName) -join ';') jinkra.console.GuardTest
  exit $LASTEXITCODE
}
$lobby = "$here\testserver\servers\lobby"
$jars = @("$Dist\test.jar", "$Dist\console\console.jar") + (Get-ChildItem "$Dist\console\lib\*.jar").FullName +
  (Get-ChildItem "$lobby\plugins\LuckPerms\libs\sqlite-driver-*.jar" | Where-Object Name -notmatch 'remapped').FullName +
  (Get-ChildItem "$lobby\libraries\org\slf4j\slf4j-api" -Recurse -Filter *.jar | Select-Object -First 1).FullName
& "$here\..\openjdk-26\bin\java.exe" '-Dstdout.encoding=UTF-8' '-Djdk.httpclient.allowRestrictedHeaders=host' --enable-native-access=ALL-UNNAMED -cp ($jars -join ';') jinkra.console.SelfTest "$here\testserver" $Part
exit $LASTEXITCODE
