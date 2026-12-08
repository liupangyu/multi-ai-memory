@echo off
rem Double-click: create your multi-AI memory repo step by step.
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0init.ps1" %*
echo.
pause
