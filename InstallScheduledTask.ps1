<#
.SYNOPSIS
    Registers and starts the ExplorerParentRenamer Windows Scheduled Task.
.DESCRIPTION
    Creates a background Scheduled Task for the current user that launches
    ExplorerParentRenamer.ps1 hidden at login and restarts automatically on failure.
#>

$ErrorActionPreference = "Stop"

$TaskName = "ExplorerParentRenamer"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptPath = Join-Path $ScriptDir "ExplorerParentRenamer.ps1"

if (-not (Test-Path -LiteralPath $ScriptPath)) {
    Write-Error "Could not find ExplorerParentRenamer.ps1 in $ScriptDir"
    exit 1
}

Write-Host "Registering Scheduled Task '$TaskName'..." -ForegroundColor Cyan

$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`""

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Days 0) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description "Event-driven File Explorer title renamer (Sub-folder (Parent) with custom aliases)." `
    -Force | Out-Null

Start-ScheduledTask -TaskName $TaskName

Write-Host "Success! '$TaskName' is registered and running in the background." -ForegroundColor Green
Write-Host "Script location: $ScriptPath" -ForegroundColor Gray
