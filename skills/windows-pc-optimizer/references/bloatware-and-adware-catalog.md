# Bloatware, Adware & Policy Catalog (Expandable)

Use this reference during **Phase 2 (Audit)** and **Phase 4 (Execution)** to eliminate adware, nagware, and background bloat **at the root source** rather than merely closing windows or deleting shortcuts. Contributions adding verified OEM patterns (Dell, HP, Lenovo, ASUS, MSI, Acer) are welcome.

---

## 1. Root-Cause Adware, Nagware & OEM Persistence Matrix

Always inspect all **four persistence layers** for every unwanted app: (1) Installed Apps (Win32 + AppX), (2) Background Services, (3) Scheduled Tasks, and (4) Start Menu `.lnk`/`.url` shortcuts.

| Category | Common Examples (Expandable Across Vendors) | Root-Cause Fix |
| :--- | :--- | :--- |
| **AV Nagware & Trial Bloat** | `McAfee WebAdvisor`, `McAfee LiveSafe`, `Norton` / `C:\ProgramData\NortonInstaller`, `Avast` / `AVG` leftovers | Run official uninstaller (Admin UAC), verify service stopped, clean leftover folders in `Program Files` / `ProgramData`. Built-in Windows Defender is sufficient for most daily users. |
| **OEM Promo Ad Links** | Start Menu `.url` shortcuts under `C:\ProgramData\Microsoft\Windows\Start Menu\Programs` (e.g., `Agoda.url`, `Booking.com.url`, `Planet9 Link.url`, `ExpressVPN`, `Booking`/`TripAdvisor` OEM promo links) | Delete the `.url` files directly from `ProgramData\Start Menu\Programs` (requires Admin). |
| **OEM Telemetry & Care-Center Schedulers** | **Acer**: `ACCSvc`, `UEIPSvc`, `\ACCBackgroundApplication`, `\CareCenter\*` *(KEEP `QASvc` / Quick Access for Fn keys)*<br>**HP**: `HP Touchpoint Analytics`, `HPJumpStarts`, `HP Support Assistant` telemetry *(KEEP HP Hotkey Support)*<br>**Dell**: `Dell SupportAssist` bloat/remediation tasks *(KEEP Dell audio/chipset drivers)*<br>**Lenovo**: `Lenovo Vantage` telemetry/pop-up tasks *(KEEP Lenovo Fn/Hotkey Integration)*<br>**ASUS**: `Armoury Crate` promo services if unused *(KEEP ASUS System Control Interface for Fn keys)* | Stop & disable OEM telemetry/promo scheduled tasks first, then set non-essential services to `Manual` or uninstall confirmed bloatware—always verify and preserve OEM Fn-key / hardware hotkey services. |
| **Dual Installations (Store + Desktop)** | `Dropbox` (Store AppX **AND** `Program Files (x86)\Dropbox` + `Dropbox Update Helper`), `Roblox` (`Roblox` **AND** `RobloxPCGDK`), `LINE`, `Spotify`, `iTunes` | Always inspect **both** `Get-AppxPackage` and Win32 `Uninstall` registry keys + `Program Files` / `AppData\Local`. Removing only the Store build often leaves hundreds of MB of Desktop binaries behind. |
| **Ghost / Orphaned Entries** | Removed Steam games (`HKLM\...\Uninstall\Steam App ...`), broken Start Menu folders (`Broken=True`), leftover `AppData\Roaming\<App>` caches after uninstall | Remove broken `.lnk`/`.url` folders, orphaned `Uninstall` keys, and verified leftover directories. |
| **Unneeded Background Services** | Remote desktop hosts when unused (`chromoting`, `DeskIn`, `TeamViewer`, `AnyDesk`), legacy `SQLWriter`, `XboxService`, `GameInputRedistService` | Set to `Manual` (reversible) or uninstall if the user confirms they no longer use the software. |

---

## 2. Windows 11 Built-In AppX Catalog (Safe-to-Remove vs. Keep-List)

Aligned with **Win11Debloat** and **WinUtil** safety boundaries—always let the user confirm before removing:

