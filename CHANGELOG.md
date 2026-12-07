# Changelog

All notable changes to `windows-pc-optimizer` are documented in this file.

## [2.0.0] - 2026-12-08

### Added (Holistic 4-Pillar PC Optimization & Optional MCP Integration)
- **4-Pillar Holistic Architecture** in `SKILL.md`: evolved from a primarily cleanup-focused workflow into a complete Windows 11 optimization methodology covering **(1) Hardware, Thermal & Security Triage**, **(2) Root-Cause Cleanup & Debloating**, **(3) System Performance & UX Tuning**, and **(4) Proactive Storage Architecture**.
- **Optional `pc-dashboard` MCP Companion Integration**: `SKILL.md` now detects and pairs with `open_pc_dashboard` (deep-linking to `hardware`, `processes`, `storage`, `software`, and `handoff` tabs) when available, while maintaining 100% standalone CLI script fallback when no MCP server is installed.
- **New Reference — [`references/system-tuning-guide.md`](./skills/windows-pc-optimizer/references/system-tuning-guide.md)**: evidence-based Windows 11 tuning playbook covering Power Plans & Modern Standby, SSD TRIM & Storage Sense, Delivery Optimization P2P caps, visual effects/transparency tuning, browser Memory Saver & hardware acceleration, and clean OEM/GPU driver updates—plus an explicit *"Snake-Oil & Unsafe Tweaks"* reject list.
- **New Reference — [`references/storage-architecture-guide.md`](./skills/windows-pc-optimizer/references/storage-architecture-guide.md)**: proactive multi-partition storage planning (`C:` OS/Apps vs. `D:` Cold Data/Media), official Windows Known Folder relocation, SHA-256-verified `robocopy` migration patterns, File Explorer Quick Access hygiene, and safe Dev/ML cache offloading.
- **Read-Only Tuning Audit (Section 9B)** in `audit-hardware-and-perf.ps1`: added strictly read-only checks for SSD TRIM (`fsutil behavior query DisableDeleteNotify`), Windows Storage Sense policy state, and Delivery Optimization (`DODownloadMode` & `DoSvc`).

## [1.2.0] - 2026-12-08

### Added (Zero-Blind-Spot Scanning)
- **Complete 5-location startup audit** in `audit-hardware-and-perf.ps1`: added `HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run` plus User & All-Users `Startup` folders alongside `HKCU\Run` and `HKLM\Run` so 32-bit leftovers (e.g., `TeamsMachineUninstaller*`) and startup shortcuts never slip through.
- **Physical vs. Virtual GPU tagging** in `audit-hardware-and-perf.ps1`: explicitly labels `ROOT\DISPLAY\*` adapters as `Virtual` so ghost remote-desktop display drivers are immediately distinguished from physical `PCI\*` GPUs.
- **Deeper storage & orphaned updater visibility** in `audit-storage-and-bloat.ps1`: raised default `-TopCount` from `12` to `25`, added `AppData\Local\CrashDumps` reporting, and added a dedicated **Section 5B** listing all `*-updater` installer cache folders in `AppData\Local`.

## [1.1.2] - 2026-12-08

### Documentation
- Rewrote `README.md` opening section to lead directly with the four core safety and engineering differentiators (hardware/security triage first, CI-enforced AST read-only scripts, 3-tier approval gate & Never-Touch core, and real-world Windows 11 edge-case guardrails).
- Added a clear **Disclaimer** section to `README.md` covering read-only scripts, user review responsibility, and System Restore Points.

## [1.1.1] - 2026-12-07

### Fixed & Hardened
- **Relocated registry backups & manifest logs out of `%TEMP%`** to `%USERPROFILE%\Documents\windows-pc-optimizer\` (`backups\` and `logs\`) so Tier 1 Temp cleanup can never delete its own rollback files or audit logs; switched to a two-stage planned-then-actual manifest log.
- **Hardened GitHub Actions AST validation** (`.github/workflows/validate.yml`) to additionally block dynamic command invocations (`& $var`), file redirections (`FileRedirectionAst`), and dangerous `.NET`/COM write/delete/exec/download member calls (`InvokeMemberExpressionAst`).
- **Narrowed Tier 1 scope**: moved `Downloads` installers (`.exe`/`.msi`/`.msix`) to Tier 2 and added explicit guidance to confirm target apps/browsers are closed before clearing caches.
- **Clarified Quick Mode safety**: explicitly noted that all Core Safety Rules (`reg export`, Never-Touch list, and approval gate) still apply in Quick Mode.
- **Honest OS & SMART reporting**: scoped compatibility cleanly to tested Windows 11 (22H2–25H2, noting Windows 10 is untested), labeled unreadable SMART counters explicitly as `Unavailable / Unknown (NOT verified healthy)`, added `Get-ComputerRestorePoint` verification to Phase 0, and added a single-machine disclaimer to README benchmarks.

## [1.1.0] - 2026-12-07

### Added & Improved
- Moved Recycle Bin from Tier 1 to Tier 2 to protect users who stage temporary deletions there.
- Added mandatory `reg export` / `reg import` backup and rollback discipline before registry edits.
- Documented the Edge Enterprise Policy *"Managed by your organization"* side-effect with a 1-line rollback command.
- Generalized `SKILL.md` principles (explicitly protecting Windows `Memory Compression`, adding Quick Mode, multi-language response rule, `<SKILL_DIR>` path resolution, and Fast Startup trade-offs) and expanded multi-vendor OEM catalogs in `references/`.
- Added SSD SMART reliability (`Get-StorageReliabilityCounter`), CPU clock throttling, and Windows Defender (`Get-MpComputerStatus`) checks to `audit-hardware-and-perf.ps1`, plus a ReparsePoint-safe `.NET` walker in `audit-storage-and-bloat.ps1`.
- Added `.github/workflows/validate.yml` CI workflow and README badges.

## [1.0.0] - 2026-12-07

### Initial Release
- Created standard Agent Skills (`agentskills.io`) repository with 5-phase root-cause optimization workflow, 3 reference guides, and 3 strictly read-only PowerShell audit/verification scripts.
