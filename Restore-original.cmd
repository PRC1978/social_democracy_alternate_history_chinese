@echo off
setlocal
if "%~1"=="" (
    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0update.ps1" -Restore
) else (
    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0update.ps1" -Restore -GameDir "%~1"
)
set "patchExit=%errorlevel%"
pause
exit /b %patchExit%
