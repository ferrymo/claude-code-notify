@echo off
REM setup.cmd — Pre-install dependencies on Windows (called at SessionStart)
pwsh -ExecutionPolicy Bypass -File "%~dp0setup.ps1"
