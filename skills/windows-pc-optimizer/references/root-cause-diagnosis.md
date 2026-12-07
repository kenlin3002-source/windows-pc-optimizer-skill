# Root-Cause Hardware & Performance Diagnosis Matrix

Always diagnose **why** a Windows PC feels slow before recommending fixes. Check **hardware health, thermals, and security** first—deleting temp files will not rescue a failing SSD, an overheating CPU, an active malware infection, or a machine thrashing on 8 GB of soldered RAM.

---

## 1. Bottleneck Identification Matrix

| Observed Telemetry (from `audit-hardware-and-perf.ps1`) | Root Bottleneck | Highest-Impact Remedies (In Order) |
| :--- | :--- | :--- |
| **Disk `HealthStatus != Healthy`**, SMART `Wear >= 80%`, `ReadErrorsUncorrected > 0`, or SSD `Temperature >= 65°C` | **Failing or Overheating Storage Drive** *(urgent hardware risk!)* | **STOP optimization immediately.** Advise backing up important data right away, checking laptop/case airflow, and planning drive replacement before doing heavy disk writes. |
| **CPU `CurrentClockSpeed << MaxClockSpeed` under load** (e.g., stuck at `0.4–0.8 GHz`) or high thermal zone reading | **Thermal or Power Throttling** | Advise checking fan dust/intake vents, power adapter wattage, thermal paste age, and power mode—software debloating alone will not fix thermal throttling. |
| **Defender `RealTimeProtectionEnabled = False`** (with no intentional third-party AV), outdated signatures (`> 7 days`), or unknown high-CPU/RAM unsigned processes | **Possible Malware / Unprotected System** | Run a Microsoft Defender Quick/Full scan (or Offline Scan) and update security intelligence before assuming lag is caused by bloatware. |
| **Total RAM `<= 8 GB`**, Free RAM `< 2 GB`, high `Memory Compression`, or `VirtualUsed > PhysicalRAM` | **RAM Exhaustion & SSD Swap Thrashing** *(most common cause on thin-and-light laptops)* | 1. Remove heavy startup auto-launchers (Electron apps, browser pre-launchers, chat apps).<br>2. Remove/disable background RAM hogs (Widgets, Phone Link, third-party AV nagware).<br>3. Enable browser **Memory Saver** (`chrome://settings/performance` -> High).<br>4. Set non-essential background services to `Manual`.<br>5. Check `Win32_PhysicalMemory`: if soldered (`LPDDR4X`/`LPDDR5`), inform the user RAM cannot be upgraded, making RAM hygiene permanently critical.<br>*(Note: **Never** disable `Memory Compression`—it reduces SSD swapping and is only a symptom of tight RAM.)* |
| **Boot disk `MediaType = HDD`** | **Mechanical Disk I/O Bottleneck** | No software tweak substitutes for an SSD. Recommend cloning OS to an NVMe/SATA SSD; meanwhile minimize startup I/O and background indexing. |
| **`C:` Free Space `< 15–20%`** (or `< 20 GB`) | **SSD Write Amplification & Starved Pagefile** | 1. Audit `AppData\Local` & `AppData\Roaming` (Electron `Service Worker\CacheStorage` can silently exceed 4–10 GB).<br>2. Clear `Temp`, orphaned web-installer caches, and confirmed Recycle Bin contents.<br>3. If a secondary partition (`D:`) is largely unused, relocate bulk media via verified copy. |
| **Dev workspaces inside `OneDrive` / Cloud Sync** (`node_modules`, `.git`, build caches) | **Continuous Cloud Sync I/O & CPU Thrashing** | Move code repositories out of cloud-synced folders to a clean local path (e.g., `D:\Projects\` or `C:\dev\`). |
| **GPU Driver outdated *and* user sees UI stutter, browser hardware-accel bugs, or security gaps** | **Stale Graphics Driver** | Update via official vendor standalone driver (Intel / AMD / NVIDIA) and **uncheck bundled telemetry, background assistants, and unneeded SDKs** during custom install. *(If the driver is stable and the system has no graphics/security issues, do not force unnecessary updates.)* |
| **Uptime `> 7 days`** with inflated `svchost` (`> 1.5 GB`) | **Fast Startup Kernel Accumulation** | Advise a genuine **Restart** (see Section 3 on Fast Startup trade-offs). |
| **Plugged-in Power Mode = Balanced / OEM Power Saver** | **Conservative CPU Boost Policy** | On Windows 11 Modern Standby (`S0`) laptops (where `powercfg /list` only shows Balanced/OEM), switch `Settings -> System -> Power & battery -> Power mode (Plugged in)` to **Best performance**. |

---

## 2. Hidden Electron & AppData Space Hogs to Always Check

Standard Windows Disk Cleanup misses these high-impact space consumers:

1. **Electron `Service Worker\CacheStorage`**:
   - Desktop Electron apps (e.g., Notion, Discord, Slack, Teams) store cached web bundles under `AppData\Roaming\<App>\Partitions\...\Service Worker` or `Cache`. These can balloon to **4–8+ GB**.
   - Safe to clear `Service Worker`, `Cache`, `Code Cache`, and `GPUCache` after closing the app while preserving `Network` / `Local Storage` so sign-in stays intact.
2. **Orphaned Web-Installer Extraction Caches**:
   - Examples: `C:\Autodesk` + `AppData\Local\Temp\odis_download_dest` / `odis_installer_dest` (often leaves **3–5 GB** even after uninstalling), or extracted driver caches under `C:\AMD`, `C:\NVIDIA`, `C:\Intel` (verify they are extraction caches before deleting).
3. **IDE & Developer Caches**:
   - `AppData\Local\Microsoft\vscode-cpptools` (IntelliSense `.ipch` files often reach **1–3 GB**; auto-rebuilt on demand).
   - `AppData\Local\pip\cache`, `AppData\Local\npm-cache`, `AppData\Local\NuGet`, Cargo/Gradle caches.
4. **Multiple Browser Profiles**:
   - Users often accumulate multiple Chrome/Edge/Brave profiles (`Default`, `Profile 1`, ...). Clearing only `Cache`, `Code Cache`, `GPUCache`, `GrShaderCache`, `DawnCache`, and `Service Worker\CacheStorage` across all profiles reclaims gigabytes with zero impact on bookmarks, passwords, extensions, or sessions.

---

## 3. Fast Startup Trade-Offs & File Explorer Clutter

### Fast Startup (Hybrid Shutdown)
- **How it works**: Clicking **Shut down** in Windows 10/11 hibernates the kernel session (`hiberfil.sys`) so cold boots are faster, whereas clicking **Restart** performs a full kernel reload.
- **Recommendation**: Do **not** blindly disable Fast Startup on laptops (users generally appreciate faster cold boots). Instead, recommend clicking **Restart** once every 1–2 weeks or after driver/cleanup changes. Only disable Fast Startup (`HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power\HiberbootEnabled = 0`) if the user suffers persistent dual-boot filesystem locks, wake-from-sleep bugs, or stuck driver states.

### File Explorer Sidebar Clutter
If a user reports a messy File Explorer navigation pane:
- `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`:
  - `NavPaneShowAllFolders = 0` removes duplicate `Desktop`, user-profile, `Control Panel`, and `Recycle Bin` clutter.
  - `NavPaneShowLibraries = 0` hides legacy `Libraries`.
- `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer`:
  - `ShowFrequent = 0` hides stale auto-suggested folders (such as moved/deleted cloud paths) so Quick Access (`Home`) displays only intentional pinned folders.
