<#
.SYNOPSIS
    Read-only deep audit of storage usage, Electron/browser caches, installed Win32/AppX apps,
    broken or promotional Start Menu shortcuts, scheduled tasks, and cloud ReparsePoint mounts.
.DESCRIPTION
    Strictly read-only script for Phase 2 of the windows-pc-optimizer Agent Skill.
    Uses a ReparsePoint-safe directory walker to avoid Windows junction loops and cloud downloads.
    Makes ZERO changes to files, registry keys, services, or apps.
#>
[CmdletBinding()]
param(
    [int]$TopCount = 25
)

$ErrorActionPreference = 'SilentlyContinue'

function Get-SafeFolderBytes {
    param([string]$LiteralPath)
    if (-not (Test-Path -LiteralPath $LiteralPath)) { return [int64]0 }
    $total = [int64]0
    $stack = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    try {
        $rootInfo = New-Object System.IO.DirectoryInfo($LiteralPath)
        if ($rootInfo.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [int64]0 }
        $stack.Push($rootInfo)
    } catch { return [int64]0 }

    while ($stack.Count -gt 0) {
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
        } catch {
            # Skip access-denied subdirectories safely
        }
    }
    return $total
}

function Get-FolderSizeGB {
    param([string]$LiteralPath)
    $bytes = Get-SafeFolderBytes -LiteralPath $LiteralPath
    return [math]::Round($bytes / 1GB, 2)
}

