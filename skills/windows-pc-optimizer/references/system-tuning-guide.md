# System Performance & Responsiveness Tuning Guide (Pillar B)

Cleaning junk reclaims disk space, but **real-world snappiness** comes from tuning memory behavior, power delivery, SSD maintenance, GPU drivers, and desktop UI responsiveness to match the machine's actual hardware.

> Always back up any modified registry key with `reg export` into `%USERPROFILE%\Documents\windows-pc-optimizer\backups\` first and show the 1-line `reg import` rollback command.

---

## 1. Memory & Browser Responsiveness (Highest Impact on `<= 8 GB` RAM)

1. **Browser Memory Saver (Chrome / Edge / Brave)**:
   - Chrome: open `chrome://settings/performance` -> enable **Memory Saver** and set intensity to **Maximum / High** (automatically sleeps idle tabs, frequently saving `500 MB–1.5 GB` RAM).
   - Verify **Graphics Acceleration** (`chrome://settings/system`) stays ON if the GPU driver is healthy.
2. **Startup Hygiene (All 5 Locations)**:
   - Audit `HKCU\Run`, `HKLM\Run`, `HKLM\WOW6432Node\Run`, and both `Startup` folders (`audit-hardware-and-perf.ps1` Section 11).
   - Remove auto-launchers for heavy Electron/chat apps (Notion, Discord, LINE, Slack) and browser pre-launchers so apps start only when opened.
   - Keep `SecurityHealth` (Defender) and audio drivers (`RtkAudUService`).
3. **Reversible Service Tuning**:
   - Set non-essential third-party or rarely used background services (e.g., remote desktop daemons, legacy SQL writers, unused Xbox/GameInput services, OEM care centers) to `Manual` rather than deleting them.
   - **Never** disable Windows `Memory Compression`, Windows Defender, audio, or OEM Fn-key hotkey services.

---

## 2. Power, Thermal & SSD Longevity

1. **Windows 11 Power Mode (Modern Standby `S0`)**:
   - On modern laptops where `powercfg /list` only shows Balanced/OEM schemes, guide the user to:
     `Settings -> System -> Power & battery -> Power mode` -> set **Plugged in** to **Best performance** (and keep **On battery** at **Balanced** or **Best power efficiency**).
2. **Verify SSD TRIM Is Active**:
   - `audit-hardware-and-perf.ps1` runs `fsutil behavior query DisableDeleteNotify`.
   - `NTFS DisableDeleteNotify = 0` means TRIM is **enabled** (healthy). If `1`, advise enabling TRIM in elevated PowerShell (`fsutil behavior set DisableDeleteNotify 0`) to prevent SSD write-speed degradation.
3. **Enable Windows Storage Sense (Prevent Future Junk Buildup)**:
   - Instead of only doing one-off manual cleanups, check Storage Sense status in Phase 1.
   - If disabled, recommend enabling `Settings -> System -> Storage -> Storage Sense` (auto-clean temporary files weekly/monthly; leave Downloads auto-delete **OFF** unless the user explicitly wants it).
4. **Limit Windows Update Delivery Optimization P2P Bandwidth**:
   - If the user has limited bandwidth or wants less background network/disk activity: `Settings -> Windows Update -> Advanced options -> Delivery Optimization` -> turn **Allow downloads from other PCs** OFF (or restrict to local network only).

---

## 3. Display, GPU & Desktop UX Responsiveness

1. **Clean Driver-Only GPU Updates**:
   - When GPU drivers are outdated *and* the user experiences UI stutter, hardware-acceleration glitches, or security/compatibility gaps, install the official standalone vendor driver (Intel / AMD / NVIDIA).
   - During custom installation on `<= 8 GB` RAM laptops, **uncheck bundled bloat** (background update assistants like Intel DSA, telemetry/improvement programs like Intel CIP, and unused developer SDKs) so only the core graphics driver is installed.
2. **Reduce GPU / RAM Visual Overhead (Low-RAM / iGPU Machines)**:
   - Back up first, then disable transparency and window minimize/maximize animations for snappier window switching:
     ```powershell
     Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -Value 0 -Type DWord
     Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name 'MinAnimate' -Value '0' -Type String
     ```
   - Reversible anytime via `Settings -> Accessibility -> Visual effects`.
3. **File Explorer Sidebar & Quick Access Hygiene**:
   - If the left navigation pane is cluttered with duplicate Desktop/Libraries/Control Panel entries or stale cloud shortcuts:
     - `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`: set `NavPaneShowAllFolders = 0` and `NavPaneShowLibraries = 0`.
     - `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer`: set `ShowFrequent = 0` so Quick Access (`Home`) displays only intentional pinned folders.
4. **Browser & File-Association Hygiene**:
   - Stop unwanted Microsoft Edge background pop-ups via official Enterprise Policies (`HKLM:\SOFTWARE\Policies\Microsoft\Edge`) without breaking WebView2 (see `bloatware-and-adware-catalog.md`).
   - Switch `.pdf` and `https` defaults cleanly via `OpenAs_RunDLL` / `ms-settings:defaultapps` and verify with `UserChoiceLatest\ProgId`.
