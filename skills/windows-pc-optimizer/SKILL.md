---
name: windows-pc-optimizer
description: >-
  Holistic, root-cause-first Windows 11 PC optimization skill covering hardware/security triage,
  safe bloatware and adware removal, system performance and UX tuning, proactive storage
  architecture, and optional integration with the pc-dashboard MCP. Use when a user reports a
  slow Windows 11 PC, wants to check hardware specs/SSD health, remove adware or bloatware,
  tune RAM/power/startup/browser performance, or organize disk storage safely without data loss.
license: MIT
compatibility: >-
  Designed and tested for Windows 11 (22H2–25H2); Windows 10 is untested. Requires Windows
  PowerShell 5.1+ or PowerShell 7+. Works standalone via bundled read-only scripts, and optionally
  integrates with the pc-dashboard MCP server when installed.
metadata:
  author: kenlin3002-source
  version: "2.0.0"
---

# Windows PC Optimizer (Holistic, Root-Cause & Safety-First)

Optimize Windows 11 PCs holistically across **four engineering pillars**—not just deleting files:
1. **Hardware, Thermal & Security Triage** (rule out failing SSDs, thermal throttling, or disabled AV first)
2. **Root-Cause Cleanup & Debloating** (adware, dual installs, Electron caches, orphaned updaters/shortcuts)
3. **System Performance & UX Tuning** (RAM/browser memory, power mode, SSD TRIM, Storage Sense, clean drivers, File Explorer UX)
4. **Proactive Storage Architecture** (partition balancing `C:` vs. `D:`, pulling dev repos out of cloud sync, SHA-256 file organization & Quick Access pins)

---

## Operating Modes, Language & Optional `pc-dashboard` MCP

- **Response Language**: Always respond in the **user's conversation language** (even though this skill is authored in English).
- **Full Audit Mode (Default)**: For general *"make my PC faster / check my computer"* requests, run the 5-phase workflow covering all four pillars.
- **Quick Mode**: For targeted requests (*"clear temp caches"*, *"stop Edge pop-ups"*, *"organize my files"*), run only the relevant read-only check + approval gate. **All Core Safety Rules (`reg export` backup, Never-Touch list, and user approval gate) still strictly apply.**
- **Optional Visual Companion (`pc-dashboard` MCP)**:
  - **If `open_pc_dashboard` is available**: Offer or invoke `open_pc_dashboard(tab="hardware" | "processes" | "storage" | "software" | "handoff", lang="zh-Hant" | "en")` so the user can inspect live metrics visually without flooding chat context. When the user hands off checked items from the dashboard's `handoff` tab, automatically enter **Quick Mode** scoped strictly to those items (avoid redundant full re-scans unless targeted follow-up is needed).
  - **If `pc-dashboard` is NOT installed**: Seamlessly fall back to the bundled read-only CLI scripts below with zero dependencies.
- **Script Path Resolution**: `<SKILL_DIR>` is the directory containing this `SKILL.md`. Resolve `<SKILL_DIR>` before invoking scripts.

---

## Core Safety Rules (Non-Negotiable)

Before proposing or executing any modifying command, read [Safety Guardrails](./references/safety-guardrails.md):

1. **Read-Only Audit First**: Never delete files, uninstall apps, or alter registry/services/settings until you complete the audit and receive explicit user approval.
2. **Restore Point & Registry Backups (Outside `%TEMP%`)**: Before system-level registry/service changes, advise enabling System Protection, creating a Restore Point (noting the 24-hour `Checkpoint-Computer` cooldown), and verifying via `Get-ComputerRestorePoint | Select-Object -Last 1`. Always run `reg export` into `%USERPROFILE%\Documents\windows-pc-optimizer\backups\` (**never** `%TEMP%`) before editing any registry key and provide the `reg import` rollback command.
3. **Never-Touch System Core**: Never remove `Microsoft Edge WebView2`, Windows Defender, audio/chipset drivers, OEM Fn-key utilities, Microsoft Store/WinGet, Visual C++/.NET runtimes, language packs, codecs, or `WinSxS`. Never disable Windows `Memory Compression` (beneficial OS feature; diagnostic signal only).
4. **Cloud / Sync-Root (`ReparsePoint`) Rule**: Never recursively delete cloud-synced or device-mounted folders (`CrossDevice`/Phone Link, `OneDrive`, `Dropbox`, `Google Drive`) while their sync client is active—unlink/uninstall sync first.
5. **Inspect Before Deleting App Data**: Always inspect subdirectories of creative, recording, or messaging apps for user exports/projects/chat databases before proposing removal.
6. **Respect OS Security Boundaries**: Never bypass Windows 11 `UCPD` or `UserChoice` hashes. Use official Settings URIs, `OpenAs_RunDLL`, or official Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\...`), and provide transparent Admin PowerShell snippets for UAC-protected actions.

---

## 5-Phase Holistic Optimization Workflow

### Phase 0: Safety Checkpoint & Scope Alignment

- Clarify the user's goal (speed/RAM, cleanup, system tuning, storage organization, or full health check) and select **Full Audit Mode** or **Quick Mode**.
- If `open_pc_dashboard` is available and the user wants a visual overview, open the dashboard; otherwise proceed directly with Phase 1 CLI scripts.
- Remind the user to verify/create a System Restore Point before machine-wide changes (see [Safety Guardrails](./references/safety-guardrails.md)).

