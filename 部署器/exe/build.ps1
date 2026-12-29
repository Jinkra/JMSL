# 编译 JMSL.exe。版本号取自 update.ps1，图标是 JMSL.ico（由 partner.py 生成）
$ErrorActionPreference = 'Stop'
$csc = "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe"; if (-not (Test-Path $csc)) { throw '找不到 .NET Framework 自带的 csc.exe' }
if ([IO.File]::ReadAllText("$PSScriptRoot\..\update.ps1") -notmatch "(?m)^\`$Version = '([\d.]+)'") { throw 'update.ps1 里没有版本号' }
$tmp = Join-Path $env:TEMP "jmsl-exe-$PID.cs"
[IO.File]::WriteAllText($tmp, [IO.File]::ReadAllText("$PSScriptRoot\JMSL.cs").Replace('AssemblyVersion("0.0.0.0")', "AssemblyVersion(`"$($Matches[1]).0`")"), (New-Object Text.UTF8Encoding $true))
try {
    $said = & $csc /nologo /target:winexe /platform:anycpu /optimize+ /utf8output "/win32icon:$PSScriptRoot\JMSL.ico" "/reference:$([PSObject].Assembly.Location)" /reference:System.Windows.Forms.dll "/out:$PSScriptRoot\JMSL.exe" $tmp 2>&1
    if ($LASTEXITCODE) { throw "JMSL.exe 编译失败：$($said -join "`n")" }
} finally { Remove-Item $tmp }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$jar = "$PSScriptRoot\jmsl-exe.jar"; Remove-Item $jar -ErrorAction SilentlyContinue
$z = [IO.Compression.ZipFile]::Open($jar, 'Create'); try { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, "$PSScriptRoot\JMSL.exe", 'JMSL.exe') } finally { $z.Dispose() }
"已生成 JMSL.exe $($Matches[1])"
