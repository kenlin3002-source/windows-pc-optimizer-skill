# Safety Guardrails & Never-Touch Boundaries

This reference defines the non-negotiable safety boundaries for `windows-pc-optimizer`. It synthesizes community-proven safety principles (such as those documented by Raphire's **Win11Debloat** and Chris Titus Tech's **WinUtil**) with real-world Windows 11 24H2/25H2 failure modes.

---

## 1. Pre-Modification Safety Checkpoint

1. **System Restore Point**: Before changing system services, scheduled tasks, or `HKLM` registry keys, advise the user to create a System Restore Point:
   ```powershell
   # Run in Administrator PowerShell
   Enable-ComputerRestore -Drive "C:\"
   Checkpoint-Computer -Description "Before Windows PC Optimizer" -RestorePointType "MODIFY_SETTINGS"
   ```
2. **Reversibility Over Destruction**:
   - Prefer setting non-essential services to `Manual` rather than deleting services.
   - Prefer official Group Policy keys (`HKLM:\SOFTWARE\Policies\...`) over deleting OS binaries.
   - Never strip the Windows Component Store (`C:\Windows\WinSxS`) or permanently break Windows Update (causes cumulative update failures and blocks security patches).
3. **Explicit User Consent**:
   - Never run `Remove-Item`, `Remove-AppxPackage`, `MsiExec /X`, or `Clear-RecycleBin` until the user explicitly approves the itemized Tier 1 / Tier 2 list.
   - Warn the user that PowerShell `Remove-Item` bypasses the Recycle Bin (permanent deletion).

---

## 2. Never-Touch System Core ("Safe Boundary")

Do **not** remove, disable, or strip the following components—even if they look large in Installed Apps:

| Component | Why It Must Stay Intact |
| :--- | :--- |
| **`Microsoft Edge WebView2 Runtime`** | Required by Windows 11 UI surfaces, Microsoft Office, and modern desktop apps. Removing it breaks apps across the OS. |
| **Windows Security / Defender** (`WinDefend`, `MDCoreSvc`, `SecurityHealth`, `Microsoft.SecHealthUI`) | Essential OS malware protection; disabling it yields negligible real-world speed gain at severe security cost. |
| **Audio & Hardware Drivers** (`RtkAudUService`, Realtek/DTS Audio Control, Intel/AMD/NVIDIA chipset, Serial IO, Thunderbolt) | Removing causes loss of speakers, microphone, USB-C/Thunderbolt, or power management stability. |
| **OEM Hotkey / Fn-Key Utilities** (e.g., Acer `QASvc` / `AcerIncorporated.QuickAccess`, Lenovo Vantage Fn drivers, ASUS System Control Interface) | Controls laptop brightness, volume, keyboard backlight, and Fn-key overlays. Keep these even when removing OEM telemetry/care-center bloatware (`ACCSvc`, `UEIPSvc`). |
| **Microsoft Store & WinGet** (`Microsoft.WindowsStore`, `Microsoft.StorePurchaseApp`, `Microsoft.DesktopAppInstaller`) | Required for modern app updates, codecs, and dependency management. |
| **System Runtimes & Codecs** (`Visual C++ Redistributable`, `.NET Runtime`, `WinAppRuntime`, `AV1`/`HEIF`/`VP9`/`WebP`/`MPEG2` extensions, Language Experience Packs) | Shared dependencies for desktop apps, browsers, and photo/video playback. |
| **Core Daily Utilities** (unless user explicitly requests removal) | Calculator, Notepad, Snipping Tool (`ScreenSketch`), Photos, Paint, Terminal, Camera, Clock, and default Media Player (`Microsoft.ZuneMusic` if the user has no VLC/PotPlayer). |
| **Gaming Auth (`Microsoft.XboxIdentityProvider`)** | Keep if the user uses Xbox Game Pass or Microsoft Store games (removing breaks sign-in). |

---

## 3. Cloud Storage & Sync-Root (`ReparsePoint`) Protection

**CRITICAL RULE**: Never run `Remove-Item -Recurse` against any cloud-synced or device-mounted directory while its sync provider is active!

