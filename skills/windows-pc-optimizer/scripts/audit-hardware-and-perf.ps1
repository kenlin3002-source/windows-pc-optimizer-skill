<#
.SYNOPSIS
    Read-only Windows hardware, SMART health, thermal/clock, Defender security,
    memory, disk, driver, startup, and service diagnostic audit.
.DESCRIPTION
    Strictly read-only script for Phase 1 of the windows-pc-optimizer Agent Skill.
    Makes ZERO changes to files, registry keys, services, or processes.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

Write-Output "============================================================"
Write-Output "  WINDOWS PC OPTIMIZER - PHASE 1: HARDWARE & HEALTH AUDIT"
Write-Output "  Mode: STRICTLY READ-ONLY"
Write-Output "============================================================"

$os   = Get-CimInstance Win32_OperatingSystem
$cs   = Get-CimInstance Win32_ComputerSystem
$cpu  = @(Get-CimInstance Win32_Processor)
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
    Write-Output "[DIAGNOSTIC FLAG] Committed virtual memory exceeds physical RAM (active pagefile pressure; do NOT disable Memory Compression)."
}
if ($uptimeDays -ge 7) {
    Write-Output "[DIAGNOSTIC FLAG] Uptime >= 7 days: recommend a true Windows Restart (Fast Startup Shutdown preserves kernel state)."
}

Write-Output "`n=== 2. CPU & CLOCK THROTTLING CHECK ==="
$cpu | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, CurrentClockSpeed, MaxClockSpeed, LoadPercentage | Format-Table -AutoSize
foreach ($c in $cpu) {
    if ($c.MaxClockSpeed -gt 0 -and $c.CurrentClockSpeed -gt 0 -and ($c.CurrentClockSpeed / $c.MaxClockSpeed) -lt 0.35 -and $c.LoadPercentage -ge 40) {
        Write-Output ("[DIAGNOSTIC FLAG] Possible thermal/power throttling: CurrentClockSpeed ({0} MHz) << MaxClockSpeed ({1} MHz) under {2}% load." -f $c.CurrentClockSpeed, $c.MaxClockSpeed, $c.LoadPercentage)
    }
}

Write-Output "=== 3. RAM MODULES (CHECK SOLDERED / UPGRADEABILITY) ==="
$ram | Select-Object DeviceLocator, Manufacturer, PartNumber,
    @{N='GB';E={[math]::Round($_.Capacity / 1GB, 2)}},
    Speed, ConfiguredClockSpeed | Format-Table -AutoSize

Write-Output "=== 4. GPU & DRIVER AGE ==="
$gpu | Select-Object Name, DriverVersion,
    @{N='DriverDate';E={ if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { 'Unknown' } }},
    @{N='AgeYears';E={ if ($_.DriverDate) { [math]::Round(((Get-Date) - $_.DriverDate).TotalDays / 365.25, 1) } else { $null } }},
    PNPDeviceID | Format-Table -AutoSize

Write-Output "=== 5. PHYSICAL DISKS, SMART HEALTH & RELIABILITY COUNTERS ==="
$pDisks = @(Get-PhysicalDisk)
$pDisks | Select-Object FriendlyName, MediaType, BusType, HealthStatus,
    @{N='Size_GB';E={[math]::Round($_.Size / 1GB, 1)}} | Format-Table -AutoSize

$smartRows = @()
foreach ($d in $pDisks) {
    $rel = $d | Get-StorageReliabilityCounter
    if ($rel) {
        $smartRows += [PSCustomObject]@{
            Disk            = $d.FriendlyName
            Temp_C          = $rel.Temperature
            Wear_Pct        = $rel.Wear
            ReadErrUncorr   = $rel.ReadErrorsUncorrected
            WriteErrUncorr  = $rel.WriteErrorsUncorrected
            PowerOnHours    = $rel.PowerOnHours
        }
        if ($rel.Wear -ge 80 -or $rel.ReadErrorsUncorrected -gt 0 -or $rel.WriteErrorsUncorrected -gt 0) {
            Write-Output ("[CRITICAL HARDWARE FLAG] Disk '{0}' reports high wear ({1}%) or uncorrected errors! Back up data before optimizing." -f $d.FriendlyName, $rel.Wear)
        }
        if ($rel.Temperature -ge 65) {
            Write-Output ("[DIAGNOSTIC FLAG] Disk '{0}' temperature is elevated ({1} C). Check ventilation." -f $d.FriendlyName, $rel.Temperature)
        }
    }
}
if ($smartRows.Count -gt 0) {
    $smartRows | Format-Table -AutoSize
} else {
    Write-Output "[DIAGNOSTIC NOTE] SMART Reliability Status: Unavailable / Unknown (NOT verified healthy - requires elevated PowerShell or non-RAID storage driver to read wear/temperature counters)."
}

Write-Output "`n=== 6. WINDOWS DEFENDER / SECURITY HEALTH ==="
$mp = Get-MpComputerStatus
if ($mp) {
    [PSCustomObject]@{
        AntivirusEnabled          = $mp.AntivirusEnabled
        RealTimeProtectionEnabled = $mp.RealTimeProtectionEnabled
        SignatureAge_Days         = $mp.AntivirusSignatureAge
        QuickScanAge_Days         = $mp.QuickScanAge
        FullScanAge_Days          = $mp.FullScanAge
    } | Format-Table -AutoSize
    if (-not $mp.RealTimeProtectionEnabled) {
        Write-Output "[SECURITY FLAG] Windows Defender Real-Time Protection is OFF (verify whether an intentional third-party AV is active)."
    }
    if ($mp.AntivirusSignatureAge -gt 7) {
        Write-Output ("[SECURITY FLAG] Antivirus signatures are {0} days old; update and scan before attributing lag solely to bloatware." -f $mp.AntivirusSignatureAge)
    }
} else {
    Write-Output "(Get-MpComputerStatus unavailable; check Windows Security manually if malware is suspected.)"
}

Write-Output "=== 7. VOLUMES & PARTITION BALANCE ==="
$vols | Select-Object DeviceID, VolumeName, FileSystem,
    @{N='Size_GB';E={[math]::Round($_.Size / 1GB, 1)}},
    @{N='Free_GB';E={[math]::Round($_.FreeSpace / 1GB, 1)}},
    @{N='FreePct';E={[math]::Round(($_.FreeSpace / $_.Size) * 100, 1)}} | Format-Table -AutoSize

Write-Output "=== 8. PAGEFILE USAGE ==="
$pf | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage | Format-Table -AutoSize

Write-Output "=== 9. ACTIVE POWER SCHEME ==="
powercfg /getactivescheme
powercfg /list

Write-Output "`n=== 10. TOP 15 PROCESSES BY RAM (MB) ==="
Get-Process | Group-Object ProcessName | ForEach-Object {
    [PSCustomObject]@{
        Name   = $_.Name
        Count  = $_.Count
        RAM_MB = [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 1)
    }
} | Sort-Object RAM_MB -Descending | Select-Object -First 15 | Format-Table -AutoSize

Write-Output "=== 11. STARTUP ENTRIES (HKCU & HKLM RUN) ==="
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

Write-Output "=== 12. RUNNING NON-SYSTEM32 SERVICES ==="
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
