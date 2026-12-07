---
name: windows-pc-optimizer
description: >-
  Diagnoses hardware bottlenecks and safely optimizes Windows 10/11 PCs from the root cause.
  Use when a user reports a slow Windows computer, wants to check hardware specs or disk structure,
  needs to remove bloatware, adware, nagware, or orphaned installers, wants to reclaim disk space
  and RAM, or wants to stop unwanted background apps and browser pop-ups safely without losing data.
license: MIT
compatibility: Windows 10 or Windows 11 with Windows PowerShell 5.1+ or PowerShell 7+. All bundled scripts are strictly read-only.
metadata:
  author: ting-lin
  version: "1.0.0"
---

# Windows PC Optimizer (Root-Cause & Safety-First)

Optimize Windows 10/11 machines by diagnosing the **true hardware or system bottleneck first**, eliminating **adware, bloatware, and background hogs at their root source** (scheduled tasks, dual installs, startup entries, official policies), and enforcing **strict zero-data-loss guardrails** before modifying anything.

> Do **not** blindly apply generic debloat presets. Every machine has a different primary bottleneck (e.g., soldered 8 GB RAM swap thrashing vs. near-full SSD vs. outdated GPU driver vs. OEM promo schedulers).

---

## Core Safety Rules (Non-Negotiable)

Before proposing or running any modifying command, read [Safety Guardrails](./references/safety-guardrails.md). Key invariants:

1. **Read-Only Audit First**: Never delete files, uninstall apps, or alter registry/services until you complete the audit and obtain explicit user approval.
2. **Restore Point & Reversibility**: Remind the user to create a System Restore Point before machine-wide service or registry changes. Prefer reversible `Manual` service startup and official Group Policy keys over ripping out OS files.
3. **Never-Touch System Core**: Never remove `Microsoft Edge WebView2`, Windows Defender (`SecurityHealth`/`WinDefend`), audio drivers, OEM Fn-key hotkey utilities (e.g., Acer `QASvc`/Quick Access), Microsoft Store / WinGet frameworks, Visual C++ / .NET runtimes, language packs, or Windows Component Store (`WinSxS`).
4. **Cloud / Sync-Root (`ReparsePoint`) Rule**: Never recursively delete `CrossDevice` (Phone Link), `OneDrive`, `Dropbox`, or `Google Drive` folders while their sync client is active—unlink/uninstall the sync app first so no delete signal propagates to the user's phone or cloud storage.
5. **Inspect Before Deleting App Data**: Always inspect subdirectories of creative, recording, or user-data folders (e.g., CapCut, OBS, DaVinci) for exported user media (`Videos/`, `Drafts/`, `Projects/`) before proposing deletion.
6. **Respect OS Security Boundaries**: Never bypass Windows 11 `UCPD` or `UserChoice` hashes. Use official Settings URIs (`ms-settings:defaultapps`), `OpenAs_RunDLL`, or official Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\...`), and hand off UAC-protected actions as transparent, reviewable Admin PowerShell snippets.

---

## 5-Phase Optimization Workflow

### Phase 0: Safety Checkpoint & Scope Alignment

- Clarify the user's immediate priority (e.g., free disk space first, stop lag/RAM pressure, remove adware/pop-ups, or organize files across drives).
- If modifying system services or registry keys, advise creating a Windows System Restore Point (`Checkpoint-Computer` or `sysdm.cpl`) first.

### Phase 1: Hardware & Root-Cause Bottleneck Diagnosis (Read-Only)

Run the bundled read-only hardware and performance audit script:

```powershell
powershell -ExecutionPolicy Bypass -File "./scripts/audit-hardware-and-perf.ps1"
```

Analyze the output using [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md):
- **RAM / Swap Pressure**: Check total RAM, module layout (detect soldered LPDDR4X/LPDDR5 with no upgrade slots), free RAM, `Memory Compression`, and `Win32_PageFileUsage`. On `<= 8 GB` systems, freeing 1.5–2.5 GB of background RAM yields the single largest speed gain.
- **Storage & Partition Imbalance**: Compare `C:` free percentage against secondary partitions/drives (`D:`), SSD health (`NVMe` vs. `HDD`), and whether dev projects (`node_modules`, `.git`) live inside OneDrive.
- **Driver Age & Power State**: Flag GPU drivers older than 2 years and verify power mode (Modern Standby `S0` power mode vs. legacy power schemes).
- **Live Resource Hogs**: Identify top RAM/CPU consumers, startup entries (`HKCU`/`HKLM` Run), and running non-Microsoft services.

### Phase 2: Deep Storage, Adware & Bloatware Audit (Read-Only)

Run the bundled read-only storage and bloatware scanner:

```powershell
powershell -ExecutionPolicy Bypass -File "./scripts/audit-storage-and-bloat.ps1"
```

Cross-reference findings with [Bloatware & Adware Catalog](./references/bloatware-and-adware-catalog.md) to surface root causes static scripts miss:
- **Adware & OEM Promo Roots**: Pre-installed AV nagware (`McAfee WebAdvisor`, `NortonInstaller`), Start Menu `.url` promo links (`Agoda`, `Booking.com`, OEM landing links), and hidden OEM scheduled tasks (`\CareCenter\...`, `EdgeAutoLaunch`).
- **Dual Installations**: Catch apps installed **twice** (both Microsoft Store AppX and classic Win32 Desktop copies—e.g., Dropbox, Roblox, LINE).
- **Hidden Cache Inflation**: Electron `Service Worker\CacheStorage` bloat (Notion, Discord, Slack), orphaned web-installer caches (`C:\Autodesk`, `Temp\odis_download_dest`), Recycle Bin, `vscode-cpptools`, and browser profile caches (`Cache`, `Code Cache`, `GPUCache`).
- **Orphaned Shortcuts & Empty Shells**: Detect `Broken=True` Start Menu `.lnk` entries and leftover folders in `Program Files`, `ProgramData`, and `AppData`.

### Phase 3: Mandatory 3-Tier User Approval Gate

Present findings in **three explicit tiers** before executing any change:

| Tier | Category | Policy |
| :--- | :--- | :--- |
| **Tier 1 (Safe Junk & Caches)** | Temp files, orphaned installer caches, Recycle Bin (confirm nothing needed), rebuildable app/browser caches (`Cache`, `Code Cache`, `Service Worker\CacheStorage`), completed `.exe`/`.msi` installers | Safe to clean once approved; never touches logins, bookmarks, or personal documents |
| **Tier 2 (User-Confirmed Removals & Tweaks)** | Unused apps, adware/nagware, removable Windows/OEM AppX bloat, startup auto-launchers, non-essential background services, Edge policy lockdown, visual animations | Present numbered IDs (`B1`, `B2`, ...) so the user can approve selectively |
| **Tier 3 (Explicitly Protected)** | Personal videos/documents/projects, cloud/phone `ReparsePoint` mounts, active workspaces, system core (WebView2, Defender, audio, Fn keys, media player if needed) | Explicitly list what will **not** be deleted so the user has full confidence |

Wait for explicit user confirmation of the approved items.

### Phase 4: Safe Staged Execution

1. **User-Space Cleanup (Direct)**:
   - Remove approved user-space caches, startup `HKCU\...\Run` entries, removable user AppX packages, broken user shortcuts, and visual animation keys (`EnableTransparency`, `MinAnimate`).
   - For app removals with user media (e.g., video editors), back up or confirm deletion explicitly first.
   - For cloud/phone sync apps (`Microsoft.YourPhone`, `MicrosoftWindows.CrossDevice`), uninstall the sync packages **first**, confirm zero sync processes and zero non-shortcut files remain, then delete the empty mount folder.
2. **Machine-Wide / UAC-Protected Tasks (Transparent Admin Handoff)**:
   - Provide one clean, commented PowerShell block for the user to run in an **elevated PowerShell** window (`Win + X -> Terminal (Admin)`).
   - Wrap MSI uninstall calls in a **60-second `WaitForExit` timeout** and include vendor-specific properties (see [Bloatware & Adware Catalog](./references/bloatware-and-adware-catalog.md)) so hung installers never stall the script.
   - Lock down unwanted Microsoft Edge pop-ups via official Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\Microsoft\Edge`) + disabling `*EdgeAutoLaunch*` scheduled tasks—never break WebView2.
