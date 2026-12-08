<#
.SYNOPSIS
    Strictly read-only Windows 11 hardware, RAM/compression, GPU, SSD/SMART,
    Defender, volume, and power-scheme telemetry collector (JSON output).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$now = Get-Date

# 1. OS & Computer System
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$uptimeDays = if ($os -and $os.LastBootUpTime) {
    [math]::Round(($now - $os.LastBootUpTime).TotalDays, 2)
} else { $null }

# 2. CPU
$cpuList = @()
foreach ($c in @(Get-CimInstance Win32_Processor)) {
    $curMhz = if ($null -ne $c.CurrentClockSpeed) { [int]$c.CurrentClockSpeed } else { 0 }
    $maxMhz = if ($null -ne $c.MaxClockSpeed) { [int]$c.MaxClockSpeed } else { 0 }
    $loadPct = if ($null -ne $c.LoadPercentage) { [int]$c.LoadPercentage } else { $null }
    $ratio = if ($maxMhz -gt 0 -and $curMhz -gt 0) { [math]::Round($curMhz / $maxMhz, 3) } else { $null }
    $throttled = ($null -ne $ratio -and $ratio -lt 0.35 -and $null -ne $loadPct -and $loadPct -ge 40)
    $cpuList += [ordered]@{
        name               = [string]$c.Name
        cores              = [int]$c.NumberOfCores
        logicalProcessors  = [int]$c.NumberOfLogicalProcessors
        currentClockMHz    = $curMhz
        maxClockMHz        = $maxMhz
        clockRatio         = $ratio
        loadPct            = $loadPct
        throttlingSuspected = [bool]$throttled
    }
}

# 3. RAM, Modules (Soldered detection), Memory Compression, Pagefile
$totalRamBytes = if ($cs -and $cs.TotalPhysicalMemory) { [int64]$cs.TotalPhysicalMemory } else { 0 }
$totalRamGB = [math]::Round($totalRamBytes / 1GB, 2)
$freeRamGB = if ($os -and $null -ne $os.FreePhysicalMemory) { [math]::Round(([double]$os.FreePhysicalMemory) / 1MB, 2) } else { 0.0 }
$usedRamGB = [math]::Round([math]::Max(0.0, $totalRamGB - $freeRamGB), 2)
$ramUsedPct = if ($totalRamGB -gt 0) { [math]::Round(($usedRamGB / $totalRamGB) * 100.0, 1) } else { 0.0 }

$totalVirtGB = if ($os -and $null -ne $os.TotalVirtualMemorySize) { [math]::Round(([double]$os.TotalVirtualMemorySize) / 1MB, 2) } else { 0.0 }
$freeVirtGB = if ($os -and $null -ne $os.FreeVirtualMemory) { [math]::Round(([double]$os.FreeVirtualMemory) / 1MB, 2) } else { 0.0 }
$usedVirtGB = [math]::Round([math]::Max(0.0, $totalVirtGB - $freeVirtGB), 2)

$memPerf = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
$commitPct = if ($memPerf -and $null -ne $memPerf.PercentCommittedBytesInUse) {
    [int]$memPerf.PercentCommittedBytesInUse
} elseif ($totalVirtGB -gt 0) {
    [math]::Round(($usedVirtGB / $totalVirtGB) * 100.0, 1)
} else { $null }

$mcProc = Get-Process -Name 'Memory Compression' -ErrorAction SilentlyContinue | Select-Object -First 1
$memCompMB = if ($mcProc) { [math]::Round($mcProc.WorkingSet64 / 1MB, 1) } else { 0.0 }

$pagefiles = @()
foreach ($pf in @(Get-CimInstance Win32_PageFileUsage)) {
    $alloc = if ($null -ne $pf.AllocatedBaseSize) { [int]$pf.AllocatedBaseSize } else { 0 }
    $cur = if ($null -ne $pf.CurrentUsage) { [int]$pf.CurrentUsage } else { 0 }
    $peak = if ($null -ne $pf.PeakUsage) { [int]$pf.PeakUsage } else { 0 }
    $pagefiles += [ordered]@{
        name        = [string]$pf.Name
        allocatedMB = $alloc
        currentMB   = $cur
        peakMB      = $peak
        usagePct    = if ($alloc -gt 0) { [math]::Round(($cur / $alloc) * 100.0, 1) } else { 0.0 }
    }
}

