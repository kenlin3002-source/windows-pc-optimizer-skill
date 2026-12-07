# Safety Guardrails & Never-Touch Boundaries

This reference defines the non-negotiable safety boundaries for `windows-pc-optimizer`. It synthesizes community-proven safety principles (such as those documented by Raphire's **Win11Debloat** and Chris Titus Tech's **WinUtil**) with real-world Windows 11 24H2/25H2 failure modes.

---

## 1. Pre-Modification Checkpoints & Rollback Discipline

### A. System Restore Point (With Windows Caveats)
Before altering system services, scheduled tasks, or `HKLM` registry keys, advise the user to create a System Restore Point in **Administrator PowerShell**:

```powershell
Enable-ComputerRestore -Drive "C:\"
Checkpoint-Computer -Description "Before Windows PC Optimizer" -RestorePointType "MODIFY_SETTINGS"
Get-ComputerRestorePoint | Select-Object -Last 1
```

> **Two important Windows caveats**:
> 1. Windows 11 often ships with **System Protection disabled by default**—`Enable-ComputerRestore -Drive "C:\"` is required before `Checkpoint-Computer` will succeed.
> 2. Windows enforces a **24-hour cooldown** on `Checkpoint-Computer` (`SystemRestorePointCreationFrequency`). Always run `Get-ComputerRestorePoint | Select-Object -Last 1` to verify a fresh restore point exists; if creation fails or is skipped, notify the user clearly before proceeding.

