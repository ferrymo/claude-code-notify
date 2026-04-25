#Requires -Version 5.1
<#
.SYNOPSIS
    Claude Code Notify — Windows Installer
.DESCRIPTION
    Installs notification hooks into Claude Code settings.json.
    Checks/installs BurntToast, generates default icon, registers 3 hooks.
.PARAMETER Uninstall
    Remove notification hooks from settings.json
.EXAMPLE
    pwsh -File install.ps1
    pwsh -File install.ps1 -Uninstall
#>

[CmdletBinding()]
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$SettingsFile = Join-Path $env:USERPROFILE '.claude' 'settings.json'
$HooksDir    = Join-Path $env:USERPROFILE '.claude' 'hooks'
$IconPath    = Join-Path $env:USERPROFILE '.claude' 'notify-icon.png'
$NotifyPs1   = Join-Path $HooksDir 'notify.ps1'

# ============================================================
#  Helpers
# ============================================================
function Write-Step($msg) { Write-Host "  $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "  ✓ $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "  ⚠ $msg" -ForegroundColor Yellow }
function Write-Fail($msg) { Write-Host "  ✗ $msg" -ForegroundColor Red }

function Test-Pwsh7 {
    $v = $PSVersionTable.PSVersion
    if ($v.Major -ge 7) { return $true }
    Write-Warn "PowerShell 7+ recommended (current: $v). BurntToast requires PS7."
    return $false
}

function Install-BurntToastIfNeeded {
    if (Get-Module -ListAvailable -Name BurntToast) {
        Write-Ok "BurntToast already installed"
        return $true
    }
    Write-Step "Installing BurntToast module..."
    try {
        Install-Module -Name BurntToast -Force -Scope CurrentUser -ErrorAction Stop
        Write-Ok "BurntToast installed"
        return $true
    }
    catch {
        Write-Fail "Failed to install BurntToast: $_"
        Write-Warn "Run manually: Install-Module -Name BurntToast -Force -Scope CurrentUser"
        return $false
    }
}