### Phase 1: Hardware, Health & Tuning Readiness Audit (Read-Only)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/audit-hardware-and-perf.ps1"
```

Analyze using [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md):
- **Health & Security First**: Check SSD SMART reliability (`Unknown` when unreadable—never assume healthy), SSD TRIM status, CPU clock throttling, and Windows Defender health.
- **RAM & Swap Pressure**: Detect soldered/low RAM (`<= 8 GB`), `Memory Compression` (signal only), pagefile pressure, and all **5 startup locations** (`HKCU\Run`, `HKLM\Run`, `HKLM\WOW6432Node\Run`, User & All-Users Startup folders).
- **Drivers, Power & Maintenance**: Distinguish `Physical` vs. `Virtual` GPUs (catching ghost remote-desktop adapters), check power mode, Storage Sense status, and Delivery Optimization P2P state.

### Phase 2: Deep Storage, Adware & Structure Audit (Read-Only)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/audit-storage-and-bloat.ps1"
```

Cross-reference [Bloatware & Adware Catalog](./references/bloatware-and-adware-catalog.md) and [Storage Architecture Guide](./references/storage-architecture-guide.md):
- Catch AV nagware, OEM promo `.url` links, hidden OEM/browser scheduled tasks, dual Store+Desktop installs, Electron `Service Worker\CacheStorage` bloat, `CrashDumps`, `*-updater` caches, and broken shortcuts.
- Identify **storage architecture opportunities**: empty secondary partition (`D:`), dev repos trapped in OneDrive, or cluttered `Downloads`/`Videos` ready for clean classification.

### Phase 3: Mandatory 3-Tier User Approval Gate

Present a **folder/action-level summary** (never recursive `-WhatIf` dumps) split into three tiers across all applicable pillars:

| Tier | Scope | Policy |
| :--- | :--- | :--- |
| **Tier 1 (Safe Rebuildable Caches)** | Temp directories, orphaned installer caches of uninstalled apps, `CrashDumps`, `*-updater` caches, rebuildable app/browser caches (`Cache`, `Code Cache`, `GPUCache`, `Service Worker\CacheStorage`) | Safe once approved; confirm target app/browser is closed first; never touches logins or personal files |
| **Tier 2 (User-Confirmed Actions)** | **Recycle Bin** (report GB), **`Downloads` installers**, unused apps/adware, removable UWP/OEM apps, startup items, background services, **System Tuning tweaks** (Edge policy, visual effects, Storage Sense, Explorer sidebar), **Storage Moves** (`C:` -> `D:` layout) | Numbered IDs (`B1`, `B2`, ...) for selective user approval |
| **Tier 3 (Explicitly Protected)** | Personal media/documents/projects, cloud/device `ReparsePoint` mounts, active workspaces, system core (WebView2, Defender, `Memory Compression`, audio, OEM Fn keys, codecs) | Explicitly list what remains untouched |

Wait for explicit user confirmation before executing.

### Phase 4: Safe Staged Execution (Across All 3 Action Pillars)

Write the **planned manifest** to `%USERPROFILE%\Documents\windows-pc-optimizer\logs\` before executing, export registry backups to `...\backups\`, then execute approved items cleanly (skipping locked/declined items without aborting the session):

- **Pillar A — Cleanup & Root-Cause Debloating**: Clean approved user-space caches/apps/shortcuts directly; hand off UAC tasks (Win32/MSI with 60s `WaitForExit` timeout, `ProgramData` ads, services, scheduled tasks, Edge Enterprise Policy with *"Managed by your organization"* notice + rollback) as one transparent Admin PowerShell block.
- **Pillar B — System Performance & UX Tuning** ([System Tuning Guide](./references/system-tuning-guide.md)): Apply approved power mode, SSD TRIM, Storage Sense, Delivery Optimization, Chrome/Edge Memory Saver, clean driver-only GPU updates (unchecking bundled telemetry/assistants), visual effects, `.pdf`/`https` defaults (`OpenAs_RunDLL`), and File Explorer sidebar cleanup.
- **Pillar C — Proactive Storage Architecture** ([Storage Architecture Guide](./references/storage-architecture-guide.md)): Relocate approved bulk media/courses/dev repos from `C:` or cloud sync to `D:` using `Copy -> Verify (SHA-256 or exact file count + bytes) -> Delete Source`, deduplicate strictly on 100% SHA-256 matches, and pin clean top-level folders to Quick Access.

### Phase 5: Quantitative Post-Change Verification

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>/scripts/verify-cleanup.ps1"
```

Report before/after evidence (volume free space delta, RAM/compression, `0` broken shortcuts, `HKCU\Run`, Edge policy & Win11 `UserChoiceLatest` defaults, GPU driver status, protected paths intact), append final results to the manifest log, and recommend a genuine **Restart** (not Fast Startup Shutdown).

---

## Reference Materials

- [Safety Guardrails & Never-Touch List](./references/safety-guardrails.md) — Restore Point caveats, `reg export`/`import`, Never-Touch core, `ReparsePoint` & SHA-256 rules.
- [Root-Cause Diagnosis Matrix](./references/root-cause-diagnosis.md) — Hardware bottleneck triage (SMART, thermals, Defender, RAM/`Memory Compression`, SSD, Fast Startup).
- [Bloatware, Adware & Policy Catalog](./references/bloatware-and-adware-catalog.md) — Expandable OEM/adware catalog, safe vs. keep AppX list, Edge policy rollback, MSI timeout patterns.
- [System Performance & UX Tuning Guide](./references/system-tuning-guide.md) — Memory Saver, power modes, SSD TRIM, Storage Sense, Delivery Optimization, clean GPU updates, Explorer UX.
- [Storage Architecture & Organization Guide](./references/storage-architecture-guide.md) — `C:`/`D:` partition layout, cloud-sync boundaries, content-aware sorting, SHA-256 moves & Quick Access pins.
