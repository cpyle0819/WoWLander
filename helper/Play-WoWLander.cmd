@echo off
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0Sync-WoWLander.ps1" -Launch %*
if errorlevel 1 pause
