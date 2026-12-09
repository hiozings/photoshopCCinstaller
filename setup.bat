@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo %cmdcmdline% | find /i "/c" >nul
if %ERRORLEVEL% equ 0 (
    echo.
    pause
)
exit /b %EXIT_CODE%