3. **Default Apps & Clean Driver Updates**:
   - Guide `.pdf` / browser default changes via `rundll32.exe shell32.dll,OpenAs_RunDLL` or `ms-settings:defaultapps`.
   - For GPU driver updates, direct the user to the official vendor standalone driver and explicitly advise **unchecking bundled telemetry, control panels, and background assistants** (e.g., Intel DSA, Intel CIP, SDKs) on RAM-constrained machines.
4. **Safe Cross-Drive File Organization (Optional)**:
   - Always use `Copy -> Verify (SHA-256 hash or exact file count + total bytes) -> Delete Source`. Deduplicate **only** when SHA-256 hashes match 100%.

### Phase 5: Quantitative Post-Change Verification

Run the read-only verification script:

```powershell
powershell -ExecutionPolicy Bypass -File "./scripts/verify-cleanup.ps1"
```

Report concrete before/after evidence:
- `C:` / `D:` free space (GB and %) delta
- Remaining broken shortcuts (target: `0`) and unwanted promo links (target: `0`)
- Active startup items, stopped/manual services, and Edge policy status
- Default `.pdf` / `https` check using **both** `UserChoice` and Windows 11 24H2/25H2 `UserChoiceLatest\ProgId`
- Integrity check confirming protected user directories and essential software remain intact
- Advise a genuine Windows **Restart** (not Fast Startup Shutdown) so kernel, drivers, services, and memory compression fully reset.

---

## Reference Materials

- [Safety Guardrails & Never-Touch List](./references/safety-guardrails.md) — Mandatory data-protection rules, OS boundaries, and cloud/ReparsePoint safety.
- [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md) — How to map hardware telemetry to the highest-impact optimizations.
- [Bloatware, Adware & Policy Catalog](./references/bloatware-and-adware-catalog.md) — Known adware roots, safe vs. keep UWP lists, Edge lockdown policies, and MSI timeout patterns.
