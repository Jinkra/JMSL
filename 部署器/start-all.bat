@echo off
title JMSL（SLATT团队定制版）
rem 平时双击 JMSL.exe。它被杀毒软件拦下时，用这个打开也一样
cd /d "%~dp0"
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0deploy\launcher.ps1"
if errorlevel 1 pause