- **Examples**:
  - `C:\Users\<user>\CrossDevice\<Phone>` (Windows Phone Link live mount to Android phone storage—deleting files here can delete photos directly from the user's phone!)
  - `C:\Users\<user>\OneDrive\`
  - `C:\Users\<user>\Dropbox\` or `Google Drive` virtual mounts
- **Detection**: Always inspect `(Get-Item $path -Force).Attributes` for `ReparsePoint` or `Offline` attributes before touching any folder.
- **Safe Unlink Sequence (Phone Link / CrossDevice example)**:
  1. Stop running sync processes (`PhoneExperienceHost`, `CrossDeviceService`).
  2. Uninstall `Microsoft.YourPhone` and `MicrosoftWindows.CrossDevice`.
  3. Re-inspect `C:\Users\<user>\CrossDevice`—verify the `ReparsePoint` flag is gone and count non-metadata files (exclude only `.lnk`, `.search-ms`, `Desktop.ini`).
  4. Delete the folder **only** if `NonMetadataFileCount == 0`.

---

## 4. Hidden User-Media Inspection Rule

Creative, editing, recording, and messaging apps frequently store user-created exports inside `AppData\Local\<App>`!

- **Always inspect before deleting**:
  - Video editors (`CapCut\Videos`, `CapCut\User Data\Projects`, `OBS`, `DaVinci`, `Filmora`)
  - Messaging apps (`LINE\Data` holds chat databases; only `LINE\Cache` is safe rebuildable cache!)
  - Browser profiles (`Bookmarks`, `Login Data`, `Cookies`, `Extensions`, `Preferences` must **never** be deleted—only `Cache`, `Code Cache`, `GPUCache`, `GrShaderCache`, `DawnCache`, `DawnGraphiteCache`, `DawnWebGPUCache`, and `Service Worker\CacheStorage`).
- If user media is discovered (e.g., `.mp4`, `.mov`, `.jpg`, `.docx`, `.pdf`), explicitly list the filenames, sizes, and dates and ask the user whether to **back up to a safe location (Option A, default)** or **permanently delete (Option B)**.

---

## 5. Zero-Loss Cross-Drive Relocation & Deduplication

When organizing or moving user files across partitions/drives (e.g., `C:\Users\...\Videos` -> `D:\...`):

1. **Copy First, Never Raw `Move-Item` Across Drives for Large Sets**: Use `robocopy /E /COPY:DAT /R:2 /W:2` for large directories or `Copy-Item` for individual files.
2. **Verify Integrity Before Deleting Source**:
   - Directories: verify `DestFileCount -eq SrcFileCount` AND `DestTotalBytes -eq SrcTotalBytes` AND `robocopy $LASTEXITCODE -lt 8`.
   - Individual files: verify `SHA-256(src) -eq SHA-256(dst)`.
3. **Strict SHA-256 Deduplication**: Only remove a duplicate copy when its SHA-256 hash matches the preserved file 100%. If two files share a similar name (e.g., `Report.docx` and `Report (1).docx`) but have different hashes, **keep both** (e.g., put the older version in an `Archive` / `Old_Versions` subfolder).
4. **Respect Active Workspaces**: Check whether moving a folder inside `OneDrive` or `Documents` would break an active IDE/Git project or sync workflow; ask or warn before moving active workspaces.

---

## 6. Windows 11 Security & Privilege Compliance

1. **No UCPD / `UserChoice` Bypass**: Windows 11 protects `.pdf`, `.htm`, `http`, and `https` file/protocol defaults via cryptographic hashes and the `UCPD` kernel filter. Never attempt to crack or bypass `UserChoice` hashes.
   - Instead, guide the user cleanly via `rundll32.exe shell32.dll,OpenAs_RunDLL <sample.pdf>` (for `.pdf`) and `ms-settings:defaultapps` or `chrome://settings/defaultBrowser` (for browser defaults).
   - **Verification Note (Win11 24H2 / 25H2, Build 26100+)**: Check `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.pdf\UserChoiceLatest\ProgId` and `UrlAssociations\https\UserChoiceLatest\ProgId`, because modern Windows 11 writes updated defaults to `UserChoiceLatest` rather than legacy `UserChoice`.
2. **No Silent UAC Bypass**: For `Program Files`, `ProgramData`, `HKLM`, and system Scheduled Tasks/Services, clearly separate what runs under standard user permissions from what requires an elevated **Administrator PowerShell** prompt provided transparently to the user.