### Generally Safe to Remove (If User Doesn't Use Them)
- **Web / Widget / Promo Bloat**: `MicrosoftWindows.Client.WebExperience` (Widgets), `Microsoft.WidgetsPlatformRuntime`, `Microsoft.BingSearch` (stops Start Menu search from pushing Edge), `Microsoft.BingWeather`, `Microsoft.BingNews`, `Microsoft.StartExperiencesApp`
- **Phone / Cross-Device** *(unlink first—see `safety-guardrails.md`)*: `Microsoft.YourPhone`, `MicrosoftWindows.CrossDevice`
- **Unused Pre-Installed Apps**: `Clipchamp.Clipchamp` / `app.clipchamp.com-*`, `Microsoft.Windows.DevHome` (deprecated), `Microsoft.PowerAutomateDesktop`, `Microsoft.Microsoft3DViewer`, `Microsoft.MixedReality.Portal`, `Microsoft.People`, `Microsoft.GetHelp`, `Microsoft.WindowsFeedbackHub`, `MicrosoftCorporationII.QuickAssist`, `Microsoft.MicrosoftSolitaireCollection`, `Microsoft.Todos`, `Microsoft.OutlookForWindows` (if using webmail/classic Outlook), `Microsoft.ZuneVideo` (superseded by modern Media Player `Microsoft.ZuneMusic`)
- **Gaming Overlays (for non-gamers)**: `Microsoft.XboxGameOverlay`, `Microsoft.XboxGamingOverlay`, `Microsoft.XboxSpeechToTextOverlay`

### Recommended Keep-List (Protect Unless Explicitly Requested)
- `Microsoft.WindowsStore`, `Microsoft.StorePurchaseApp`, `Microsoft.DesktopAppInstaller`
- `Microsoft.SecHealthUI`, `Microsoft.WindowsTerminal`, `Microsoft.WindowsCalculator`, `Microsoft.WindowsNotepad`, `Microsoft.ScreenSketch`, `Microsoft.Paint`, `Microsoft.Windows.Photos`, `Microsoft.WindowsCamera`, `Microsoft.ZuneMusic` (zero background RAM when closed; plays local `.mp4`/`.mp3`)
- All `LanguageExperiencePack*`, video/image codec extensions (`AV1`, `AVC`, `HEIF`, `MPEG2`, `RawImage`, `VP9`, `WebMedia`, `Webp`), and hardware control panels (Realtek, DTS, Dolby, Intel/AMD/NVIDIA graphics & Thunderbolt utilities, OEM Fn-key apps)

---

## 3. Clean Microsoft Edge Lockdown (Without Breaking WebView2)

Forcibly ripping out Edge binaries frequently breaks Windows Update or gets silently reversed by cumulative updates. Instead, stop Edge from running in the background or nagging the user using official Microsoft Enterprise Policy keys (Administrator PowerShell):

```powershell
# 0. Back up existing Edge policy key outside %TEMP% if present
$bakDir = "$env:USERPROFILE\Documents\windows-pc-optimizer\backups"
New-Item -ItemType Directory -Path $bakDir -Force | Out-Null
if (Test-Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge") {
  reg export "HKLM\SOFTWARE\Policies\Microsoft\Edge" "$bakDir\hklm-edge-policy-backup.reg" /y
}

# 1. Disable Edge auto-launch scheduled tasks (including OEM-registered tasks)
Get-ScheduledTask -TaskName "*EdgeAutoLaunch*" -ErrorAction SilentlyContinue | Disable-ScheduledTask

# 2. Apply official Microsoft Edge policies to block background boost & first-run nags
New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "StartupBoostEnabled" -Value 0 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "BackgroundModeEnabled" -Value 0 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "HideFirstRunExperience" -Value 1 -Type DWord
```

> **Expected Visual Side-Effect ("Managed by your organization")**:
> After setting any key under `HKLM:\SOFTWARE\Policies\Microsoft\Edge` on Windows Home/Pro, Edge's Settings menu will display **"Managed by your organization"** (「由貴組織管理」). **Always inform the user beforehand** that this is completely normal, harmless, and simply reflects these 3 local policy keys (not malware or corporate enrollment).

**1-Line Rollback (Removes the policy & "Managed by your organization" banner)**:
```powershell
Remove-Item "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Recurse -Force -ErrorAction SilentlyContinue
```

---

## 4. Timeout-Guarded MSI Uninstallation Pattern

Some legacy OEM MSI packages (e.g., Acer Care Center / UEIP MSIs requiring `ACER=1 REMOVEUSEC=1 BOOTSTRATOR=1`) hang indefinitely in silent `/qn` mode if invoked without vendor launch properties.

Always inspect the exact `UninstallString` from the registry first, include required vendor properties, and wrap batch MSI uninstalls in a **60-second per-package timeout** so a single stubborn installer never stalls the session:

```powershell
$msiList = @(
  @{ Name="Example App"; Args="/X{GUID-HERE} /qn /norestart" }
)
foreach ($item in $msiList) {
  Write-Host ("Removing: " + $item.Name) -ForegroundColor Cyan
  $p = Start-Process "MsiExec.exe" -ArgumentList $item.Args -PassThru
  if (-not $p.WaitForExit(60000)) {
    $p.Kill()
    Write-Host ("  -> Timed out after 60s, skipped: " + $item.Name) -ForegroundColor Yellow
  }
}
```
