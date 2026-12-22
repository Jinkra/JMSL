@echo off
title SLATT团队MC服务器远程控制面板
cd /d "%~dp0"
call "%~dp0..\deploy\find-java.bat" || (pause & exit /b 1)

rem 崩溃后 10 秒自动重启；退出码 3 表示已经有一个在运行，直接关窗口
:loop
"%JAVA%" -Xms32m -Xmx192m -XX:+UseSerialGC -jar console.jar
if errorlevel 3 if not errorlevel 4 exit /b 0
echo.
choice /t 10 /d Y /m "面板已停止，10 秒后自动重启。按 N 退出，按 Y 立即重启"
if errorlevel 2 exit /b 0
goto loop