### B. Registry Backups (`reg export` / `reg import` — Stored Outside `%TEMP%`)
Before modifying **any** registry key (`HKCU\...\Run`, `HKLM\...\Policies`, Explorer settings), always export a backup `.reg` file into `%USERPROFILE%\Documents\windows-pc-optimizer\backups\` (**never** inside `%TEMP%`, which gets wiped during Tier 1 Temp cleanup!) and show the user the 1-line rollback command:

```powershell
$bakDir = "$env:USERPROFILE\Documents\windows-pc-optimizer\backups"
New-Item -ItemType Directory -Path $bakDir -Force | Out-Null
$stamp  = Get-Date -Format "yyyyMMdd-HHmmss"
reg export "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" "$bakDir\hkcu-run-$stamp.reg" /y
```

**Rollback command (give to the user after edits)**:
```powershell
reg import "$env:USERPROFILE\Documents\windows-pc-optimizer\backups\hkcu-run-<timestamp>.reg"
```

### C. Two-Stage Manifest Log (Instead of `-WhatIf` Flood)
- **Never** run `-WhatIf` recursively across `Temp` or browser cache trees—outputting tens of thousands of file paths wastes tokens and obscures what matters.
- Instead, present a **folder/target-level summary** during Phase 3 approval, write the **planned manifest** to `%USERPROFILE%\Documents\windows-pc-optimizer\logs\optimizer-<timestamp>.log` **before** executing Phase 4, and append actual per-target results (completed, skipped, before/after free space) as each step finishes.

### D. Reversibility & Consent
- Prefer setting non-essential services to `Manual` rather than deleting services.
- Prefer official Group Policy keys (`HKLM:\SOFTWARE\Policies\...`) over deleting OS binaries.
- Never strip the Windows Component Store (`C:\Windows\WinSxS`) or permanently break Windows Update.
- Warn the user that PowerShell `Remove-Item` bypasses the Recycle Bin (permanent deletion).
- Always treat the **Recycle Bin** and **installers inside `Downloads`** (`.exe`/`.msi`/`.msix`) as **Tier 2 (User-Confirmed)**—users frequently treat the Recycle Bin as temporary staging or keep offline/licensed installers in `Downloads`.
- Confirm target apps/browsers are closed before clearing their caches so active cache databases are not left partially locked.

---

## 2. Never-Touch System Core ("Safe Boundary")

Do **not** remove, disable, or strip the following components—even if they appear large in Installed Apps:

| Component | Why It Must Stay Intact |
| :--- | :--- |
| **`Microsoft Edge WebView2 Runtime`** | Required by Windows 11 UI surfaces, Microsoft Office, and modern desktop apps. Removing it breaks apps across the OS. |
| **Windows Security / Defender** (`WinDefend`, `MDCoreSvc`, `SecurityHealth`, `Microsoft.SecHealthUI`) | Essential OS malware protection; disabling it yields negligible speed gain at severe security risk. |
| **Windows `Memory Compression`** | Core Windows memory manager feature that compresses inactive pages in RAM to **avoid** much slower SSD pagefile swapping. Never disable it via `Disable-MMAgent -mc`. |
| **Audio & Hardware Drivers** (Realtek/DTS/Dolby Audio, Intel/AMD/NVIDIA chipset, Serial IO, Thunderbolt) | Removing causes loss of speakers, microphone, USB-C/Thunderbolt, or power stability. |
| **OEM Hotkey / Fn-Key Utilities** (e.g., Acer `QASvc` / Quick Access, Lenovo Fn/Hotkey Integration, ASUS System Control Interface, Dell QuickSet) | Controls laptop brightness, volume, keyboard backlight, and Fn-key overlays. Keep these even when removing OEM care-center/telemetry bloatware. |
| **Microsoft Store & WinGet** (`Microsoft.WindowsStore`, `Microsoft.StorePurchaseApp`, `Microsoft.DesktopAppInstaller`) | Required for modern app updates, codecs, and dependency management. |
| **System Runtimes & Codecs** (`Visual C++ Redistributable`, `.NET Runtime`, `WinAppRuntime`, `AV1`/`HEIF`/`VP9`/`WebP`/`MPEG2` extensions, Language Experience Packs) | Shared dependencies for desktop apps, browsers, and photo/video playback. |
| **Core Daily Utilities** (unless explicitly requested) | Calculator, Notepad, Snipping Tool (`ScreenSketch`), Photos, Paint, Terminal, Camera, Clock, and default Media Player (`Microsoft.ZuneMusic` if no third-party player like VLC is installed). |
| **Gaming Auth (`Microsoft.XboxIdentityProvider`)** | Keep if the user uses Xbox Game Pass or Microsoft Store games (removing breaks sign-in). |

---

## 3. Cloud Storage & Sync-Root (`ReparsePoint`) Protection

**CRITICAL RULE**: Never run `Remove-Item -Recurse` against any cloud-synced or device-mounted directory while its sync provider is active!

- **Examples**:
  - `C:\Users\<user>\CrossDevice\<Phone>` (Windows Phone Link live mount to Android phone storage—deleting files here can delete photos directly from the user's phone!)
  - `C:\Users\<user>\OneDrive\`, `Dropbox\`, `Google Drive\`, `iCloudDrive\` virtual mounts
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
  - Video/audio editors (`Videos/`, `Projects/`, `Drafts/`, `Exports/` inside apps like CapCut, OBS, DaVinci Resolve, Filmora, Audacity)
  - Messaging apps (chat databases such as `LINE\Data` must be preserved; only dedicated `Cache` directories are safe rebuildable cache)
  - Browser profiles (`Bookmarks`, `Login Data`, `Cookies`, `Extensions`, `Preferences` must **never** be deleted—only `Cache`, `Code Cache`, `GPUCache`, `GrShaderCache`, `DawnCache`, `DawnGraphiteCache`, `DawnWebGPUCache`, and `Service Worker\CacheStorage`).
- If user media is discovered (e.g., `.mp4`, `.mov`, `.jpg`, `.docx`, `.pdf`), explicitly list the filenames, sizes, and dates and ask the user whether to **back up to a safe location (Option A, default)** or **permanently delete (Option B)**.

---

## 5. Zero-Loss Cross-Drive Relocation & Deduplication

When organizing or moving user files across partitions/drives (e.g., `C:` -> `D:`):

1. **Copy First, Never Raw `Move-Item` Across Drives for Large Sets**: Use `robocopy /E /COPY:DAT /R:2 /W:2` for large directories or `Copy-Item` for individual files.
2. **Verify Integrity Before Deleting Source**:
   - Directories: verify `DestFileCount -eq SrcFileCount` AND `DestTotalBytes -eq SrcTotalBytes` AND `robocopy $LASTEXITCODE -lt 8`.
   - Individual files: verify `SHA-256(src) -eq SHA-256(dst)`.
3. **Strict SHA-256 Deduplication**: Only remove a duplicate copy when its SHA-256 hash matches the preserved file 100%. If two files share a similar name but have different hashes, **keep both** (e.g., move older versions to an `Archive` subfolder).
4. **Respect Active Workspaces**: Check whether moving a folder would break an active IDE/Git project or cloud sync workflow; warn or leave active workspaces intact unless the user explicitly asks to move them.

---

## 6. Windows 11 Security & Privilege Compliance

1. **No UCPD / `UserChoice` Bypass**: Windows 11 protects `.pdf`, `.htm`, `http`, and `https` file/protocol defaults via cryptographic hashes and the `UCPD` kernel filter. Never attempt to crack or bypass `UserChoice` hashes.
   - Guide the user cleanly via `rundll32.exe shell32.dll,OpenAs_RunDLL <sample.pdf>` (for `.pdf`) and `ms-settings:defaultapps` (for browser defaults).
   - **Verification Note (Win11 24H2 / 25H2, Build 26100+)**: Check `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.pdf\UserChoiceLatest\ProgId` and `UrlAssociations\https\UserChoiceLatest\ProgId`, falling back to legacy `UserChoice` on older builds / Windows 10.
2. **No Silent UAC Bypass**: Clearly separate standard-user operations from elevated **Administrator PowerShell** commands provided transparently to the user.
