@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-village-coop.ps1" -Uninstall %*
