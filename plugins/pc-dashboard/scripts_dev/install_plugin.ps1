<#
.SYNOPSIS
    Installs the pc-dashboard MCP App plugin from this repository to
    ~/.gemini/config/plugins/pc-dashboard/.
#>
[CmdletBinding()]
param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE ".gemini\config\plugins\pc-dashboard")
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot

New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "collectors") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "scripts") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "ui") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "assets") | Out-Null

$rootFiles = @("plugin.json", "mcp_config.json", "server.py", "README.md")
foreach ($f in $rootFiles) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot $f) -Destination (Join-Path $TargetDir $f) -Force
}

Copy-Item -Path (Join-Path $RepoRoot "collectors\*.py") -Destination (Join-Path $TargetDir "collectors") -Force
Copy-Item -Path (Join-Path $RepoRoot "scripts\*.ps1") -Destination (Join-Path $TargetDir "scripts") -Force
Copy-Item -Path (Join-Path $RepoRoot "ui\*") -Destination (Join-Path $TargetDir "ui") -Force
Copy-Item -Path (Join-Path $RepoRoot "assets\*") -Destination (Join-Path $TargetDir "assets") -Force

Write-Output "Installed pc-dashboard plugin to: $TargetDir"
Get-ChildItem -LiteralPath $TargetDir -Recurse -File | Select-Object FullName, Length | Format-Table -AutoSize
