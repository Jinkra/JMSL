# 编译面板，生成 dist\console（可直接放进开服目录 slatt\console）。-Jdk 可省略。
param([string]$Jdk)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if (-not $Jdk) {
  $Jdk = @((Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue | Where-Object Name -match '^jdk-2[5-9]' | Select-Object -First 1 -ExpandProperty FullName), "$here\..\openjdk-26") |
    Where-Object { $_ -and (Test-Path "$_\bin\javac.exe") } | Select-Object -First 1
}
if (-not $Jdk) { throw '找不到 JDK 25 以上版本，请用 -Jdk 指定' }
$lib = "$here\..\slatt\servers\lobby\libraries"
$jars = "$lib\com\google\code\gson\gson\2.13.2\gson-2.13.2.jar", "$lib\org\postgresql\postgresql\42.7.5\postgresql-42.7.5.jar"
$out = Join-Path $env:TEMP "slatt-console-build-$PID"; $dist = "$here\dist\console"
New-Item -ItemType Directory "$out\main", "$out\test", "$out\proxy", "$dist\lib" -Force | Out-Null
function Compile([string]$from, [string]$to, [string]$cp, [string]$release = '21') {
  # 参数写进文件：javac 参数文件里反斜杠要写成斜杠
  $o = @('--release', $release, '-proc:none', '-Xlint:deprecation,unchecked', '-encoding', 'UTF-8', '-cp', "`"$($cp -replace '\\', '/')`"", '-d', "`"$($to -replace '\\', '/')`"") +
    ((Get-ChildItem $from -Recurse -Filter *.java).FullName | ForEach-Object { "`"$($_ -replace '\\', '/')`"" })
  [IO.File]::WriteAllLines("$to.txt", $o, (New-Object Text.UTF8Encoding $false))
  & "$Jdk\bin\javac.exe" '-J-Dstderr.encoding=UTF-8' '-J-Dstdout.encoding=UTF-8' "@$to.txt"
  if ($LASTEXITCODE -ne 0) { throw "编译失败：$from" }
}
try {
  Compile "$here\src" "$out\main" ($jars -join ';')
  Copy-Item "$here\resources\*" "$out\main" -Recurse
  Copy-Item $jars "$dist\lib"
  Copy-Item "$here\run.bat" $dist
  [IO.File]::WriteAllText("$out\manifest.txt", "Main-Class: cn.slatt.console.Main`r`nClass-Path: lib/gson-2.13.2.jar lib/postgresql-42.7.5.jar`r`n")
  & "$Jdk\bin\jar.exe" --create --file "$dist\console.jar" --manifest "$out\manifest.txt" -C "$out\main" .
  if ($LASTEXITCODE -ne 0) { throw 'jar 失败' }
  # 代理插件：放进开服目录 plugins（Velocity 4.4 要求 Java 25），代理重启后网页控制台才能给代理发命令
  Compile "$here\proxy-plugin\src" "$out\proxy" "$here\..\slatt\velocity-4.4.1-1.jar" 25
  Copy-Item "$here\proxy-plugin\resources\*" "$out\proxy"
  & "$Jdk\bin\jar.exe" --create --file "$here\dist\JinkraConsole.jar" -C "$out\proxy" .
  if (Get-ChildItem "$here\test" -Filter *.java) {
    Compile "$here\test" "$out\test" (($jars + "$out\main") -join ';')
    & "$Jdk\bin\jar.exe" --create --file "$here\dist\test.jar" -C "$out\test" .
  }
} finally { Remove-Item $out -Recurse -Force }
"已生成 $dist"
