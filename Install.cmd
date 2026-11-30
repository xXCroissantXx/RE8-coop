@echo off
rem Install.cmd: installs or updates village-coop. Double-click it in the unzipped folder.
if not exist "%~dp0install-village-coop.ps1" goto unzip
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-village-coop.ps1" %*
exit /b %errorlevel%
:unzip
echo.
echo   village-coop: unzip first.
echo   Right-click the village-coop zip ^> Extract All... ^> Extract. In the window that opens,
echo   open the village-coop folder and double-click Install.cmd there. (It doesn't work from inside the zip.)
echo.
pause
exit /b 1
