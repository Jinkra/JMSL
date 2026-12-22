@echo off
title SLATT团队服务器部署器
rem 双击打开部署器。子服放在 servers\<名字>\ 下，大厅的文件夹叫 lobby。
cd /d "%~dp0"
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0deploy\launcher.ps1"
if errorlevel 1 pause
