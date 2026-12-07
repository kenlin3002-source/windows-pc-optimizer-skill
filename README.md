# Windows PC Optimizer — Agent Skill

[![Validate Skill & Read-Only Scripts](https://github.com/kenlin3002-source/windows-pc-optimizer-skill/actions/workflows/validate.yml/badge.svg)](https://github.com/kenlin3002-source/windows-pc-optimizer-skill/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Agent Skills Spec](https://img.shields.io/badge/Agent%20Skills-agentskills.io-green.svg)](https://agentskills.io)

**A safety-hardened, holistic 4-pillar Windows 11 optimization Agent Skill (`SKILL.md`)** built for Antigravity, Claude Code, Cursor, Codex, and GitHub Copilot. *(Designed and tested for Windows 11 22H2–25H2; Windows 10 is untested.)*

Most "Windows debloat" prompts and scripts only delete files or blindly flip registry keys. **`windows-pc-optimizer` v2.0** treats PC optimization as a complete system-health discipline—built around **4 Holistic Pillars**, an **optional `pc-dashboard` MCP visual companion**, and **CI-verified read-only safety**:

- **Pillar 1 — Hardware, Thermal & Security Triage**: Checks SSD SMART reliability (explicitly reporting `Unknown` when unreadable), CPU clock throttling, SSD TRIM, Windows Defender status, and RAM/virtual commit pressure *before* attributing lag to software bloat.
- **Pillar 2 — Root-Cause Cleanup & Debloating**: Uncovers persistence layers standard cleaners miss (5-location startups, non-System32 services, scheduled tasks, `*-updater` caches, Electron bloat, OEM adware) behind a strict **3-Tier Approval Gate** and **Hard Never-Touch Core**.
- **Pillar 3 — System Performance & UX Tuning**: Safely tunes Windows 11 responsiveness—Power Plan & Modern Standby hygiene, Storage Sense automation, Delivery Optimization P2P caps, visual effects vs. battery, browser Memory Saver, and clean GPU driver upgrades—without snake-oil tweaks.
- **Pillar 4 — Proactive Storage Architecture**: Diagnoses unbalanced multi-partition layouts (e.g., cramped `C:` + empty `D:`) and guides safe, SHA-256-verified cold-data offloading, Windows Known Folder relocation, and File Explorer Quick Access hygiene.
- **Optional `pc-dashboard` MCP Companion**: Automatically pairs with the `pc-dashboard` MCP server (`open_pc_dashboard`) for live visual diagnostics and interactive handoffs—while remaining **100% standalone via bundled read-only PowerShell scripts** when no MCP server is installed.
- **CI-Scanned Read-Only Bundled Scripts**: Every bundled PowerShell script is scanned on `windows-latest` via [GitHub Actions PowerShell AST checks](./.github/workflows/validate.yml) (blocking modifying cmdlets, dynamic `& $var` calls, file redirections, dangerous `.NET`/COM write methods, and network calls)—read-only by automated verification, not just promise.

---

## Philosophy: Root-Cause First, Never Blind Debloat

Most "one-click Windows debloat" scripts blindly run static presets that either miss the real cause of lag or break Windows features (like WebView2, Store dependencies, or laptop Fn keys).

**`windows-pc-optimizer`** supports both **Quick Mode** (for narrow requests like *"clear temp caches"* or *"stop Edge pop-ups"*) and **Full 5-Phase Audit Mode**:

1. **Phase 0 — Safety Checkpoint**: Advises enabling System Protection, creating a System Restore Point (noting Windows' 24-hour cooldown), verifying creation with `Get-ComputerRestorePoint`, and establishing protected data boundaries.
2. **Phase 1 — Hardware, SMART Health & Bottleneck Diagnosis**: Checks SSD SMART reliability/temperature (marking unavailable counters explicitly as `Unknown`), CPU clock throttling, and Windows Defender health *first* so a failing drive, overheating laptop, or malware infection is never misdiagnosed as bloatware—then identifies the true primary bottleneck (e.g., soldered `<= 8 GB` RAM swap pressure vs. full `C:` partition vs. outdated GPU driver).
3. **Phase 2 — Deep Storage, Adware & Ghost Footprint Audit**: Uncovers root persistence layers that standard tools miss—AV nagware, OEM `.url` promo links, hidden OEM scheduled tasks, dual Store + Desktop installs, Electron `Service Worker\CacheStorage` bloat (4+ GB), orphaned web-installer caches, and broken Start Menu shortcuts.
4. **Phase 3 — Mandatory 3-Tier Approval Gate**: Separates findings into **Tier 1 (Safe Rebuildable Caches/Temp)**, **Tier 2 (User-Confirmed: Recycle Bin, `Downloads` Installers, Unused Apps, Adware, Services, Policies)**, and **Tier 3 (Explicitly Protected Personal Data & System Core)** before touching anything.
5. **Phase 4 & 5 — Safe Staged Execution & Quantitative Verification**: Runs `reg export` backups and writes two-stage manifest logs under `%USERPROFILE%\Documents\windows-pc-optimizer\` (outside `%TEMP%` so Temp cleanup never deletes backups or logs), hands off UAC tasks as transparent 60s-timeout-guarded Admin PowerShell blocks, verifies cross-drive moves via SHA-256, and confirms `0` broken shortcuts, exact GB freed, and Windows 11 24H2/25H2 `UserChoiceLatest` compliance.

---

## Security & Trust Model

- **CI-Scanned Read-Only Scripts**: Every script in `skills/windows-pc-optimizer/scripts/` is automatically scanned on every push by [GitHub Actions](./.github/workflows/validate.yml) using PowerShell's AST parser for file modifications, registry writes, service/process control, file redirections (`>` / `>>`), dynamic invocations (`& $var`), dangerous `.NET`/COM write methods, and network calls.
- **Never-Touch System Core**: Explicitly protects `Microsoft Edge WebView2`, Windows Defender, Windows `Memory Compression`, audio/chipset drivers, OEM Fn-key hotkey utilities, Microsoft Store / WinGet, Visual C++ / .NET runtimes, language packs, codecs, and `WinSxS`.
- **Cloud & Media Protection**: Detects `ReparsePoint` mounts (`CrossDevice` / Phone Link, OneDrive, Dropbox) so sync clients are unlinked before cleanup, and inspects creative/recording app directories for exported user media before proposing removal.
- **OS Security Compliance**: Uses official Microsoft Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\Microsoft\Edge`—with clear notice of the harmless *"Managed by your organization"* label and 1-line rollback), `OpenAs_RunDLL`, and Settings URIs instead of bypassing Windows 11 UCPD protections.

---

## Example Diagnostic Output & Result

```text
=== 1. SYSTEM & MEMORY SUMMARY ===
Model            : Thin-and-Light Laptop (11th Gen i5, NVMe SSD)
OS               : Windows 11 Home (Build 26200)
Physical RAM     : 7.8 GB total | 1.98 GB free
Virtual Commit   : 8.15 GB used / 12.55 GB total
[DIAGNOSTIC FLAG] <= 8 GB RAM detected: memory pressure & swap hygiene is likely primary bottleneck.
[DIAGNOSTIC FLAG] Committed virtual memory exceeds physical RAM (active pagefile pressure).
```

| Metric | Before | After Verified Cleanup & Restart |
| :--- | ---: | ---: |
| **`C:` Free Space** | 92.9 GB (39.0%) | **153.8 GB (64.6%)** *(+60.9 GB)* |
| **Free Physical RAM** | 1.98 GB | **2.81 GB** *(Commit below physical RAM)* |
| **Broken / Promo Shortcuts** | 14+ | **0** |
| **Background `msedge` Processes** | 5 | **0** *(WebView2 intact)* |
| **GPU Driver** | 2020-10-28 | **2026-11-24** *(driver-only, zero telemetry)* |

*Note: Single-machine example; actual results vary by hardware, installed software, and workload.*

---

## Repository Structure

Follows the [Agent Skills open specification](https://agentskills.io) with progressive disclosure:

```text
windows-pc-optimizer-skill/
├── .github/workflows/validate.yml                # CI: SKILL.md schema + hardened AST read-only check
├── CHANGELOG.md                                  # Release history
├── README.md
├── LICENSE
├── .gitignore
└── skills/
    └── windows-pc-optimizer/
        ├── SKILL.md                              # Core instructions & YAML frontmatter (v2.0.0)
        ├── references/
        │   ├── safety-guardrails.md              # Restore Point, reg export/import, Never-Touch & ReparsePoint rules
        │   ├── root-cause-diagnosis.md           # SMART, thermal, Defender, RAM/Compression & Fast Startup matrix
        │   ├── bloatware-and-adware-catalog.md   # Expandable OEM/adware catalog, Edge policy rollback & MSI timeouts
        │   ├── system-tuning-guide.md            # Power/Standby, TRIM, Storage Sense, Delivery Opt, UI & GPU tuning
        │   └── storage-architecture-guide.md     # C:/D: partition layout, Known Folders, SHA-256 moves & Quick Access
        └── scripts/
            ├── audit-hardware-and-perf.ps1       # Read-only Phase 1 hardware, SMART, Defender, TRIM & perf audit
            ├── audit-storage-and-bloat.ps1       # Read-only Phase 2 ReparsePoint-safe storage/bloat/shortcut audit
            └── verify-cleanup.ps1                # Read-only Phase 5 quantitative post-change verifier
```

---

## Installation

### Option 1: Agent Skills CLI (`npx skills`)
Works with Claude Code, Cursor, Codex, GitHub Copilot, and compatible runtimes:

```bash
npx skills add kenlin3002-source/windows-pc-optimizer-skill
```

### Option 2: Antigravity (Global Install)
Clone or copy `skills/windows-pc-optimizer/` into your global Antigravity skills folder:

```powershell
$dest = "$env:USERPROFILE\.gemini\config\skills\windows-pc-optimizer"
Copy-Item ".\skills\windows-pc-optimizer" -Destination $dest -Recurse -Force
```

### Option 3: Project / Workspace Scoped
Copy `skills/windows-pc-optimizer/` into `.agents/skills/windows-pc-optimizer/` inside any workspace.

---

## Usage Examples

Once installed, prompt your AI agent in any language (the agent will respond in your language):

- *"Check my PC's hardware bottlenecks, SSD health, TRIM, and storage layout—I want my laptop to run faster safely."*
- *"Audit my Windows 11 PC for adware, bloatware, and hidden caches, then give me a tiered cleanup plan."*
- *"Tune Windows 11 power, Storage Sense, and visual settings for my 8 GB laptop without breaking anything."*
- *"My `C:` drive is cramped while `D:` is mostly empty—help me safely reorganize my folders and offload cold data with SHA-256 verification."*
- *"Quick mode: stop Microsoft Edge from popping up and opening my PDFs without breaking WebView2."*

---

## Acknowledgements & Inspiration

Safety boundaries and best practices in this skill are informed by:
- [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat) — safe UWP keep-list boundaries and reversible debloat philosophy.
- [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil) — Restore Point discipline and conservative Laptop/Desktop service defaults.
- [Agent Skills Open Standard (agentskills.io)](https://agentskills.io) — portable `SKILL.md` format and progressive disclosure design.

---

## Disclaimer

All scripts bundled in this repository are strictly read-only. Any system modification, software removal, or registry change is proposed dynamically by your AI agent and executed only after your explicit approval. Always review generated commands carefully, create a Windows System Restore Point before applying system-level changes, and maintain backups of important data. Provided "as is" under the MIT License—use at your own discretion.

---

## License

[MIT](./LICENSE)