$memArrays = @(Get-CimInstance Win32_PhysicalMemoryArray)
$totalSlots = 0
foreach ($a in $memArrays) {
    if ($a.MemoryDevices) { $totalSlots += [int]$a.MemoryDevices }
}

$formFactorMap = @{
    0  = 'Unknown'
    8  = 'DIMM'
    12 = 'SODIMM'
    13 = 'SRIMM'
    15 = 'FB-DIMM'
    20 = 'RowOfChips'
}
$smbiosTypeMap = @{
    24 = 'DDR3'
    26 = 'DDR4'
    27 = 'LPDDR'
    28 = 'LPDDR2'
    29 = 'LPDDR3'
    30 = 'LPDDR4'
    34 = 'DDR5'
    35 = 'LPDDR5'
}

$ramModules = @()
$solderedSignals = 0
$socketSignals = 0
foreach ($m in @(Get-CimInstance Win32_PhysicalMemory)) {
    $ff = if ($null -ne $m.FormFactor) { [int]$m.FormFactor } else { 0 }
    $smt = if ($null -ne $m.SMBIOSMemoryType) { [int]$m.SMBIOSMemoryType } else { 0 }
    $loc = ([string]$m.DeviceLocator).Trim()
    $capGB = if ($m.Capacity) { [math]::Round(([double]$m.Capacity) / 1GB, 2) } else { 0.0 }
    $speed = if ($m.ConfiguredClockSpeed) { [int]$m.ConfiguredClockSpeed } elseif ($m.Speed) { [int]$m.Speed } else { 0 }
    $ffLabel = if ($formFactorMap.ContainsKey($ff)) { $formFactorMap[$ff] } else { "Code-$ff" }
    $typeLabel = if ($smbiosTypeMap.ContainsKey($smt)) { $smbiosTypeMap[$smt] } else { '' }

    $isSolderedMod = $false
    if ($ff -eq 20 -or $smt -in @(27, 28, 29, 30, 35) -or $loc -match '(?i)onboard|soldered|integrated|controller\d+-channel') {
        $isSolderedMod = $true
        $solderedSignals++
    } elseif ($ff -in @(8, 12)) {
        $socketSignals++
    } elseif ($ff -eq 0 -and $capGB -le 2.0 -and $speed -in @(3733, 4266, 4267, 5500, 6400, 7467, 7500)) {
        $isSolderedMod = $true
        $solderedSignals++
    }

    $ramModules += [ordered]@{
        deviceLocator = $loc
        manufacturer  = ([string]$m.Manufacturer).Trim()
        partNumber    = ([string]$m.PartNumber).Trim()
        capacityGB    = $capGB
        speedMHz      = $speed
        formFactor    = $ffLabel
        memoryType    = $typeLabel
        isSoldered    = $isSolderedMod
    }
}

$solderedStatus = 'unknown'
if ($solderedSignals -gt 0 -and $socketSignals -eq 0) {
    $solderedStatus = 'soldered'
} elseif ($solderedSignals -gt 0 -and $socketSignals -gt 0) {
    $solderedStatus = 'hybrid'
} elseif ($socketSignals -gt 0) {
    $solderedStatus = 'upgradeable'
}

# 4. GPU & Driver Age
$gpus = @()
foreach ($g in @(Get-CimInstance Win32_VideoController)) {
    $drvDate = $null
    $ageDays = $null
    $ageYears = $null
    if ($g.DriverDate) {
        try {
            $dt = [datetime]$g.DriverDate
            $drvDate = $dt.ToString('yyyy-MM-dd')
            $ageDays = [int][math]::Floor(($now - $dt).TotalDays)
            $ageYears = [math]::Round($ageDays / 365.25, 1)
        } catch {}
    }
    $gpus += [ordered]@{
        name          = ([string]$g.Name).Trim()
        driverVersion = ([string]$g.DriverVersion).Trim()
        driverDate    = $drvDate
        ageDays       = $ageDays
        ageYears      = $ageYears
        status        = ([string]$g.Status).Trim()
        pnpDeviceId   = ([string]$g.PNPDeviceID).Trim()
    }
}

