#Requires -Version 5.1
<#
.SYNOPSIS
    Pre-install setup for claude-code-notify (called at SessionStart)
.DESCRIPTION
    Silently installs BurntToast and generates default icon.
    Ensures the first real notification fires instantly.
#>

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$IconDir  = Join-Path $env:USERPROFILE '.claude'
$IconPath = Join-Path $IconDir 'notify-icon.png'
$PluginIcon = Join-Path "$PSScriptRoot" 'notify-icon.png'

# --- BurntToast ---
if (-not (Get-Module -ListAvailable -Name BurntToast)) {
    Install-Module -Name BurntToast -Force -Scope CurrentUser
}

# --- Copy bundled icon ---
if (-not (Test-Path $IconPath) -and (Test-Path $PluginIcon)) {
    Copy-Item -Path $PluginIcon -Destination $IconPath -Force
}
