@echo off
REM run-hook.cmd — Windows hook launcher for claude-code-notify
REM Usage: run-hook.cmd <info|warning|error>
pwsh -ExecutionPolicy Bypass -File "%~dp0notify.ps1" -Type "%~1"
