@echo off
REM TapeOS - Lanzador del instalador grafico con elevacion automatica de permisos
cd /d "%~dp0"
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell.exe -NoProfile -Command "Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','\"%~dp0TapeOS-Installer.ps1\"' -Verb RunAs"
) else (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0TapeOS-Installer.ps1"
)
if %errorlevel% neq 0 (
  echo.
  echo TapeOS no pudo iniciarse. Abre una consola como administrador y ejecuta TapeOS-CLI.ps1
  pause
)
