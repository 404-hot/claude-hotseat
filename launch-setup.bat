@echo off
REM claude-hotseat setup launcher
REM Double-click this file to run setup without changing your PowerShell execution policy.

echo.
echo  claude-hotseat setup
echo  ====================
echo.

powershell.exe -ExecutionPolicy Bypass -NoProfile -File "%~dp0setup.ps1" %*

echo.
pause
