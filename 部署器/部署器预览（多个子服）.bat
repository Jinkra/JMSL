@echo off
rem 部署器预览（多个子服）：全部是示例数据，不连接也不影响任何服务器
cd /d "%~dp0"
start "" powershell -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0launcher.ps1" -Demo -Scene multi
