@echo off
title GravelStats - Local Website
cd /d "%~dp0"
echo.
echo  Website chal rahi hai:  http://localhost:8080/
echo  Band karne ke liye ye window close karein.
echo.
start "" "http://localhost:8080/"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1" -Port 8080
pause
