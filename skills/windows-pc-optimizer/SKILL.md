---
name: windows-pc-optimizer
description: >-
  Diagnoses hardware bottlenecks and safely optimizes Windows 11 PCs from the root cause.
  Use when a user reports a slow Windows 11 computer, wants to check hardware specs, SSD health, or disk structure,
  needs to remove bloatware, adware, nagware, or orphaned installers, wants to reclaim disk space
  and RAM, or wants to stop unwanted background apps and browser pop-ups safely without losing data.
license: MIT
compatibility: >-
  Designed and tested for Windows 11 (22H2–25H2); Windows 10 is untested. Requires Windows PowerShell 5.1+
  or PowerShell 7+. All bundled scripts are strictly read-only.
metadata:
  author: kenlin3002-source
  version: "1.2.0"
---

# Windows PC Optimizer (Root-Cause & Safety-First)

Optimize Windows PCs by diagnosing the **true hardware or system bottleneck first**, eliminating **adware, bloatware, and background hogs at their root source** (scheduled tasks, dual installs, startup entries, official policies), and enforcing **strict zero-data-loss guardrails** before modifying anything.

> Do **not** blindly apply generic debloat presets. Every machine has a different primary bottleneck (e.g., low RAM swap thrashing, failing/full SSD, thermal throttling, disabled security, outdated drivers, or OEM background schedulers).

---

## Operating Modes & Language

- **Response Language**: Always communicate with the user in the **user's conversation language** (even though this skill is authored in English).
- **Full Audit Mode (Default)**: When the user asks to speed up a slow PC or perform a full health/storage check, run the complete 5-phase workflow below.
- **Quick Mode**: When the user makes a narrow, single-purpose request (e.g., *"clear temp caches only"*, *"stop Edge pop-ups"*, or *"check SSD health"*), run only the relevant read-only check + approval gate instead of forcing all 5 phases. **All Core Safety Rules (`reg export` backup, Never-Touch list, and explicit user approval gate) still strictly apply.**
- **Script Path Resolution**: `<SKILL_DIR>` refers to the directory containing this `SKILL.md`. Resolve `<SKILL_DIR>` before running bundled scripts (never assume the user's current workspace is `<SKILL_DIR>`).

---

## Core Safety Rules (Non-Negotiable)

Before proposing or running any modifying command, read [Safety Guardrails](./references/safety-guardrails.md). Key invariants:

1. **Read-Only Audit First**: Never delete files, uninstall apps, or alter registry/services until you complete the audit and obtain explicit user approval.
2. **Restore Point & Registry Backups**: Before machine-wide service or registry changes, advise creating a System Restore Point (noting Windows often disables System Protection by default and enforces a 24-hour cooldown on `Checkpoint-Computer`) and verify creation via `Get-ComputerRestorePoint | Select-Object -Last 1` (explicitly warn the user if creation fails). Always run `reg export` into `%USERPROFILE%\Documents\windows-pc-optimizer\backups\` (**never** inside `%TEMP%`) before editing any registry key, and provide the `reg import` rollback command.
3. **Never-Touch System Core**: Never remove `Microsoft Edge WebView2`, Windows Defender / Security, audio or chipset drivers, OEM Fn-key hotkey utilities, Microsoft Store / WinGet, Visual C++ / .NET runtimes, language packs, or the Windows Component Store (`WinSxS`). Never disable Windows `Memory Compression`—it is a beneficial OS feature and serves only as a diagnostic signal of RAM pressure.
4. **Cloud / Sync-Root (`ReparsePoint`) Rule**: Never recursively delete cloud-synced or device-mounted folders (e.g., Phone Link `CrossDevice`, `OneDrive`, `Dropbox`, `Google Drive`) while their sync client is active—unlink or uninstall the sync provider first so no delete signal propagates to remote devices or cloud storage.
5. **Inspect Before Deleting App Data**: Always inspect subdirectories of creative, recording, or messaging apps for user-created exports/projects/chat databases before proposing deletion.
6. **Respect OS Security Boundaries**: Never bypass Windows 11 `UCPD` or `UserChoice` hashes. Use official Settings URIs (`ms-settings:defaultapps`), `OpenAs_RunDLL`, or official Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\...`), and hand off UAC-protected actions as transparent, reviewable Admin PowerShell snippets.

