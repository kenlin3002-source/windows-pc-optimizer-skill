# Bloatware, Adware & Policy Catalog

Use this catalog during **Phase 2 (Audit)** and **Phase 4 (Execution)** to eliminate adware, nagware, and background bloat **at the root source** rather than merely closing windows or deleting shortcuts.

---

## 1. Root-Cause Adware, Nagware & OEM Bloat Patterns

Always check all **four persistence layers** for every unwanted app: (1) Installed Apps (Win32 + AppX), (2) Background Services, (3) Scheduled Tasks, and (4) Start Menu `.lnk`/`.url` shortcuts.

| Category | Common Culprits | Root-Cause Fix |
| :--- | :--- | :--- |
| **AV Nagware & Trial Bloat** | `McAfee WebAdvisor`, `McAfee LiveSafe`, `Norton` / `C:\ProgramData\NortonInstaller`, `Avast` leftovers | Run official uninstaller (Admin UAC), confirm service stopped, remove leftover folders in `Program Files` / `ProgramData`. Windows 11 built-in Defender is sufficient for most users. |
| **OEM Promo Ad Links** | `Agoda.url`, `Booking.com.url`, `Planet9 Link.url`, `ExpressVPN`, `Booking`/`TripAdvisor` shortcuts in `C:\ProgramData\Microsoft\Windows\Start Menu\Programs` | Delete the `.url` files directly from `ProgramData\Start Menu\Programs` (requires Admin). |
| **OEM Telemetry & Hidden Schedulers** | Acer `ACCSvc` (Care Center), `UEIPSvc`, scheduled tasks `\ACCBackgroundApplication`, `\UEIPInvitation`, `\UbtFrameworkService`, `\CareCenter\BingSvc_...`, `\CareCenter\MicrosoftEdgeAutoLaunch_...` | Stop & disable scheduled tasks first, then uninstall OEM Care Center / UEIP services (keep OEM Fn-key hotkey service like `QASvc`!). |
| **Dual Installations (Store + Desktop)** | `Dropbox` (`DropboxInc.Dropbox` AppX **AND** `C:\Program Files (x86)\Dropbox` + `Dropbox Update Helper`), `Roblox` (`AppData\Local\Roblox` **AND** `RobloxPCGDK`), `LINE`, `Spotify` | Always check **both** `Get-AppxPackage` and Win32 `Uninstall` registry keys + `Program Files` / `AppData\Local`! Removing only the Store version can leave ~1 GB of Desktop binaries behind. |
| **Ghost / Orphaned Entries** | Deleted Steam games (`HKLM\...\Uninstall\Steam App ...`), broken Start Menu folders (`Broken=True`), leftover `AppData\Roaming\discord` (~450 MB) after uninstall | Remove broken `.lnk`/`.url` folders, orphaned `Uninstall` registry keys, and empty leftover directories in `AppData`, `Program Files`, and `ProgramData`. |
| **Unneeded Background Services** | `chromoting` (Chrome Remote Desktop when unused), `DeskIn`, `SQLWriter` (legacy LocalDB), `XboxService`, `GameInputRedistService` | Set to `Manual` (or uninstall if user confirms unused) so they don't consume RAM 24/7. |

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
- All `LanguageExperiencePack*`, video/image codec extensions (`AV1`, `AVC`, `HEIF`, `MPEG2`, `RawImage`, `VP9`, `WebMedia`, `Webp`), and hardware control panels (Realtek, DTS, Intel Graphics/Thunderbolt/Optane, OEM Quick Access)

---

## 3. Clean Microsoft Edge Lockdown (Without Breaking WebView2)

Forcibly ripping out Edge binaries often breaks Windows Update or gets silently reversed by cumulative updates. Instead, stop Edge from **ever** running in the background or popping up uninvited using official Microsoft Enterprise Policy keys (Administrator PowerShell):

```powershell
# 1. Disable Edge auto-launch scheduled tasks (including OEM-registered ones)
Get-ScheduledTask -TaskName "*EdgeAutoLaunch*" -ErrorAction SilentlyContinue | Disable-ScheduledTask

# 2. Apply official Microsoft Edge policies to block background boost & first-run nags
New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "StartupBoostEnabled" -Value 0 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "BackgroundModeEnabled" -Value 0 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "HideFirstRunExperience" -Value 1 -Type DWord
```

Combine with switching `.pdf` and `https` defaults to the user's preferred browser via `OpenAs_RunDLL` / Windows Settings, and removing `Microsoft.BingSearch` so Start Menu searches stop launching Edge.

---

## 4. Timeout-Guarded MSI Uninstallation Pattern

Some legacy OEM MSI packages (e.g., Acer `Care Center Service` and `UEIP Service`) hang indefinitely in silent `/qn` mode unless given vendor-specific launch properties (such as `ACER=1 REMOVEUSEC=1 BOOTSTRATOR=1`).

Always wrap batch MSI uninstalls in an Admin PowerShell snippet with a **60-second per-package timeout** so a single stubborn installer can never stall the entire cleanup:

```powershell
# Always inspect exact UninstallString from HKLM/WOW6432Node first!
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
