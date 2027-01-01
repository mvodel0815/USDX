@echo off
rem Erlaubt Telefonen im eigenen Netz die Verbindung zu HandyMikro. Nur Netzwerkprofil "Privat", nur eigenes Teilnetz.
setlocal
set "PROG=%~dp0plugins\handymikro\handymikro.exe"
if not exist "%PROG%" (
  echo handymikro.exe nicht gefunden. Diese Datei gehoert in den UltraStar-Ordner.
  pause
  exit /b 1
)
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
netsh advfirewall firewall delete rule name="HandyMikro (UltraStar)" >nul 2>&1
netsh advfirewall firewall add rule name="HandyMikro (UltraStar)" dir=in action=allow program="%PROG%" profile=private remoteip=localsubnet enable=yes
if errorlevel 1 (echo Regel konnte nicht angelegt werden.) else (echo Fertig. Das WLAN muss in Windows als privates Netzwerk eingestellt sein.)
pause
