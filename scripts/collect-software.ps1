<#
.SYNOPSIS
    Strictly read-only Windows 11 installed Win32/Store apps, startup entries,
    non-system services, non-Microsoft scheduled tasks, and broken shortcuts/.url auditor.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$now = Get-Date

# 1. Installed Win32 Applications
$regSpecs = @(
    @{ scope = 'HKCU'; path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' },
    @{ scope = 'HKLM'; path = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' },
    @{ scope = 'HKLM32'; path = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' }
)
$win32Seen = @{}
$win32Apps = @()
foreach ($spec in $regSpecs) {
    foreach ($item in @(Get-ItemProperty $spec.path)) {
        $name = ([string]$item.DisplayName).Trim()
        if (-not $name) { continue }
        if ($name -match '^Microsoft Visual C\+\+|^Microsoft \.NET|^Microsoft Windows Desktop Runtime|^Microsoft ASP\.NET|^Update for|^Security Update|^KB\d{6,}') { continue }
        $key = $name.ToLowerInvariant()
        $sizeMB = if ($item.EstimatedSize -and [double]$item.EstimatedSize -gt 0) {
            [math]::Round(([double]$item.EstimatedSize) / 1024.0, 1)
        } else { $null }
        $instDate = ''
        if ($item.InstallDate -and ([string]$item.InstallDate) -match '^(\d{4})(\d{2})(\d{2})$') {
            $instDate = "$($Matches[1])-$($Matches[2])-$($Matches[3])"
        }
        if ($win32Seen.ContainsKey($key)) {
            # Keep larger estimated size if duplicate
            $existing = $win32Seen[$key]
            if ($null -ne $sizeMB -and ($null -eq $existing.sizeMB -or $sizeMB -gt $existing.sizeMB)) {
                $existing.sizeMB = $sizeMB
            }
            continue
        }
        $row = [ordered]@{
            name        = $name
            publisher   = ([string]$item.Publisher).Trim()
            version     = ([string]$item.DisplayVersion).Trim()
            sizeMB      = $sizeMB
            installDate = $instDate
            scope       = $spec.scope
            kind        = 'win32'
        }
        $win32Seen[$key] = $row
        $win32Apps += $row
    }
}
$win32Apps = @($win32Apps | Sort-Object { if ($null -eq $_.sizeMB) { -1 } else { $_.sizeMB } } -Descending)

# 2. Removable Non-Framework Store / AppX Packages
$storeApps = @()
foreach ($pkg in @(Get-AppxPackage | Where-Object { -not $_.IsFramework -and -not $_.NonRemovable -and $_.SignatureKind -ne 'System' } | Sort-Object Name)) {
    $pub = ([string]$pkg.Publisher) -replace '^CN=', ''
    if ($pub -match '^([^,]+)') { $pub = $Matches[1].Trim() }
    $storeApps += [ordered]@{
        name        = [string]$pkg.Name
        publisher   = $pub
        version     = [string]$pkg.Version
        sizeMB      = $null
        installDate = ''
        scope       = 'Store'
        kind        = 'store'
    }
}

# 3. Startup Entries (HKCU / HKLM / WOW6432Node Run + Startup Folders)
$startupEntries = @()
$runKeys = @(
    @{ source = 'HKCU Run'; path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' },
    @{ source = 'HKLM Run'; path = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' },
    @{ source = 'HKLM WOW6432 Run'; path = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' }
)
foreach ($rk in $runKeys) {
    $props = Get-ItemProperty $rk.path
    if ($props) {
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Name -like 'PS*') { continue }
            $startupEntries += [ordered]@{
                name    = [string]$p.Name
                command = ([string]$p.Value).Trim()
                source  = $rk.source
            }
        }
    }
}
$startupDirs = @(
    @{ source = 'User Startup Folder'; path = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup" },
    @{ source = 'Common Startup Folder'; path = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup" }
)
foreach ($sd in $startupDirs) {
    if (Test-Path -LiteralPath $sd.path) {
        foreach ($f in @(Get-ChildItem -LiteralPath $sd.path -File | Where-Object { $_.Name -ne 'desktop.ini' })) {
            $startupEntries += [ordered]@{
                name    = [string]$f.BaseName
                command = [string]$f.FullName
                source  = $sd.source
            }
        }
    }
}

# 4. Non-System Background Services
$services = @()
foreach ($s in @(Get-CimInstance Win32_Service | Where-Object {
    $_.PathName -and
    $_.PathName -notmatch '(?i)C:\\Windows\\system32\\' -and
    $_.PathName -notmatch '(?i)C:\\Windows\\SysWOW64\\' -and
    $_.PathName -notmatch '(?i)C:\\Windows\\SystemApps\\' -and
    ($_.State -eq 'Running' -or $_.StartMode -eq 'Auto')
} | Sort-Object State, DisplayName)) {
    $services += [ordered]@{
        name        = [string]$s.Name
        displayName = [string]$s.DisplayName
        state       = [string]$s.State
        startMode   = [string]$s.StartMode
        pathName    = ([string]$s.PathName).Trim()
    }
}

# 5. Active Non-Microsoft Scheduled Tasks
$scheduledTasks = @()
foreach ($t in @(Get-ScheduledTask | Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and $_.State -ne 'Disabled' } | Sort-Object TaskPath, TaskName)) {
    $actionText = ''
    if ($t.Actions -and $t.Actions.Count -gt 0) {
        $act = $t.Actions[0]
        if ($act.Execute) {
            $actionText = ("$($act.Execute) $($act.Arguments)").Trim()
        }
    }
    $scheduledTasks += [ordered]@{
        taskPath = [string]$t.TaskPath
        taskName = [string]$t.TaskName
        state    = [string]$t.State
        action   = $actionText
    }
}

# 6. Start Menu & Desktop Broken Shortcuts (.lnk) and .url Promo Links
$shortcuts = @()
$wsh = New-Object -ComObject WScript.Shell
$scRoots = @(
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs",
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs",
    "$env:USERPROFILE\Desktop",
    "$env:PUBLIC\Desktop"
)
foreach ($r in $scRoots) {
    if (-not (Test-Path -LiteralPath $r)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $r -Recurse -File | Where-Object { $_.Extension -in @('.lnk', '.url') })) {
        if ($f.Extension -ieq '.url') {
            $urlLine = (Get-Content -LiteralPath $f.FullName | Where-Object { $_ -like 'URL=*' } | Select-Object -First 1)
            $targetUrl = if ($urlLine) { ($urlLine -replace '^URL=', '').Trim() } else { '' }
            $shortcuts += [ordered]@{
                type   = 'url_link'
                name   = [string]$f.Name
                path   = [string]$f.FullName
                target = $targetUrl
            }
        } else {
            try {
                $sc = $wsh.CreateShortcut($f.FullName)
                $tp = ([string]$sc.TargetPath).Trim()
                if ($tp -and -not (Test-Path -LiteralPath $tp)) {
                    $shortcuts += [ordered]@{
                        type   = 'broken_lnk'
                        name   = [string]$f.Name
                        path   = [string]$f.FullName
                        target = $tp
                    }
                }
            } catch {}
        }
    }
}

$payload = [ordered]@{
    collectedAt    = $now.ToString('o')
    counts         = [ordered]@{
        win32Apps      = $win32Apps.Count
        storeApps      = $storeApps.Count
        startupEntries = $startupEntries.Count
        services       = $services.Count
        scheduledTasks = $scheduledTasks.Count
        brokenLinks    = @($shortcuts | Where-Object { $_.type -eq 'broken_lnk' }).Count
        urlLinks       = @($shortcuts | Where-Object { $_.type -eq 'url_link' }).Count
    }
    win32Apps      = $win32Apps
    storeApps      = $storeApps
    startupEntries = $startupEntries
    services       = $services
    scheduledTasks = $scheduledTasks
    shortcuts      = $shortcuts
}

$payload | ConvertTo-Json -Depth 5 -Compress
