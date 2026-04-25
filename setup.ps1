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

# --- BurntToast ---
if (-not (Get-Module -ListAvailable -Name BurntToast)) {
    Install-Module -Name BurntToast -Force -Scope CurrentUser
}

# --- Icon ---
if (-not (Test-Path $IconPath)) {
    try {
        Add-Type -AssemblyName System.Drawing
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
    } catch { }
}
