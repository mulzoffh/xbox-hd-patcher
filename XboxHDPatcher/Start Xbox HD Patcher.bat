@echo off
rem Starts the Xbox HD Patcher window.
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0XboxHDPatcher.ps1"
if errorlevel 1 pause
