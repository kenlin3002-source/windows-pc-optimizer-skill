# Root-Cause Hardware & Performance Diagnosis Matrix

Always diagnose **why** a Windows PC feels slow before recommending fixes. Deleting 10 GB of temp files will not fix a machine thrashing on 8 GB of RAM, and disabling visual animations will not fix an HDD bottleneck or an overheating CPU.

---

## 1. Bottleneck Identification Matrix

| Observed Telemetry (from `audit-hardware-and-perf.ps1`) | Root Bottleneck | Highest-Impact Remedies (In Order) |
| :--- | :--- | :--- |
| **Total RAM `<= 8 GB`**, Free RAM `< 2 GB`, `Memory Compression > 300 MB`, or `PageFileUsage` high / `VirtualUsed > PhysicalRAM` | **RAM Exhaustion & SSD Swap Thrashing** *(most common cause on thin-and-light laptops)* | 1. Remove heavy startup auto-launchers (Electron apps like Notion/Discord/Slack, browser pre-launchers, chat apps).<br>2. Remove/disable background RAM hogs (Windows Widgets + WebView2 ~400 MB, Phone Link + CrossDevice ~350 MB, third-party AV nagware).<br>3. Enable browser **Memory Saver** (`chrome://settings/performance` -> High).<br>4. Disable non-essential background services (OEM care centers, remote desktop daemons, unused SQL/Xbox services).<br>5. Check `Win32_PhysicalMemory`: if soldered (`LPDDR4X`/`LPDDR5`, 8x1GB channels), inform the user RAM is **non-upgradeable**, making RAM hygiene permanently critical. |
| **Boot disk `MediaType = HDD`** | **Mechanical Disk I/O Bottleneck** | No software tweak substitutes for an SSD. Recommend cloning OS to an NVMe/SATA SSD; meanwhile disable Windows Search indexing on bulk folders and minimize startup I/O. |
| **`C:` Free Space `< 15–20%`** (or `< 20 GB`) | **SSD Write Amplification & Starved Pagefile** | 1. Audit `AppData\Local` & `AppData\Roaming` (Electron `Service Worker\CacheStorage` can silently exceed 4–10 GB!).<br>2. Clear `Temp`, orphaned installer caches (`C:\Autodesk`, `Temp\odis_download_dest`), and Recycle Bin.<br>3. If a secondary partition (`D:`) is nearly empty, relocate bulk media (`Videos`, `Downloads`, large archives) via verified copy to `D:`. |
| **Dev workspaces inside `OneDrive`** (`node_modules`, `.git`, build caches) | **Continuous Cloud Sync I/O & CPU Thrashing** | Move code repositories out of `OneDrive` to a clean local path (e.g., `D:\Projects\` or `C:\dev\`). |
| **GPU Driver Date `> 2 years old`** (e.g., factory OEM 2020 driver on Intel Iris Xe) | **Stale Graphics Driver** (janky scrolling, browser hardware-accel glitches, UI stutter) | Update via official vendor standalone driver (Intel / AMD / NVIDIA) and **uncheck bundled telemetry/assistant bloat** (e.g., Intel DSA, Intel CIP, SDKs) during custom install. |
| **Uptime `> 7 days`** with inflated `svchost` (`> 1.5 GB`) | **Fast Startup Kernel Accumulation** | Windows **Shut down** uses hybrid hibernation (Fast Startup) and does not flush kernel memory. Instruct the user to click **Restart** periodically. |
| **Plugged-in Power Mode = Balanced / OEM Power Saver** | **Aggressive CPU Frequency Throttling** | On Windows 11 Modern Standby (`S0`) laptops (where `powercfg /list` only shows Balanced/OEM), switch `Settings -> System -> Power & battery -> Power mode (Plugged in)` to **Best performance**. |

---

## 2. Hidden Electron & AppData Space Hogs to Always Check

Standard Windows "Disk Cleanup" misses these high-impact space consumers:

1. **Electron `Service Worker\CacheStorage`**:
   - Example: `AppData\Roaming\Notion\Partitions\notion\Service Worker` can balloon to **4–8 GB** while actual cloud notes take almost nothing.
   - Safe to clear `Service Worker`, `Cache`, `Code Cache`, `GPUCache` (after closing the app) while preserving `Network` / `Local Storage` so login remains intact.
2. **Orphaned Web-Installer Extraction Caches**:
   - `C:\Autodesk` + `AppData\Local\Temp\odis_download_dest` / `odis_installer_dest` (frequently leaves **3–5 GB** behind even after Autodesk software is uninstalled!).
   - `C:\AMD`, `C:\NVIDIA`, `C:\Intel` extraction folders (verify they are installer caches before deleting).
3. **IDE & Dev Caches**:
   - `AppData\Local\Microsoft\vscode-cpptools` (IntelliSense `.ipch` precompiled headers often reach **1–3 GB**; safely auto-rebuilt when opening C/C++ projects).
   - `AppData\Local\pip\cache`, `AppData\Local\npm-cache`, `AppData\Local\NuGet`.
4. **Multiple Browser Profiles**:
   - Users often accumulate 3–6 Chrome/Edge profiles (`Default`, `Profile 1`, `Profile 27`, ...). Clearing only `Cache`, `Code Cache`, `GPUCache`, and `Service Worker\CacheStorage` across all profiles typically reclaims **2–6 GB** with zero impact on bookmarks, passwords, extensions, or logins.

---

## 3. File Explorer UX & Navigation Clutter

Users who complain their PC feels "messy" often also have cluttered File Explorer navigation panes:
- Check `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`:
  - `NavPaneShowAllFolders = 1` dumps duplicate `Desktop`, `Music`, `Control Panel`, `Recycle Bin`, and user-profile folders into the sidebar. Setting it to `0` (and `NavPaneShowLibraries = 0`) restores a clean Windows 11 sidebar.
- Check `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer`:
  - `ShowFrequent = 0` hides stale auto-suggested folders (like moved/deleted OneDrive paths) so Quick Access (`Home`) shows only intentional pinned folders.
