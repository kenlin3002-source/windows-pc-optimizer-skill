<#
.SYNOPSIS
    Strictly read-only Windows 11 live CPU & memory process monitor (JSON output).
#>
[CmdletBinding()]
param(
    [int]$TopCount = 20
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$now = Get-Date
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$cpuCim = @(Get-CimInstance Win32_Processor)

$totalRamBytes = if ($cs -and $cs.TotalPhysicalMemory) { [int64]$cs.TotalPhysicalMemory } else { 1 }
$totalRamGB = [math]::Round($totalRamBytes / 1GB, 2)
$freeRamGB = if ($os -and $null -ne $os.FreePhysicalMemory) { [math]::Round(([double]$os.FreePhysicalMemory) / 1MB, 2) } else { 0.0 }
$usedRamGB = [math]::Round([math]::Max(0.0, $totalRamGB - $freeRamGB), 2)
$ramUsedPct = if ($totalRamGB -gt 0) { [math]::Round(($usedRamGB / $totalRamGB) * 100.0, 1) } else { 0.0 }

$logicalCores = 0
$cpuLoads = @()
foreach ($c in $cpuCim) {
    if ($c.NumberOfLogicalProcessors) { $logicalCores += [int]$c.NumberOfLogicalProcessors }
    if ($null -ne $c.LoadPercentage) { $cpuLoads += [double]$c.LoadPercentage }
}
if ($logicalCores -lt 1) { $logicalCores = [Environment]::ProcessorCount }
if ($logicalCores -lt 1) { $logicalCores = 1 }
$overallCpuPct = if ($cpuLoads.Count -gt 0) {
    [math]::Round(($cpuLoads | Measure-Object -Average).Average, 1)
} else { $null }

$allProcs = @(Get-Process)
$mcProc = $allProcs | Where-Object { $_.ProcessName -eq 'Memory Compression' } | Select-Object -First 1
$memCompMB = if ($mcProc) { [math]::Round($mcProc.WorkingSet64 / 1MB, 1) } else { 0.0 }

# Top Memory Processes (grouped by ProcessName)
$topMem = @()
$memGroups = $allProcs | Group-Object ProcessName | ForEach-Object {
    $wsBytes = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum
    $cpuSec = ($_.Group | Measure-Object CPU -Sum).Sum
    [PSCustomObject]@{
        name        = $_.Name
        instances   = $_.Count
        memoryMB    = [math]::Round($wsBytes / 1MB, 1)
        memoryPct   = [math]::Round(($wsBytes / $totalRamBytes) * 100.0, 1)
        cpuSeconds  = if ($null -ne $cpuSec) { [math]::Round([double]$cpuSec, 1) } else { 0.0 }
    }
} | Sort-Object memoryMB -Descending | Select-Object -First $TopCount

foreach ($m in $memGroups) {
    $topMem += [ordered]@{
        name       = [string]$m.name
        instances  = [int]$m.instances
        memoryMB   = [double]$m.memoryMB
        memoryPct  = [double]$m.memoryPct
        cpuSeconds = [double]$m.cpuSeconds
    }
}

# Top CPU Processes (live % via Win32_PerfFormattedData_PerfProc_Process)
$cpuMetricMode = 'live_pct'
$topCpu = @()
$perfProcs = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object {
    $_.Name -and $_.Name -ne '_Total' -and $_.Name -ne 'Idle'
})

if ($perfProcs.Count -gt 0) {
    $cpuMap = @{}
    foreach ($p in $perfProcs) {
        # Normalize names like chrome#1 -> chrome
        $baseName = ([string]$p.Name) -replace '#\d+$', ''
        $rawPct = [double]$p.PercentProcessorTime
        $normPct = $rawPct / $logicalCores
        $wsMB = [double]$p.WorkingSetPrivate / 1MB
        if (-not $cpuMap.ContainsKey($baseName)) {
            $cpuMap[$baseName] = [PSCustomObject]@{
                name      = $baseName
                instances = 0
                cpuPct    = 0.0
                memoryMB  = 0.0
            }
        }
        $cpuMap[$baseName].instances += 1
        $cpuMap[$baseName].cpuPct += $normPct
        $cpuMap[$baseName].memoryMB += $wsMB
    }

    $sortedCpu = $cpuMap.Values | Sort-Object cpuPct, memoryMB -Descending | Select-Object -First $TopCount
    foreach ($c in $sortedCpu) {
        $topCpu += [ordered]@{
            name      = [string]$c.name
            instances = [int]$c.instances
            cpuPct    = [math]::Round([math]::Min(100.0, $c.cpuPct), 1)
            memoryMB  = [math]::Round($c.memoryMB, 1)
        }
    }
} else {
    $cpuMetricMode = 'cumulative_seconds'
    $fallbackCpu = $allProcs | Group-Object ProcessName | ForEach-Object {
        $cpuSec = ($_.Group | Measure-Object CPU -Sum).Sum
        $wsBytes = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum
        [PSCustomObject]@{
            name       = $_.Name
            instances  = $_.Count
            cpuSeconds = if ($null -ne $cpuSec) { [math]::Round([double]$cpuSec, 1) } else { 0.0 }
            memoryMB   = [math]::Round($wsBytes / 1MB, 1)
        }
    } | Sort-Object cpuSeconds -Descending | Select-Object -First $TopCount

    foreach ($c in $fallbackCpu) {
        $topCpu += [ordered]@{
            name       = [string]$c.name
            instances  = [int]$c.instances
            cpuPct     = $null
            cpuSeconds = [double]$c.cpuSeconds
            memoryMB   = [double]$c.memoryMB
        }
    }
}

$payload = [ordered]@{
    collectedAt = $now.ToString('o')
    snapshot = [ordered]@{
        cpuLoadPct          = $overallCpuPct
        logicalCores        = $logicalCores
        ramTotalGB          = $totalRamGB
        ramUsedGB           = $usedRamGB
        ramFreeGB           = $freeRamGB
        ramUsedPct          = $ramUsedPct
        memoryCompressionMB = $memCompMB
        totalProcesses      = $allProcs.Count
        cpuMetricMode       = $cpuMetricMode
    }
    topMemory = $topMem
    topCpu    = $topCpu
}

$payload | ConvertTo-Json -Depth 5 -Compress
