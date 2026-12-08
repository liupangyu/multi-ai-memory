@echo off
rem Double-click to sync the memory repo (pull, scan, commit, push).
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync.ps1" %*
echo.
pause
