@echo off
rem 找 Java 25+，结果放在 JAVA 变量里。被 run.bat 调用，不要直接运行。
rem 想指定 Java 就在这里写死，例如： set "JAVA=D:\jdk-25\bin\java.exe"
if defined JAVA if exist "%JAVA%" exit /b 0
set "JAVA="
for /d %%D in ("C:\Program Files\Eclipse Adoptium\jdk-25*" "C:\Program Files\Java\jdk-25*" "C:\Program Files\Eclipse Adoptium\jdk-26*" "C:\Program Files\Java\jdk-26*") do (
    if not defined JAVA if exist "%%~D\bin\java.exe" set "JAVA=%%~D\bin\java.exe"
)
if not defined JAVA if defined JAVA_HOME call :check "%JAVA_HOME%\bin\java.exe"
if not defined JAVA for /f "delims=" %%J in ('where java 2^>nul') do if not defined JAVA call :check "%%J"
if not defined JAVA (
    echo [ERROR] Java 25+ not found. Open start-all.bat to install it, or edit deploy\find-java.bat
    exit /b 1
)
exit /b 0

:check
rem 新版 Velocity 要 Java 25，只接受 25 及以上（PATH 里常有 Java 8，不能用）
if not exist "%~1" exit /b 0
"%~1" -version 2>&1 | findstr /r /c:"version \"2[5-9]" /c:"version \"[3-9][0-9]" >nul && set "JAVA=%~1"
exit /b 0
