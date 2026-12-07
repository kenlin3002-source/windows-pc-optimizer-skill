<#
.SYNOPSIS
    Strictly read-only Windows 11 storage, AppData, Temp, Downloads, Recycle Bin,
    and rebuildable cache auditor with ReparsePoint loop protection and deadline guard.
#>
[CmdletBinding()]
param(
    [int]$TopCount = 15,
    [int]$MaxSeconds = 20
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$deadlineMs = $MaxSeconds * 1000
$script:partialScan = $false

function Get-SafeFolderBytes {
    param(
        [string]$LiteralPath,
        [int]$SectionBudgetMs = 6000
    )
    if (-not $LiteralPath -or -not (Test-Path -LiteralPath $LiteralPath)) { return [int64]0 }
    $secSw = [System.Diagnostics.Stopwatch]::StartNew()
    $total = [int64]0
    $stack = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    try {
        $rootInfo = New-Object System.IO.DirectoryInfo($LiteralPath)
        if ($rootInfo.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [int64]0 }
        $stack.Push($rootInfo)
    } catch { return [int64]0 }

    $ops = 0
    while ($stack.Count -gt 0) {
        $ops++
        if (($ops % 120) -eq 0) {
            if ($secSw.ElapsedMilliseconds -gt $SectionBudgetMs -or $sw.ElapsedMilliseconds -gt $deadlineMs) {
                $script:partialScan = $true
                break
            }
        }
        $dir = $stack.Pop()
        try {
            foreach ($f in $dir.EnumerateFiles()) {
                $total += $f.Length
            }
            foreach ($sub in $dir.EnumerateDirectories()) {
                if (-not ($sub.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                    $stack.Push($sub)
                }
            }
        } catch {}
    }
    return $total
}

function Convert-BytesToGB {
    param([int64]$Bytes)
    return [math]::Round($Bytes / 1GB, 2)
}

function Convert-BytesToMB {
    param([int64]$Bytes)
    return [math]::Round($Bytes / 1MB, 1)
}

function Get-TopSubFolders {
    param(
        [string]$LiteralPath,
        [int]$Limit = 15,
        [int]$PerFolderBudgetMs = 2500
    )
    $rows = @()
    if (-not $LiteralPath -or -not (Test-Path -LiteralPath $LiteralPath)) { return $rows }
    foreach ($d in @(Get-ChildItem -LiteralPath $LiteralPath -Directory -Force)) {
        if ($sw.ElapsedMilliseconds -gt $deadlineMs) {
            $script:partialScan = $true
            break
        }
        $isReparse = [bool]($d.Attributes -band [IO.FileAttributes]::ReparsePoint)
        $isCloud = $isReparse -or ($d.Name -match '(?i)^(OneDrive|CrossDevice|Dropbox|Google Drive|iCloudDrive)')
        $bytes = if ($isReparse) { [int64]0 } else { Get-SafeFolderBytes -LiteralPath $d.FullName -SectionBudgetMs $PerFolderBudgetMs }
        $rows += [ordered]@{
            name           = [string]$d.Name
            path           = [string]$d.FullName
            sizeBytes      = $bytes
            sizeMB         = Convert-BytesToMB $bytes
            sizeGB         = Convert-BytesToGB $bytes
            isReparsePoint = $isReparse
            isCloudSync    = $isCloud
            lastWriteDate  = if ($d.LastWriteTime) { $d.LastWriteTime.ToString('yyyy-MM-dd') } else { '' }
        }
    }
    return @($rows | Sort-Object { $_.sizeBytes } -Descending | Select-Object -First $Limit)
}

# 1. Fixed Volumes
$volumes = @()
foreach ($v in @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")) {
    $sizeGB = if ($v.Size) { [math]::Round(([double]$v.Size) / 1GB, 1) } else { 0.0 }
    $freeGB = if ($null -ne $v.FreeSpace) { [math]::Round(([double]$v.FreeSpace) / 1GB, 1) } else { 0.0 }
    $usedGB = [math]::Round([math]::Max(0.0, $sizeGB - $freeGB), 1)
    $freePct = if ($sizeGB -gt 0) { [math]::Round(($freeGB / $sizeGB) * 100.0, 1) } else { 0.0 }
    $volumes += [ordered]@{
        deviceId   = [string]$v.DeviceID
        volumeName = ([string]$v.VolumeName).Trim()
        fileSystem = ([string]$v.FileSystem).Trim()
        sizeGB     = $sizeGB
        usedGB     = $usedGB
        freeGB     = $freeGB
        usedPct    = [math]::Round(100.0 - $freePct, 1)
        freePct    = $freePct
    }
}

# 2. Quick Highlights (Temp, Recycle Bin, WindowsUpdate Download, Downloads)
$tempUserBytes = Get-SafeFolderBytes -LiteralPath "$env:LOCALAPPDATA\Temp" -SectionBudgetMs 2500
$tempRootBytes = Get-SafeFolderBytes -LiteralPath "C:\Temp" -SectionBudgetMs 1500
$recycleBytes = [int64]0
foreach ($v in $volumes) {
    $rbPath = "$($v.deviceId)\`$Recycle.Bin"
    $recycleBytes += Get-SafeFolderBytes -LiteralPath $rbPath -SectionBudgetMs 1500
}
$wuDownloadBytes = Get-SafeFolderBytes -LiteralPath "C:\Windows\SoftwareDistribution\Download" -SectionBudgetMs 2000
$downloadsBytes = Get-SafeFolderBytes -LiteralPath "$env:USERPROFILE\Downloads" -SectionBudgetMs 2500

$highlights = @(
    [ordered]@{ id = 'user_temp'; path = "$env:LOCALAPPDATA\Temp"; tier = 1; sizeBytes = $tempUserBytes; sizeMB = Convert-BytesToMB $tempUserBytes; sizeGB = Convert-BytesToGB $tempUserBytes },
    [ordered]@{ id = 'c_temp'; path = 'C:\Temp'; tier = 1; sizeBytes = $tempRootBytes; sizeMB = Convert-BytesToMB $tempRootBytes; sizeGB = Convert-BytesToGB $tempRootBytes },
    [ordered]@{ id = 'recycle_bin'; path = '$Recycle.Bin'; tier = 2; sizeBytes = $recycleBytes; sizeMB = Convert-BytesToMB $recycleBytes; sizeGB = Convert-BytesToGB $recycleBytes },
    [ordered]@{ id = 'wu_download'; path = 'C:\Windows\SoftwareDistribution\Download'; tier = 1; sizeBytes = $wuDownloadBytes; sizeMB = Convert-BytesToMB $wuDownloadBytes; sizeGB = Convert-BytesToGB $wuDownloadBytes },
    [ordered]@{ id = 'downloads'; path = "$env:USERPROFILE\Downloads"; tier = 2; sizeBytes = $downloadsBytes; sizeMB = Convert-BytesToMB $downloadsBytes; sizeGB = Convert-BytesToGB $downloadsBytes }
)

# 3. Rebuildable Caches (Browsers, Electron, IDEs)
$cacheCandidates = @(
    @{ app = 'Google Chrome'; paths = @("$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache", "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache", "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Service Worker\CacheStorage") },
    @{ app = 'Microsoft Edge'; paths = @("$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache", "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache", "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Service Worker\CacheStorage") },
    @{ app = 'Brave Browser'; paths = @("$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Cache", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Code Cache") },
    @{ app = 'Discord'; paths = @("$env:APPDATA\discord\Cache", "$env:APPDATA\discord\Code Cache", "$env:APPDATA\discord\GPUCache") },
    @{ app = 'Slack'; paths = @("$env:APPDATA\Slack\Cache", "$env:APPDATA\Slack\Code Cache", "$env:APPDATA\Slack\Service Worker\CacheStorage") },
    @{ app = 'VS Code & cpptools'; paths = @("$env:APPDATA\Code\Cache", "$env:APPDATA\Code\CachedData", "$env:APPDATA\Code\Code Cache", "$env:LOCALAPPDATA\Microsoft\vscode-cpptools") },
    @{ app = 'npm / pip Caches'; paths = @("$env:LOCALAPPDATA\npm-cache", "$env:LOCALAPPDATA\pip\Cache") },
    @{ app = 'NVIDIA / DX Shader Cache'; paths = @("$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\D3DSCache") }
)

$rebuildableCaches = @()
foreach ($cc in $cacheCandidates) {
    if ($sw.ElapsedMilliseconds -gt $deadlineMs) { $script:partialScan = $true; break }
    $sumBytes = [int64]0
    $existingPaths = @()
    foreach ($p in $cc.paths) {
        if (Test-Path -LiteralPath $p) {
            $b = Get-SafeFolderBytes -LiteralPath $p -SectionBudgetMs 1200
            if ($b -gt 0) {
                $sumBytes += $b
                $existingPaths += $p
            }
        }
    }
    if ($sumBytes -ge 5MB) {
        $rebuildableCaches += [ordered]@{
            app       = $cc.app
            sizeBytes = $sumBytes
            sizeMB    = Convert-BytesToMB $sumBytes
            sizeGB    = Convert-BytesToGB $sumBytes
            paths     = $existingPaths
        }
    }
}
$rebuildableCaches = @($rebuildableCaches | Sort-Object { $_.sizeBytes } -Descending)

# 4. AppData Local & Roaming Top Folders
$appDataLocal = Get-TopSubFolders -LiteralPath $env:LOCALAPPDATA -Limit $TopCount -PerFolderBudgetMs 1800
$appDataRoaming = Get-TopSubFolders -LiteralPath $env:APPDATA -Limit $TopCount -PerFolderBudgetMs 1800

# 5. User Profile Top Folders (with ReparsePoint / Cloud Mount flags)
$userProfileFolders = Get-TopSubFolders -LiteralPath $env:USERPROFILE -Limit $TopCount -PerFolderBudgetMs 1800

# 6. Fixed Drives Major Folders (C: excludes OS system dirs; D:/etc. lists top dirs)
$systemRootSkip = @(
    'Windows','Program Files','Program Files (x86)','ProgramData','Users',
    'Recovery','$Recycle.Bin','System Volume Information','PerfLogs','MSOCache','Documents and Settings','Config.Msi'
)
$driveFolders = @()
foreach ($v in $volumes) {
    if ($sw.ElapsedMilliseconds -gt $deadlineMs) { $script:partialScan = $true; break }
    $rootPath = "$($v.deviceId)\"
    $isSysDrive = ($v.deviceId -ieq 'C:')
    $items = @()
    foreach ($d in @(Get-ChildItem -LiteralPath $rootPath -Directory -Force)) {
        if ($sw.ElapsedMilliseconds -gt $deadlineMs) { $script:partialScan = $true; break }
        if ($isSysDrive -and ($systemRootSkip -contains $d.Name)) { continue }
        if ($d.Name -in @('$Recycle.Bin','System Volume Information','Recovery','Config.Msi')) { continue }
        $isReparse = [bool]($d.Attributes -band [IO.FileAttributes]::ReparsePoint)
        $bytes = if ($isReparse) { [int64]0 } else { Get-SafeFolderBytes -LiteralPath $d.FullName -SectionBudgetMs 1800 }
        $items += [ordered]@{
            name           = [string]$d.Name
            path           = [string]$d.FullName
            sizeBytes      = $bytes
            sizeMB         = Convert-BytesToMB $bytes
            sizeGB         = Convert-BytesToGB $bytes
            isReparsePoint = $isReparse
            lastWriteDate  = if ($d.LastWriteTime) { $d.LastWriteTime.ToString('yyyy-MM-dd') } else { '' }
        }
    }
    $driveFolders += [ordered]@{
        drive   = $v.deviceId
        folders = @($items | Sort-Object { $_.sizeBytes } -Descending | Select-Object -First $TopCount)
    }
}

# 7. Downloads Large Files & Installers
$downloadFiles = @()
if (Test-Path -LiteralPath "$env:USERPROFILE\Downloads") {
    $dlItems = Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -File -Force |
        Where-Object { $_.Length -ge 15MB -or $_.Extension -in @('.exe','.msi','.msix','.zip','.7z','.iso') } |
        Sort-Object Length -Descending |
        Select-Object -First 20
    foreach ($f in @($dlItems)) {
        $downloadFiles += [ordered]@{
            name        = [string]$f.Name
            extension   = ([string]$f.Extension).ToLowerInvariant()
            sizeMB      = [math]::Round($f.Length / 1MB, 1)
            modified    = if ($f.LastWriteTime) { $f.LastWriteTime.ToString('yyyy-MM-dd') } else { '' }
            isInstaller = [bool]($f.Extension -in @('.exe','.msi','.msix'))
        }
    }
}

$sw.Stop()
$payload = [ordered]@{
    collectedAt        = (Get-Date).ToString('o')
    elapsedSeconds     = [math]::Round($sw.Elapsed.TotalSeconds, 2)
    partialScan        = [bool]$script:partialScan
    reparsePointSafe   = $true
    volumes            = $volumes
    highlights         = $highlights
    rebuildableCaches  = $rebuildableCaches
    appDataLocal       = $appDataLocal
    appDataRoaming     = $appDataRoaming
    userProfileFolders = $userProfileFolders
    driveFolders       = $driveFolders
    downloadFiles      = $downloadFiles
}

$payload | ConvertTo-Json -Depth 6 -Compress