# 5. Volumes (Fixed Drives)
$volumes = @()
foreach ($v in @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")) {
    $sizeGB = if ($v.Size) { [math]::Round(([double]$v.Size) / 1GB, 1) } else { 0.0 }
    $freeGB = if ($null -ne $v.FreeSpace) { [math]::Round(([double]$v.FreeSpace) / 1GB, 1) } else { 0.0 }
    $usedGB = [math]::Round([math]::Max(0.0, $sizeGB - $freeGB), 1)
    $freePct = if ($sizeGB -gt 0) { [math]::Round(($freeGB / $sizeGB) * 100.0, 1) } else { 0.0 }
    $usedPct = [math]::Round(100.0 - $freePct, 1)
    $volumes += [ordered]@{
        deviceId   = [string]$v.DeviceID
        volumeName = ([string]$v.VolumeName).Trim()
        fileSystem = ([string]$v.FileSystem).Trim()
        sizeGB     = $sizeGB
        usedGB     = $usedGB
        freeGB     = $freeGB
        usedPct    = $usedPct
        freePct    = $freePct
    }
}

# 6. Physical Disks & SMART Reliability (NEVER falsely report healthy when unreadable)
$physicalDisks = @()
foreach ($d in @(Get-PhysicalDisk)) {
    $rel = $null
    try { $rel = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue } catch {}

    $tempC = $null
    $wearPct = $null
    $readErr = $null
    $writeErr = $null
    $powerHours = $null

    if ($rel) {
        if ($null -ne $rel.Temperature -and $rel.Temperature -ne 0) { $tempC = [int]$rel.Temperature }
        if ($null -ne $rel.Wear) { $wearPct = [int]$rel.Wear }
        if ($null -ne $rel.ReadErrorsUncorrected) { $readErr = [int64]$rel.ReadErrorsUncorrected }
        if ($null -ne $rel.WriteErrorsUncorrected) { $writeErr = [int64]$rel.WriteErrorsUncorrected }
        if ($null -ne $rel.PowerOnHours -and $rel.PowerOnHours -ne 0) { $powerHours = [int64]$rel.PowerOnHours }
    }

    $hasSmartTelemetry = ($null -ne $wearPct -or $null -ne $tempC -or $null -ne $readErr -or $null -ne $writeErr)
    $smartStatus = 'unknown'
    $smartReason = 'counters_unavailable'
    if ($hasSmartTelemetry) {
        if (($null -ne $wearPct -and $wearPct -ge 80) -or ($null -ne $readErr -and $readErr -gt 0) -or ($null -ne $writeErr -and $writeErr -gt 0)) {
            $smartStatus = 'critical'
            $smartReason = 'wear_or_errors'
        } elseif ($null -ne $tempC -and $tempC -ge 65) {
            $smartStatus = 'warning'
            $smartReason = 'high_temp'
        } else {
            $smartStatus = 'healthy'
            $smartReason = 'verified'
        }
    } else {
        if ([string]$d.BusType -eq 'RAID') {
            $smartReason = 'raid_or_vmd_driver'
        }
    }

    $physicalDisks += [ordered]@{
        friendlyName          = ([string]$d.FriendlyName).Trim()
        mediaType             = ([string]$d.MediaType).Trim()
        busType               = ([string]$d.BusType).Trim()
        osHealthStatus        = ([string]$d.HealthStatus).Trim()
        sizeGB                = if ($d.Size) { [math]::Round(([double]$d.Size) / 1GB, 1) } else { 0.0 }
        smartStatus           = $smartStatus
        smartReason           = $smartReason
        temperatureC          = $tempC
        wearPct               = $wearPct
        readErrorsUncorrected = $readErr
        writeErrorsUncorrected = $writeErr
        powerOnHours          = $powerHours
    }
}