---

## 5-Phase Optimization Workflow

### Phase 0: Safety Checkpoint & Scope Alignment

- Clarify the user's immediate priority (reclaim space, reduce lag/RAM pressure, remove adware/pop-ups, or organize files across drives) and choose **Quick Mode** or **Full Audit Mode**.
- For registry, service, or system-level changes, remind the user to enable System Protection, create a System Restore Point, and verify it with `Get-ComputerRestorePoint | Select-Object -Last 1` (if creation fails or hits the 24-hour cooldown, notify the user clearly before proceeding; see [Safety Guardrails](./references/safety-guardrails.md)).

### Phase 1: Hardware, Health & Bottleneck Diagnosis (Read-Only)

Run the bundled read-only hardware, SMART health, thermal, Defender, and performance audit:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/audit-hardware-and-perf.ps1"
```

Analyze findings using [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md):
- **Hardware Health & Security First**: Check SSD SMART health / reliability counters (wear, temperature, read/write errors), CPU clock vs. max clock (thermal throttling), and Windows Defender status so a failing drive, overheating laptop, or malware infection is never misdiagnosed as bloatware.
- **RAM / Swap Pressure**: Check total RAM, module layout (detect soldered non-upgradeable RAM), free RAM, `Memory Compression` (signal only—never disable), and `Win32_PageFileUsage`. On low-RAM machines (`<= 8 GB`), eliminating background RAM hogs delivers the highest perceived speed gain.
- **Storage & Partition Imbalance**: Compare system volume (`C:`) free percentage against secondary drives/partitions, SSD vs. HDD boot media, and whether dev repositories (`node_modules`, `.git`) live inside cloud-synced folders.
- **Drivers & Power State**: Check GPU driver age (flag for update when stale *and* accompanied by UI stutter, hardware-acceleration issues, or security/compatibility needs) and power mode (Modern Standby `S0` vs. legacy power schemes).

### Phase 2: Deep Storage, Adware & Bloatware Audit (Read-Only)

Run the bundled read-only storage, app, shortcut, and scheduled-task audit:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/audit-storage-and-bloat.ps1"
```

Cross-reference findings with [Bloatware & Adware Catalog](./references/bloatware-and-adware-catalog.md) to uncover root causes static scripts miss:
- **Adware, Nagware & OEM Persistence**: Pre-installed AV nagware, OEM promo `.url` Start Menu links, and hidden OEM/browser scheduled tasks.
- **Dual Installations**: Catch apps installed twice (both Microsoft Store AppX and classic Win32 Desktop builds).
- **Hidden Cache Inflation**: Electron `Service Worker\CacheStorage` bloat, orphaned web-installer extraction caches, IDE precompiled caches, and multi-profile browser caches.
- **Orphaned Shortcuts & Empty Shells**: Detect `Broken=True` Start Menu `.lnk` entries and leftover directories in `Program Files`, `ProgramData`, and `AppData`.

### Phase 3: Mandatory 3-Tier User Approval Gate

Present a **folder/target-level summary** (never flood context with recursive per-file `-WhatIf` dumps) split into **three explicit tiers**:

| Tier | Category | Policy |
| :--- | :--- | :--- |
| **Tier 1 (Safe Rebuildable Junk & Caches)** | Temp directories (`%LOCALAPPDATA%\Temp`, `C:\Temp`), orphaned installer extraction caches of already-uninstalled apps, rebuildable app/browser caches (`Cache`, `Code Cache`, `GPUCache`, `Service Worker\CacheStorage`) | Safe to clean once approved; confirm target app/browser is closed first; never touches logins, bookmarks, or personal documents |
| **Tier 2 (User-Confirmed Removals & Tweaks)** | **Recycle Bin** (report exact GB first), **installers in `Downloads`** (`.exe`/`.msi`/`.msix`—may include offline or licensed packages), unused apps, adware/nagware, removable UWP/OEM apps, startup auto-launchers, background services, Edge policy lockdown, visual effects | Present numbered IDs (`B1`, `B2`, ...) so the user can approve selectively |
| **Tier 3 (Explicitly Protected)** | Personal media/documents/projects, cloud/device `ReparsePoint` mounts, active workspaces, system core (WebView2, Defender, audio, OEM Fn-key utilities, codecs) | Explicitly list what will **not** be deleted so the user has full confidence |

