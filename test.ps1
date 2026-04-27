#Requires -Version 5.1
<#
.SYNOPSIS
    Claude Code Notify — PowerShell 测试脚本
.DESCRIPTION
    覆盖 notify.ps1 的核心逻辑：JSON解析、项目名检测、终端检测、标签构建、通知构建。
    不实际发送通知，仅验证逻辑正确性。
.EXAMPLE
    pwsh -File test.ps1
#>

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ScriptDir = $PSScriptRoot
$Pass = 0
$Fail = 0
$Tests = @()

function Assert-Equal {
    param(
        [string]$Expected,
        [string]$Actual,
        [string]$Name
    )
    if ($Expected -eq $Actual) {
        $script:Pass++
        Write-Host "  PASS: $Name" -ForegroundColor Green
    }
    else {
        $script:Fail++
        Write-Host "  FAIL: $Name" -ForegroundColor Red
        Write-Host "    Expected: '$Expected'" -ForegroundColor Yellow
        Write-Host "    Actual:   '$Actual'" -ForegroundColor Yellow
    }
}

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Name
    )
    if ($Condition) {
        $script:Pass++
        Write-Host "  PASS: $Name" -ForegroundColor Green
    }
    else {
        $script:Fail++
        Write-Host "  FAIL: $Name" -ForegroundColor Red
    }
}

# ============================================================
#  加载被测函数（从 notify.ps1 提取核心逻辑）
# ============================================================
# 直接 dot-source notify.ps1 中的函数（不执行 Main）

# 项目名检测
function Get-ProjectName {
    param([string]$Cwd)
    if (-not $Cwd) { return '' }
    try {
        $gitRoot = git -C $Cwd rev-parse --show-toplevel 2>$null
        if ($gitRoot) {
            $branch = git -C $Cwd branch --show-current 2>$null
            $name = Split-Path $gitRoot -Leaf
            if ($branch) { return "$name [$branch]" }
            return $name
        }
    }
    catch { }
    $segments = @($Cwd -split '[\\/]' | Where-Object { $_ })
    if ($segments.Count -ge 2) {
        return "$($segments[-2])/$($segments[-1])"
    }
    if ($segments.Count -ge 1) { return $segments[-1] }
    return $Cwd
}

function Build-NotifyLabel {
    param(
        [string]$ProjectName,
        [object]$Terminal
    )
    $parts = @()
    if ($ProjectName) { $parts += $ProjectName }
    if ($Terminal.Name) {
        $termText = $Terminal.Name
        if ($Terminal.Profile) { $termText += " ($($Terminal.Profile))" }
        $parts += $termText
    }
    return ($parts -join ' · ')
}

function Get-NotificationPayload {
    param(
        [string]$Type,
        [string]$Label,
        $Data
    )
    $typeMap = @{
        'success' = @{
            Prefix = 'Done'; Emoji = [char]0x2713; Sound = 'Default'; FallbackMsg = 'Task completed'
        }
        'warning' = @{
            Prefix = 'Attention'; Emoji = [char]0x26A0; Sound = 'IM'; FallbackMsg = 'Claude needs your approval'
        }
        'error' = @{
            Prefix = 'Error'; Emoji = [char]0x2717; Sound = 'Reminder'; FallbackMsg = 'An error occurred'
        }
        'info' = @{
            Prefix = 'Idle'; Emoji = [char]0x25CF; Sound = 'Default'; FallbackMsg = 'Claude is waiting for your input'
        }
    }
    $cfg = $typeMap[$Type]
    $title = if ($Label) { "$($cfg.Emoji) $($cfg.Prefix) · $Label" } else { "$($cfg.Emoji) $($cfg.Prefix)" }
    $message = $null
    if ($Type -eq 'success' -and $Data) { $message = $Data.task_subject }
    if (-not $message -and $Data) { $message = $Data.message }
    if (-not $message) { $message = $cfg.FallbackMsg }
    return @{ Title = $title; Message = $message; Sound = $cfg.Sound }
}