function Get-TopSubFolders {
    param([string]$LiteralPath, [int]$Limit = 12)
    if (-not (Test-Path -LiteralPath $LiteralPath)) { return }
    Get-ChildItem -LiteralPath $LiteralPath -Directory -Force | ForEach-Object {
        $isReparse = [bool]($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
        [PSCustomObject]@{
            Folder  = $_.Name
            Size_GB = if ($isReparse) { 0 } else { Get-FolderSizeGB -LiteralPath $_.FullName }
        }
    } | Sort-Object Size_GB -Descending | Select-Object -First $Limit | Format-Table -AutoSize
}

Write-Output "============================================================"
Write-Output "  WINDOWS PC OPTIMIZER - PHASE 2: STORAGE & BLOAT AUDIT"
Write-Output "  Mode: STRICTLY READ-ONLY"
Write-Output "============================================================"

Write-Output "`n=== 1. CUSTOM ROOT FOLDERS ON C:\ ==="
$systemRootSkip = @(
    'Windows','Program Files','Program Files (x86)','ProgramData','Users',
    'Recovery','$Recycle.Bin','System Volume Information','PerfLogs','MSOCache','Documents and Settings'
)
Get-ChildItem -LiteralPath 'C:\' -Directory -Force |
    Where-Object { $systemRootSkip -notcontains $_.Name } | ForEach-Object {
        [PSCustomObject]@{
            Path          = $_.FullName
            Size_GB       = Get-FolderSizeGB -LiteralPath $_.FullName
            LastWriteTime = $_.LastWriteTime.ToString('yyyy-MM-dd')
        }
    } | Sort-Object Size_GB -Descending | Format-Table -AutoSize

Write-Output "=== 2. USER PROFILE TOP FOLDERS (WITH CLOUD/REPARSEPOINT CHECK) ==="
Get-ChildItem -LiteralPath $env:USERPROFILE -Directory -Force | ForEach-Object {
    $isReparse = [bool]($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    [PSCustomObject]@{
        Folder       = $_.Name
        Size_GB      = if ($isReparse) { -1 } else { Get-FolderSizeGB -LiteralPath $_.FullName }
        ReparsePoint = $isReparse
        Attributes   = $_.Attributes
    }
} | Sort-Object Size_GB -Descending | Select-Object -First $TopCount | Format-Table -AutoSize
Write-Output "(Note: ReparsePoint=True or CrossDevice/OneDrive folders must NEVER be recursively deleted while sync is active.)"

Write-Output "`n=== 3. APPDATA\LOCAL TOP FOLDERS ==="
Get-TopSubFolders -LiteralPath $env:LOCALAPPDATA -Limit $TopCount

Write-Output "=== 4. APPDATA\ROAMING TOP FOLDERS (CHECKS ELECTRON SERVICE WORKER BLOAT) ==="
Get-TopSubFolders -LiteralPath $env:APPDATA -Limit $TopCount

Write-Output "=== 5. TEMP, RECYCLE BIN & COMMON CACHE SUMMARY ==="
Write-Output ("AppData\Local\Temp         : {0} GB" -f (Get-FolderSizeGB -LiteralPath "$env:LOCALAPPDATA\Temp"))
Write-Output ("C:\Temp                    : {0} GB" -f (Get-FolderSizeGB -LiteralPath "C:\Temp"))
Write-Output ("AppData\Local\CrashDumps   : {0} GB" -f (Get-FolderSizeGB -LiteralPath "$env:LOCALAPPDATA\CrashDumps"))
Write-Output ("C:\`$Recycle.Bin (Tier 2!) : {0} GB" -f (Get-FolderSizeGB -LiteralPath 'C:\$Recycle.Bin'))
Write-Output ("WindowsUpdate Download     : {0} GB" -f (Get-FolderSizeGB -LiteralPath 'C:\Windows\SoftwareDistribution\Download'))
Write-Output ("Downloads                  : {0} GB" -f (Get-FolderSizeGB -LiteralPath "$env:USERPROFILE\Downloads"))
Write-Output ("VS Code cpptools cache     : {0} GB" -f (Get-FolderSizeGB -LiteralPath "$env:LOCALAPPDATA\Microsoft\vscode-cpptools"))

Write-Output "`n=== 5B. ORPHANED *-UPDATER INSTALLER CACHES IN APPDATA\LOCAL ==="
$updaters = @(Get-ChildItem -LiteralPath $env:LOCALAPPDATA -Directory -Force |
    Where-Object { $_.Name -match 'updater' } | ForEach-Object {
        [PSCustomObject]@{
            Folder    = $_.Name
            Size_MB   = [math]::Round((Get-SafeFolderBytes -LiteralPath $_.FullName) / 1MB, 1)
            LastWrite = $_.LastWriteTime.ToString('yyyy-MM-dd')
        }
    } | Sort-Object Size_MB -Descending)
if ($updaters.Count -gt 0) {
    $updaters | Format-Table -AutoSize
} else {
    Write-Output "(No *-updater cache folders found)"
}

Write-Output "`n=== 6. DOWNLOADS: LARGE FILES & INSTALLERS (> 15 MB OR .EXE/.MSI/.MSIX) ==="
Get-ChildItem -LiteralPath "$env:USERPROFILE\Downloads" -File -Force |
    Where-Object { $_.Length -ge 15MB -or $_.Extension -in @('.exe','.msi','.msix','.zip','.iso') } |
    Sort-Object Length -Descending |
    Select-Object -First 20 Name, Extension,
        @{N='MB';E={[math]::Round($_.Length / 1MB, 1)}},
        @{N='Modified';E={$_.LastWriteTime.ToString('yyyy-MM-dd')}} |
    Format-Table -AutoSize

Write-Output "=== 7. INSTALLED WIN32 APPLICATIONS (EXCLUDING VC++/.NET RUNTIMES) ==="
$regPaths = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
Get-ItemProperty $regPaths |
    Where-Object {
        $_.DisplayName -and
        $_.DisplayName -notmatch '^Microsoft Visual C\+\+|^Microsoft \.NET|^Microsoft Windows Desktop Runtime|^Microsoft ASP\.NET|^Update for|^Security Update'
    } |
    Select-Object DisplayName, Publisher,
        @{N='MB';E={[math]::Round($_.EstimatedSize / 1024, 1)}},
        InstallDate |
    Sort-Object DisplayName -Unique |
    Format-Table -AutoSize

Write-Output "=== 8. REMOVABLE NON-FRAMEWORK APPX / STORE PACKAGES ==="
Get-AppxPackage |
    Where-Object { -not $_.IsFramework -and -not $_.NonRemovable -and $_.SignatureKind -ne 'System' } |
    Select-Object Name, Publisher |
    Sort-Object Name |
    Format-Table -AutoSize

Write-Output "=== 9. START MENU & DESKTOP: BROKEN SHORTCUTS & .URL PROMO LINKS ==="
$wsh = New-Object -ComObject WScript.Shell
$scRoots = @(
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs",
    "$env:USERPROFILE\Desktop",
    "$env:PUBLIC\Desktop"
)
$findings = @()
foreach ($r in $scRoots) {
    if (-not (Test-Path -LiteralPath $r)) { continue }
    Get-ChildItem -LiteralPath $r -Recurse -File | Where-Object { $_.Extension -in @('.lnk','.url') } | ForEach-Object {
        if ($_.Extension -eq '.url') {
            $urlLine = (Get-Content -LiteralPath $_.FullName | Where-Object { $_ -like 'URL=*' } | Select-Object -First 1)
            $findings += [PSCustomObject]@{ Type='URL'; Path=$_.FullName; Target=$urlLine }
        } else {
            $sc = $wsh.CreateShortcut($_.FullName)
            if ($sc.TargetPath -and -not (Test-Path -LiteralPath $sc.TargetPath)) {
                $findings += [PSCustomObject]@{ Type='BROKEN_LNK'; Path=$_.FullName; Target=$sc.TargetPath }
            }
        }
    }
}
Write-Output ("Found {0} broken shortcuts / .url links:" -f @($findings).Count)
$findings | Format-Table -AutoSize -Wrap

Write-Output "=== 10. ACTIVE NON-MICROSOFT SCHEDULED TASKS ==="
Get-ScheduledTask |
    Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and $_.State -ne 'Disabled' } |
    Select-Object TaskPath, TaskName, State |
    Sort-Object TaskPath, TaskName |
    Format-Table -AutoSize

Write-Output "=== AUDIT COMPLETE (NO CHANGES MADE) ==="
