<#
.SYNOPSIS
    Read-only Windows hardware, memory, disk, driver, startup, and service diagnostic audit.
.DESCRIPTION
    Strictly read-only script for Phase 1 of the windows-pc-optimizer Agent Skill.
    Makes ZERO changes to files, registry keys, services, or processes.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

Write-Output "============================================================"
Write-Output "  WINDOWS PC OPTIMIZER - PHASE 1: HARDWARE & PERF AUDIT"
Write-Output "  Mode: STRICTLY READ-ONLY"
Write-Output "============================================================"

$os   = Get-CimInstance Win32_OperatingSystem
$cs   = Get-CimInstance Win32_ComputerSystem
$cpu  = Get-CimInstance Win32_Processor
$ram  = @(Get-CimInstance Win32_PhysicalMemory)
$gpu  = @(Get-CimInstance Win32_VideoController)
$vols = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")
$pf   = @(Get-CimInstance Win32_PageFileUsage)

$totalRamGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
$freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
$totalVirt  = [math]::Round($os.TotalVirtualMemorySize / 1MB, 2)
$freeVirt   = [math]::Round($os.FreeVirtualMemory / 1MB, 2)
$usedVirt   = [math]::Round($totalVirt - $freeVirt, 2)
$uptimeDays = if ($os.LastBootUpTime) { [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 2) } else { 0 }

Write-Output "`n=== 1. SYSTEM & MEMORY SUMMARY ==="
Write-Output ("Model            : {0} {1}" -f $cs.Manufacturer, $cs.Model)
Write-Output ("OS               : {0} {1} (Build {2})" -f $os.Caption, $os.Version, $os.BuildNumber)
Write-Output ("Uptime (Days)    : {0}" -f $uptimeDays)
Write-Output ("Physical RAM     : {0} GB total | {1} GB free" -f $totalRamGB, $freeRamGB)
Write-Output ("Virtual Commit   : {0} GB used / {1} GB total" -f $usedVirt, $totalVirt)
if ($totalRamGB -le 8.5) {
    Write-Output "[DIAGNOSTIC FLAG] <= 8 GB RAM detected: memory pressure & swap hygiene is likely primary bottleneck."
}
if ($usedVirt -gt $totalRamGB) {
    Write-Output "[DIAGNOSTIC FLAG] Committed virtual memory exceeds physical RAM (active pagefile pressure)."
}
if ($uptimeDays -ge 7) {
    Write-Output "[DIAGNOSTIC FLAG] Uptime >= 7 days: recommend a true Windows Restart (not Fast Startup Shutdown)."
}

Write-Output "`n=== 2. CPU ==="
$cpu | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed, LoadPercentage | Format-Table -AutoSize

Write-Output "=== 3. RAM MODULES (CHECK SOLDERED / UPGRADEABILITY) ==="
$ram | Select-Object DeviceLocator, Manufacturer, PartNumber,
    @{N='GB';E={[math]::Round($_.Capacity / 1GB, 2)}},
    Speed, ConfiguredClockSpeed | Format-Table -AutoSize

Write-Output "=== 4. GPU & DRIVER AGE ==="
$gpu | Select-Object Name, DriverVersion,
    @{N='DriverDate';E={ if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { 'Unknown' } }},
    @{N='AgeYears';E={ if ($_.DriverDate) { [math]::Round(((Get-Date) - $_.DriverDate).TotalDays / 365.25, 1) } else { $null } }},
    PNPDeviceID | Format-Table -AutoSize

Write-Output "=== 5. PHYSICAL DISKS & HEALTH ==="
Get-PhysicalDisk | Select-Object FriendlyName, MediaType, BusType, HealthStatus,
    @{N='Size_GB';E={[math]::Round($_.Size / 1GB, 1)}} | Format-Table -AutoSize

Write-Output "=== 6. VOLUMES & PARTITION BALANCE ==="
$vols | Select-Object DeviceID, VolumeName, FileSystem,
    @{N='Size_GB';E={[math]::Round($_.Size / 1GB, 1)}},
    @{N='Free_GB';E={[math]::Round($_.FreeSpace / 1GB, 1)}},
    @{N='FreePct';E={[math]::Round(($_.FreeSpace / $_.Size) * 100, 1)}} | Format-Table -AutoSize

Write-Output "=== 7. PAGEFILE USAGE ==="
$pf | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage | Format-Table -AutoSize

Write-Output "=== 8. ACTIVE POWER SCHEME ==="
powercfg /getactivescheme
powercfg /list

Write-Output "`n=== 9. TOP 15 PROCESSES BY RAM (MB) ==="
Get-Process | Group-Object ProcessName | ForEach-Object {
    [PSCustomObject]@{
        Name   = $_.Name
        Count  = $_.Count
        RAM_MB = [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 1)
    }
} | Sort-Object RAM_MB -Descending | Select-Object -First 15 | Format-Table -AutoSize

Write-Output "=== 10. STARTUP ENTRIES (HKCU & HKLM RUN) ==="
Write-Output "-- HKCU Run --"
$hkcuRun = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if ($hkcuRun) {
    $hkcuRun.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } |
        Select-Object Name, Value | Format-Table -AutoSize -Wrap
}
Write-Output "-- HKLM Run --"
$hklmRun = Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
if ($hklmRun) {
    $hklmRun.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } |
        Select-Object Name, Value | Format-Table -AutoSize -Wrap
}

Write-Output "=== 11. RUNNING NON-SYSTEM32 SERVICES ==="
Get-CimInstance Win32_Service -Filter "State='Running'" |
    Where-Object {
        $_.PathName -and
        $_.PathName -notmatch 'C:\\Windows\\system32\\' -and
        $_.PathName -notmatch 'C:\\Windows\\SystemApps'
    } |
    Select-Object Name, DisplayName, StartMode, PathName |
    Sort-Object Name |
    Format-Table -AutoSize -Wrap

Write-Output "=== AUDIT COMPLETE (NO CHANGES MADE) ==="