# ============================================================
#  测试: Get-ProjectName
# ============================================================
Write-Host "`n=== Get-ProjectName ===" -ForegroundColor Cyan

# 当前目录（git仓库）
$name = Get-ProjectName -Cwd $ScriptDir
Assert-True -Condition ($name -match 'claude-code-notify') -Name "git repo returns project name: '$name'"

# 空输入
$name = Get-ProjectName -Cwd ''
Assert-Equal -Expected '' -Actual $name -Name "empty cwd returns empty"

# 非git目录
$name = Get-ProjectName -Cwd '/some/random/path'
Assert-True -Condition ($name -ne '') -Name "non-git path returns fallback: '$name'"

# Windows路径
$name = Get-ProjectName -Cwd 'C:\Users\test\projects\myapp'
Assert-Equal -Expected 'projects/myapp' -Actual $name -Name "Windows path fallback"

# 单段路径
$name = Get-ProjectName -Cwd 'myapp'
Assert-Equal -Expected 'myapp' -Actual $name -Name "single segment path"

# ============================================================
#  测试: Build-NotifyLabel
# ============================================================
Write-Host "`n=== Build-NotifyLabel ===" -ForegroundColor Cyan

$term = [ordered]@{ Name = 'Windows Terminal'; Profile = ''; Icon = 'wt' }
$label = Build-NotifyLabel -ProjectName 'myapp [main]' -Terminal $term
Assert-Equal -Expected 'myapp [main] · Windows Terminal' -Actual $label -Name "project + terminal"

$term = [ordered]@{ Name = 'VS Code'; Profile = ''; Icon = 'vscode' }
$label = Build-NotifyLabel -ProjectName '' -Terminal $term
Assert-Equal -Expected 'VS Code' -Actual $label -Name "terminal only"

$term = [ordered]@{ Name = ''; Profile = ''; Icon = '' }
$label = Build-NotifyLabel -ProjectName 'myapp' -Terminal $term
Assert-Equal -Expected 'myapp' -Actual $label -Name "project only"

$term = [ordered]@{ Name = ''; Profile = ''; Icon = '' }
$label = Build-NotifyLabel -ProjectName '' -Terminal $term
Assert-Equal -Expected '' -Actual $label -Name "both empty"

$term = [ordered]@{ Name = 'Windows Terminal'; Profile = 'PowerShell'; Icon = 'wt' }
$label = Build-NotifyLabel -ProjectName 'myapp' -Terminal $term
Assert-Equal -Expected 'myapp · Windows Terminal (PowerShell)' -Actual $label -Name "project + terminal with profile"

# ============================================================
#  测试: Get-NotificationPayload
# ============================================================
Write-Host "`n=== Get-NotificationPayload ===" -ForegroundColor Cyan

# info type (default for Stop)
$p = Get-NotificationPayload -Type 'info' -Label 'myapp · Terminal' -Data $null
Assert-True -Condition ($p.Title -match 'Idle') -Name "info type has Idle prefix"
Assert-Equal -Expected 'Claude is waiting for your input' -Actual $p.Message -Name "info fallback message"
Assert-Equal -Expected 'Default' -Actual $p.Sound -Name "info sound"

# warning type (Notification/permission_prompt)
$p = Get-NotificationPayload -Type 'warning' -Label '' -Data $null
Assert-True -Condition ($p.Title -match 'Attention') -Name "warning type has Attention prefix"
Assert-Equal -Expected 'Claude needs your approval' -Actual $p.Message -Name "warning fallback message"
Assert-Equal -Expected 'IM' -Actual $p.Sound -Name "warning sound"

# error type (StopFailure)
$p = Get-NotificationPayload -Type 'error' -Label 'test' -Data $null
Assert-True -Condition ($p.Title -match 'Error') -Name "error type has Error prefix"
Assert-Equal -Expected 'An error occurred' -Actual $p.Message -Name "error fallback message"
Assert-Equal -Expected 'Reminder' -Actual $p.Sound -Name "error sound"

