@echo off
setlocal
fltmc >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
set "PCI=%~dp0PCInspector_Modern.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -STA -File "%PCI%"
if errorlevel 1 pause
endlocal