Wait for explicit user confirmation before modifying anything.

### Phase 4: Safe Staged Execution & Failure Handling

1. **Backup & Execution Manifest (Stored Outside `%TEMP%`)**:
   - Export any registry key before editing (`reg export`) into `%USERPROFILE%\Documents\windows-pc-optimizer\backups\` and show the corresponding `reg import` restore command.
   - Write the planned cleanup manifest into `%USERPROFILE%\Documents\windows-pc-optimizer\logs\` **before** executing, then append actual outcomes (freed size, skipped items, before/after free space) as steps complete so logs and backups survive Tier 1 Temp cleanup.
2. **User-Space Execution (Direct)**:
   - Confirm target apps/browsers are closed before clearing their caches (skip locked files gracefully if kept open).
   - Execute approved user-space cleanups, `HKCU\...\Run` removals, removable user AppX uninstalls, broken user shortcuts, and visual animation tweaks.
   - For sync apps (e.g., Phone Link / CrossDevice), uninstall sync packages **first**, confirm zero active sync processes and zero non-metadata files remain, then delete the empty mount folder.
3. **Machine-Wide / UAC-Protected Tasks (Transparent Admin Handoff)**:
   - Provide one clean, commented PowerShell block for an elevated terminal (`Win + X -> Terminal (Admin)`).
   - Wrap batch MSI uninstalls with a **60-second `WaitForExit` timeout** and vendor-specific flags (see [Bloatware & Adware Catalog](./references/bloatware-and-adware-catalog.md)) so hung installers never stall execution.
   - Lock down unwanted browser background launches via official Enterprise Policy keys + disabling auto-launch scheduled tasks (explicitly note the harmless *"Managed by your organization"* indicator and its rollback command).
4. **Partial Failure & Selective Rejection Policy**:
   - If the user declines specific items, skip them cleanly and proceed with approved items only.
   - If a single file is locked, UAC is declined, or an MSI times out, **never abort the whole session or silently retry destructive commands**—log the exact skipped item, explain why, and provide an optional manual/post-reboot follow-up step.
5. **Default Apps, Clean Driver Updates & File Moves**:
   - Guide `.pdf` / browser defaults via `OpenAs_RunDLL` or `ms-settings:defaultapps`.
   - For GPU driver updates, advise installing the official standalone driver while **unchecking bundled telemetry, background assistants, and unneeded SDKs**.
   - For cross-drive file moves, enforce `Copy -> Verify (SHA-256 or exact file count + total bytes) -> Delete Source`; deduplicate **only** on 100% identical SHA-256 hashes.

### Phase 5: Quantitative Post-Change Verification

Run the read-only verification script:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/verify-cleanup.ps1"
```

Report concrete before/after evidence:
- Volume free space (GB and %) delta and RAM/compression snapshot
- Broken shortcuts count (target: `0`), active startup entries, service states, and policy status
- Effective `.pdf` / `https` defaults (checking both `UserChoice` and Win11 24H2/25H2 `UserChoiceLatest\ProgId`)
- Integrity confirmation that protected directories and essential software remain intact
- Recommend a genuine Windows **Restart** (not Fast Startup Shutdown) so kernel, drivers, and services reset cleanly.

---

## Reference Materials

- [Safety Guardrails & Never-Touch List](./references/safety-guardrails.md) — Restore Point caveats, `reg export` backups, Never-Touch system core, ReparsePoint & SHA-256 rules.
- [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md) — Hardware bottleneck triage (SMART health, thermals, Defender, RAM/Memory Compression, SSD/partitions, drivers, Fast Startup).
- [Bloatware, Adware & Policy Catalog](./references/bloatware-and-adware-catalog.md) — Expandable OEM/adware catalog, safe vs. keep AppX list, Edge policy side-effects & rollback, MSI timeout patterns.