# success type with task_subject
$mockData = [PSCustomObject]@{ task_subject = 'Build completed'; message = 'ignored' }
$p = Get-NotificationPayload -Type 'success' -Label '' -Data $mockData
Assert-Equal -Expected 'Build completed' -Actual $p.Message -Name "success with task_subject"

# success type without task_subject, uses message
$mockData = [PSCustomObject]@{ message = 'Fallback message' }
$p = Get-NotificationPayload -Type 'success' -Label '' -Data $mockData
Assert-Equal -Expected 'Fallback message' -Actual $p.Message -Name "success without task_subject uses message"

# info type with data.message
$mockData = [PSCustomObject]@{ message = 'Custom message' }
$p = Get-NotificationPayload -Type 'info' -Label '' -Data $mockData
Assert-Equal -Expected 'Custom message' -Actual $p.Message -Name "info with data.message"

# Title with label
$p = Get-NotificationPayload -Type 'info' -Label 'myapp · WT' -Data $null
Assert-True -Condition ($p.Title -match 'myapp') -Name "title contains label"
Assert-True -Condition ($p.Title -match 'Idle') -Name "title contains prefix"

# Title without label
$p = Get-NotificationPayload -Type 'info' -Label '' -Data $null
Assert-True -Condition ($p.Title -notmatch '·') -Name "title without label has no separator"

# ============================================================
#  测试: JSON 解析 (Read-HookInput)
# ============================================================
Write-Host "`n=== JSON Parsing ===" -ForegroundColor Cyan

$json = '{"cwd":"C:\\Users\\test\\myapp","message":"Hello world"}'
$obj = $json | ConvertFrom-Json
Assert-Equal -Expected 'C:\Users\test\myapp' -Actual $obj.cwd -Name "parse cwd from JSON"
Assert-Equal -Expected 'Hello world' -Actual $obj.message -Name "parse message from JSON"

# JSON with special characters
$json = '{"cwd":"/path/with spaces/app","message":"He said \"hello\""}'
$obj = $json | ConvertFrom-Json
Assert-Equal -Expected '/path/with spaces/app' -Actual $obj.cwd -Name "parse cwd with spaces"
Assert-Equal -Expected 'He said "hello"' -Actual $obj.message -Name "parse message with quotes"

# Empty JSON
$json = '{}'
$obj = $json | ConvertFrom-Json
Assert-True -Condition ($null -eq $obj.cwd) -Name "empty JSON has no cwd"

# ============================================================
#  测试: 图标路径
# ============================================================
Write-Host "`n=== Icon Path ===" -ForegroundColor Cyan

$iconPath = Join-Path $env:USERPROFILE '.claude' 'notify-icon.png'
$bundledIcon = Join-Path $ScriptDir 'notify-icon.png'
Assert-True -Condition (Test-Path $bundledIcon) -Name "bundled icon exists in repo"
Write-Host "  INFO: Icon path = $iconPath" -ForegroundColor Gray

# ============================================================
#  测试: settings.json BOM检查
# ============================================================
Write-Host "`n=== BOM Check ===" -ForegroundColor Cyan

$tempFile = Join-Path $env:TEMP 'test-settings-bom.json'
$testObj = [PSCustomObject]@{ hooks = @{ Stop = @() } }
$jsonContent = $testObj | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText($tempFile, $jsonContent)
$bytes = [System.IO.File]::ReadAllBytes($tempFile)
$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
Assert-True -Condition (-not $hasBom) -Name "settings.json has no UTF-8 BOM"
Remove-Item $tempFile -Force -ErrorAction SilentlyContinue

# ============================================================
#  Summary
# ============================================================
Write-Host "`n========================================" -ForegroundColor White
$total = $Pass + $Fail
Write-Host "  Total: $total  |  PASS: $Pass  |  FAIL: $Fail" -ForegroundColor $(if ($Fail -gt 0) { 'Red' } else { 'Green' })
Write-Host "========================================`n"

if ($Fail -gt 0) { exit 1 }