# 7. Windows Defender
$defender = [ordered]@{
    available                 = $false
    antivirusEnabled          = $null
    realTimeProtectionEnabled = $null
    signatureAgeDays          = $null
    quickScanAgeDays          = $null
    fullScanAgeDays           = $null
}
try {
    $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
    if ($mp) {
        $defender.available = $true
        $defender.antivirusEnabled = [bool]$mp.AntivirusEnabled
        $defender.realTimeProtectionEnabled = [bool]$mp.RealTimeProtectionEnabled
        $defender.signatureAgeDays = if ($null -ne $mp.AntivirusSignatureAge) { [int]$mp.AntivirusSignatureAge } else { $null }
        $defender.quickScanAgeDays = if ($null -ne $mp.QuickScanAge) { [int]$mp.QuickScanAge } else { $null }
        $defender.fullScanAgeDays = if ($null -ne $mp.FullScanAge) { [int]$mp.FullScanAge } else { $null }
    }
} catch {}

# 8. Active Power Scheme & Edge Background Policy (Read-Only)
$powerScheme = ''
try {
    $rawPower = (powercfg /getactivescheme 2>$null) -join ' '
    if ($rawPower -match '\(([^)]+)\)\s*$') {
        $powerScheme = $Matches[1].Trim()
    } else {
        $powerScheme = $rawPower.Trim()
    }
} catch {}

$edgePol = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -ErrorAction SilentlyContinue
$edgeStartupBlocked = ($edgePol -and $edgePol.StartupBoostEnabled -eq 0)
$edgeBgBlocked = ($edgePol -and $edgePol.BackgroundModeEnabled -eq 0)
$edgeAutoTasks = @(Get-ScheduledTask -TaskName '*EdgeAutoLaunch*' -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' })

$payload = [ordered]@{
    collectedAt = $now.ToString('o')
    system = [ordered]@{
        manufacturer = if ($cs) { ([string]$cs.Manufacturer).Trim() } else { '' }
        model        = if ($cs) { ([string]$cs.Model).Trim() } else { '' }
        osCaption    = if ($os) { ([string]$os.Caption).Trim() } else { '' }
        osVersion    = if ($os) { ([string]$os.Version).Trim() } else { '' }
        buildNumber  = if ($os) { ([string]$os.BuildNumber).Trim() } else { '' }
        uptimeDays   = $uptimeDays
        powerScheme  = $powerScheme
        isBalancedOrSaver = [bool]($powerScheme -match '(?i)balanced|power saver|平衡|省電')
    }
    edgePolicy = [ordered]@{
        startupBoostBlocked   = [bool]$edgeStartupBlocked
        backgroundModeBlocked = [bool]$edgeBgBlocked
        autoLaunchTasksCount  = $edgeAutoTasks.Count
        lockedDown            = [bool]($edgeStartupBlocked -and $edgeBgBlocked -and $edgeAutoTasks.Count -eq 0)
    }
    cpus = $cpuList
    memory = [ordered]@{
        totalGB              = $totalRamGB
        usedGB               = $usedRamGB
        freeGB               = $freeRamGB
        usedPct              = $ramUsedPct
        virtualTotalGB       = $totalVirtGB
        virtualUsedGB        = $usedVirtGB
        commitPct            = $commitPct
        memoryCompressionMB  = $memCompMB
        pagefilePressure     = [bool]($usedVirtGB -gt $totalRamGB -and $totalRamGB -gt 0)
        lowRamDevice         = [bool]($totalRamGB -gt 0 -and $totalRamGB -le 8.5)
        solderedStatus       = $solderedStatus
        totalSlots           = $totalSlots
        populatedSlots       = $ramModules.Count
        modules              = $ramModules
        pagefiles            = $pagefiles
    }
    gpus          = $gpus
    volumes       = $volumes
    physicalDisks = $physicalDisks
    defender      = $defender
}

$payload | ConvertTo-Json -Depth 6 -Compress
