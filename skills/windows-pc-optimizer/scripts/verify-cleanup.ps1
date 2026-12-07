<#
.SYNOPSIS
    Read-only post-optimization verification script.
.DESCRIPTION
    Strictly read-only script for Phase 5 of the windows-pc-optimizer Agent Skill.
    Verifies disk free space, memory state, broken shortcuts count, Edge policy lockdown,
    Win11 24H2/25H2 UserChoiceLatest browser/PDF defaults, and optional protected paths.
#>
[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ProtectedPaths = @()
)

$ErrorActionPreference = 'SilentlyContinue'
$ProtectedPaths = @($ProtectedPaths | ForEach-Object { $_ -split '[,;]' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

Write-Output "============================================================"
Write-Output "  WINDOWS PC OPTIMIZER - PHASE 5: POST-CHANGE VERIFICATION"
Write-Output "  Mode: STRICTLY READ-ONLY"
Write-Output "============================================================"

Write-Output "`n=== 1. DISK SPACE ==="
Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" |
    Select-Object DeviceID, VolumeName,
        @{N='Size_GB';E={[math]::Round($_.Size / 1GB, 1)}},
        @{N='Free_GB';E={[math]::Round($_.FreeSpace / 1GB, 1)}},
        @{N='FreePct';E={[math]::Round(($_.FreeSpace / $_.Size) * 100, 1)}} |
    Format-Table -AutoSize

Write-Output "=== 2. MEMORY & COMPRESSION SNAPSHOT ==="
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$memComp = (Get-Process -Name 'Memory Compression' | Measure-Object WorkingSet64 -Sum).Sum
Write-Output ("Total RAM          : {0} GB" -f [math]::Round($cs.TotalPhysicalMemory / 1GB, 2))
Write-Output ("Free RAM           : {0} GB" -f [math]::Round($os.FreePhysicalMemory / 1MB, 2))
Write-Output ("Memory Compression : {0} MB" -f [math]::Round($memComp / 1MB, 1))
Write-Output ("Running msedge     : {0}" -f @(Get-Process -Name 'msedge').Count)

Write-Output "`n=== 3. BROKEN START MENU & DESKTOP SHORTCUTS (TARGET: 0) ==="
$wsh = New-Object -ComObject WScript.Shell
$scRoots = @(
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs",
    "$env:USERPROFILE\Desktop",
    "$env:PUBLIC\Desktop"
)
$broken = @()
foreach ($r in $scRoots) {
    if (-not (Test-Path -LiteralPath $r)) { continue }
    Get-ChildItem -LiteralPath $r -Recurse -File | Where-Object { $_.Extension -eq '.lnk' } | ForEach-Object {
        $sc = $wsh.CreateShortcut($_.FullName)
        if ($sc.TargetPath -and -not (Test-Path -LiteralPath $sc.TargetPath)) {
            $broken += [PSCustomObject]@{ Shortcut=$_.FullName; MissingTarget=$sc.TargetPath }
        }
    }
}
Write-Output ("Broken shortcuts count: {0}" -f @($broken).Count)
if (@($broken).Count -gt 0) { $broken | Format-Table -AutoSize -Wrap }

Write-Output "`n=== 4. HKCU STARTUP RUN ENTRIES ==="
$runProps = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$userRunItems = @()
if ($runProps) {
    $userRunItems = @($runProps.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' })
}
Write-Output ("HKCU Run entries count: {0}" -f $userRunItems.Count)
if ($userRunItems.Count -gt 0) {
    $userRunItems | Select-Object Name, Value | Format-Table -AutoSize -Wrap
}

Write-Output "=== 5. EDGE ENTERPRISE POLICY & DEFAULT BROWSER / PDF ==="
$edgePol = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
Write-Output ("Edge StartupBoostEnabled   : {0}" -f $edgePol.StartupBoostEnabled)
Write-Output ("Edge BackgroundModeEnabled : {0}" -f $edgePol.BackgroundModeEnabled)
Write-Output ("Edge HideFirstRunExperience: {0}" -f $edgePol.HideFirstRunExperience)

$pdfLatest   = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.pdf\UserChoiceLatest\ProgId').ProgId
$pdfLegacy   = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.pdf\UserChoice').ProgId
$httpsLatest = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId').ProgId
$httpsLegacy = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice').ProgId
Write-Output ("Default .pdf  (Effective)  : {0}" -f $(if ($pdfLatest) { "$pdfLatest (UserChoiceLatest)" } else { "$pdfLegacy (UserChoice)" }))
Write-Output ("Default https (Effective)  : {0}" -f $(if ($httpsLatest) { "$httpsLatest (UserChoiceLatest)" } else { "$httpsLegacy (UserChoice)" }))

Write-Output "`n=== 6. GPU DRIVER STATUS ==="
Get-CimInstance Win32_VideoController |
    Select-Object Name, DriverVersion,
        @{N='DriverDate';E={ if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { 'Unknown' } }} |
    Format-Table -AutoSize

if (@($ProtectedPaths).Count -gt 0) {
    Write-Output "=== 7. PROTECTED USER PATHS INTEGRITY ==="
    $ProtectedPaths | ForEach-Object {
        [PSCustomObject]@{ Path=$_; Intact=(Test-Path -LiteralPath $_) }
    } | Format-Table -AutoSize
}

Write-Output "=== VERIFICATION COMPLETE (NO CHANGES MADE) ==="
