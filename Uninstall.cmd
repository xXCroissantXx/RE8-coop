@echo off
rem Uninstall.cmd: removes village-coop. Double-click it in the unzipped folder.
if not exist "%~dp0install-village-coop.ps1" goto unzip
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-village-coop.ps1" -Uninstall %*
exit /b %errorlevel%
:unzip
echo.
echo   village-coop: unzip first.
echo   Right-click the village-coop zip ^> Extract All... ^> Extract, then double-click Uninstall.cmd
echo   in the folder that opens.
echo.
pause
exit /b 1
