@echo off
setlocal
set "PSBIN=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PSBIN%" set "PSBIN=powershell.exe"
"%PSBIN%" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0hook.ps1" %*
