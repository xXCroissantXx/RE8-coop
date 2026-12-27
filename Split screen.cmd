@echo off
rem Split screen.cmd: two players on one PC. Double-click it in the unzipped folder, after Install.cmd.
if not exist "%~dp0split-screen.ps1" goto unzip
start "" /min powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0split-screen.ps1" %*
exit /b 0
:unzip
echo.
echo   village-coop: unzip first.
echo   Right-click the village-coop zip ^> Extract All... ^> Extract. In the window that opens,
echo   open the village-coop folder and double-click Split screen.cmd there. (It doesn't work from inside the zip.)
echo.
pause
exit /b 1
