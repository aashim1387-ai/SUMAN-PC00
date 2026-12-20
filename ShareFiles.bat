@echo off
setlocal
title SUMAN's PC Server
cd /d "%~dp0"

net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Requesting administrator privileges...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)

netsh advfirewall firewall show rule name="SUMANS PC 8085" >nul 2>&1
if errorlevel 1 (
  echo Adding Windows Firewall rule for TCP 8085...
  netsh advfirewall firewall add rule name="SUMANS PC 8085" dir=in action=allow protocol=TCP localport=8085 profile=private,domain
)

echo Starting SUMAN's PC file server...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
if errorlevel 1 (
  echo.
  echo The server stopped with an error. Read the message above.
  pause
)
