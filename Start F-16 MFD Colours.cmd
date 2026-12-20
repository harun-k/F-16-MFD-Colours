@echo off
rem Starts the F-16 MFD Colours app. Keep this file next to the app folder.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app\server.ps1"