function Get-HookCommand {
    param([string]$Type)
    return "pwsh -ExecutionPolicy Bypass -File `"$NotifyPs1`" -Type $Type"
}

function Read-Settings {
    if (Test-Path $SettingsFile) {
        return (Get-Content $SettingsFile -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    return [PSCustomObject]@{}
}

function Write-Settings($settings) {
    $dir = Split-Path $SettingsFile
    if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
    $settings | ConvertTo-Json -Depth 20 | Set-Content $SettingsFile -Encoding UTF8
}

# ============================================================
#  Hook Registration
# ============================================================
function Add-NotifyHook {
    param(
        [string]$EventName,
        [string]$Type,
        [string]$Matcher = $null
    )

    $settings = Read-Settings
    if ($null -eq $settings.hooks) {
        $settings | Add-Member -NotePropertyName hooks -NotePropertyValue @{} -Force
    }
    if ($null -eq $settings.hooks.$EventName) {
        $settings.hooks | Add-Member -NotePropertyName $EventName -NotePropertyValue @() -Force
    }

    $cmd = Get-HookCommand -Type $Type

    # Check if already registered
    $arr = @($settings.hooks.$EventName)
    foreach ($entry in $arr) {
        if ($null -eq $entry.hooks) { continue }
        foreach ($h in @($entry.hooks)) {
            if ($h.command -eq $cmd) {
                Write-Ok "$EventName hook ($Type) already registered"
                return
            }
        }
    }

    # Build new hook entry
    $hookDef = [ordered]@{ type = 'command'; command = $cmd }
    if ($Matcher) {
        $entry = [ordered]@{
            matcher = $Matcher
            hooks   = @($hookDef)
        }
    } else {
        $entry = [ordered]@{
            hooks = @($hookDef)
        }
    }

    # Add to array (PSCustomObject -> array manipulation)
    $arr += $entry
    $settings.hooks.$EventName = $arr
    Write-Settings $settings
    Write-Ok "$EventName hook ($Type) registered"
}

function Remove-NotifyHook {
    param([string]$EventName)

    $settings = Read-Settings
    if ($null -eq $settings.hooks -or $null -eq $settings.hooks.$EventName) { return }

    $notifyCmd = Join-Path $HooksDir 'notify.ps1'
    $filtered = @()
    foreach ($entry in @($settings.hooks.$EventName)) {
        if ($null -eq $entry.hooks) { continue }
        $keep = $false
        foreach ($h in @($entry.hooks)) {
            if ($h.command -like "*notify.ps1*") { $keep = $true; break }
        }
        if (-not $keep) { $filtered += $entry }
    }

    $settings.hooks.$EventName = $filtered
    Write-Settings $settings
    Write-Ok "$EventName hooks removed"
}

# ============================================================
#  Main
# ============================================================
if ($Uninstall) {
    Write-Host "`n  Uninstalling Claude Code Notify hooks...`n" -ForegroundColor Yellow
    Remove-NotifyHook 'Stop'
    Remove-NotifyHook 'Notification'
    Remove-NotifyHook 'StopFailure'
    Write-Ok "Done. Icon file preserved at: $IconPath"
    Write-Host ""
    return
}

Write-Host "`n  Claude Code Notify — Windows Installer`n" -ForegroundColor White

# 1. Check PowerShell version
Test-Pwsh7 | Out-Null

# 2. Ensure hooks directory
if (-not (Test-Path $HooksDir)) {
    New-Item -Path $HooksDir -ItemType Directory -Force | Out-Null
}

# 3. Check notify.ps1 exists
if (-not (Test-Path $NotifyPs1)) {
    Write-Fail "notify.ps1 not found at: $NotifyPs1"
    Write-Warn "Ensure notify.ps1 is in the hooks directory."
    return
}
Write-Ok "notify.ps1 found"

# 4. Install BurntToast
$btOk = Install-BurntToastIfNeeded

# 5. Generate icon
if (-not (Test-Path $IconPath)) {
    Write-Step "Generating default icon..."
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $size = 64
        $bmp = New-Object System.Drawing.Bitmap($size, $size)
        $gfx = [System.Drawing.Graphics]::FromImage($bmp)
        $gfx.SmoothingMode = 'AntiAlias'
        $gfx.TextRenderingHint = 'ClearTypeGridFit'
        $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, 45, 45))
        $gfx.FillEllipse($bgBrush, 0, 0, $size, $size)
        $font = New-Object System.Drawing.Font('Segoe UI', 34, 'Bold')
        $textBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(217, 168, 90))
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
        $rect = New-Object System.Drawing.RectangleF(0, 2, $size, $size)
        $gfx.DrawString('C', $font, $textBrush, $rect, $sf)
        $bmp.Save($IconPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $gfx.Dispose(); $bmp.Dispose(); $bgBrush.Dispose(); $font.Dispose(); $textBrush.Dispose()
        Write-Ok "Icon created: $IconPath"
    } catch {
        Write-Warn "Icon generation failed (non-critical): $_"
    }
} else {
    Write-Ok "Icon exists: $IconPath"
}

# 6. Register hooks
Write-Step "Registering hooks..."
Add-NotifyHook -EventName 'Stop'        -Type 'info'
Add-NotifyHook -EventName 'Notification' -Type 'warning' -Matcher 'permission_prompt'
Add-NotifyHook -EventName 'StopFailure'  -Type 'error'

# 7. Summary
Write-Host ""
Write-Host "  ┌──────────────────────────────────────────┐" -ForegroundColor White
Write-Host "  │  Installation complete!                   │" -ForegroundColor Green
Write-Host "  │                                           │" -ForegroundColor White
if ($btOk) {
    Write-Host "  │  BurntToast: OK                           │" -ForegroundColor Green
} else {
    Write-Host "  │  BurntToast: FAILED (install manually)    │" -ForegroundColor Red
}
Write-Host "  │  Icon: $IconPath" -ForegroundColor White
Write-Host "  │                                           │" -ForegroundColor White
Write-Host "  │  To customize avatar, replace:             │" -ForegroundColor White
Write-Host "  │    ~/.claude/notify-icon.png               │" -ForegroundColor Cyan
Write-Host "  │                                           │" -ForegroundColor White
Write-Host "  │  To uninstall:                             │" -ForegroundColor White
Write-Host "  │    pwsh -File install.ps1 -Uninstall       │" -ForegroundColor Cyan
Write-Host "  └──────────────────────────────────────────┘" -ForegroundColor White
Write-Host ""
