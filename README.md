# Windows PC Optimizer — Agent Skill

An open-standard **Agent Skill** (`SKILL.md`) that teaches AI coding assistants (Antigravity, Claude Code, Cursor, Codex, GitHub Copilot) how to **diagnose hardware bottlenecks first** and **safely optimize Windows 10/11 PCs from the root cause**—without breaking OS components or risking user data.

---

## Philosophy: Root-Cause First, Never Blind Debloat

Most "one-click Windows debloat" scripts blindly run static presets that either miss the real cause of lag or break Windows features (like WebView2, Store dependencies, or laptop Fn keys).

**`windows-pc-optimizer`** follows a strict **5-phase engineering workflow**:

1. **Phase 0 — Safety Checkpoint**: Advises creating a System Restore Point and establishes protected data boundaries before touching anything.
2. **Phase 1 — Hardware & Bottleneck Diagnosis**: Identifies the *actual* limiting factor (e.g., soldered `<= 8 GB` RAM swap thrashing, SSD fullness / partition imbalance, 5-year-old OEM GPU drivers, or dev repos trapped inside OneDrive).
3. **Phase 2 — Deep Storage, Adware & Ghost Footprint Audit**: Uncovers root persistence layers that standard cleanup tools miss—OEM `.url` promo links, hidden OEM scheduled tasks, dual Store + Desktop installs, Electron `Service Worker\CacheStorage` bloat (4+ GB), orphaned web-installer caches, and broken Start Menu shortcuts.
4. **Phase 3 — Mandatory 3-Tier Approval Gate**: Separates findings into **Tier 1 (Safe Junk/Caches)**, **Tier 2 (User-Confirmed Removals & Tweaks)**, and **Tier 3 (Explicitly Protected Personal Data & System Core)** before running any modifying action.
5. **Phase 4 & 5 — Safe Staged Execution & Quantitative Verification**: Handles user-space tasks directly, generates transparent timeout-guarded Admin PowerShell commands for UAC-protected tasks, enforces SHA-256 verification for cross-drive file moves, and verifies `0` broken shortcuts, exact GB freed, and Windows 11 24H2/25H2 `UserChoiceLatest` compliance.

---

## Security & Trust Model

- **100% Read-Only Bundled Scripts**: Every script in `skills/windows-pc-optimizer/scripts/` is **strictly read-only**. There are zero hidden deletion, registry-edit, or service-disabling payloads inside the repository.
- **Never-Touch System Core**: Explicitly protects `Microsoft Edge WebView2`, Windows Defender, audio/hardware drivers, OEM Fn-key utilities, Microsoft Store / WinGet, Visual C++ / .NET runtimes, language packs, codecs, and the Windows Component Store (`WinSxS`).
- **Cloud & Media Protection**: Detects `ReparsePoint` mounts (`CrossDevice` / Phone Link, OneDrive, Dropbox) so sync clients are unlinked before cleanup, and inspects creative/recording app directories for exported user media before proposing removal.
- **OS Security Compliance**: Uses official Microsoft Enterprise Policy keys (`HKLM:\SOFTWARE\Policies\Microsoft\Edge`), `OpenAs_RunDLL`, and Settings URIs rather than bypassing Windows 11 UCPD or `UserChoice` protections.

---

## Repository Structure

Follows the [Agent Skills open specification](https://agentskills.io) with progressive disclosure:

```text
windows-pc-optimizer-skill/
├── README.md
├── LICENSE
├── .gitignore
└── skills/
    └── windows-pc-optimizer/
        ├── SKILL.md                              # Core instructions & YAML frontmatter
        ├── references/
        │   ├── safety-guardrails.md              # Never-touch boundaries, ReparsePoint & SHA-256 rules
        │   ├── root-cause-diagnosis.md           # Hardware bottleneck -> action decision matrix
        │   └── bloatware-and-adware-catalog.md   # Adware roots, UWP keep-list, Edge policy & MSI timeout guide
        └── scripts/
            ├── audit-hardware-and-perf.ps1       # Read-only Phase 1 hardware/RAM/driver/service audit
            ├── audit-storage-and-bloat.ps1       # Read-only Phase 2 storage/app/shortcut/task audit
            └── verify-cleanup.ps1                # Read-only Phase 5 quantitative post-change verifier
```

---

## Installation

### Option 1: Agent Skills CLI (`npx skills`)
Works with Claude Code, Cursor, Codex, GitHub Copilot, and compatible runtimes:

```bash
npx skills add <your-github-username>/windows-pc-optimizer-skill
```

### Option 2: Antigravity (Global Install)
Copy `skills/windows-pc-optimizer/` into your global Antigravity skills folder:

```powershell
# PowerShell
$dest = "$env:USERPROFILE\.gemini\config\skills\windows-pc-optimizer"
Copy-Item ".\skills\windows-pc-optimizer" -Destination $dest -Recurse -Force
```

### Option 3: Project / Workspace Scoped
Copy `skills/windows-pc-optimizer/` into `.agents/skills/windows-pc-optimizer/` inside any workspace.

---

## Usage Examples

Once installed, simply prompt your AI agent naturally:

- *"Check my PC's hardware bottlenecks and storage layout—I want my laptop to run faster safely."*
- *"Audit my Windows 11 PC for adware, bloatware, and hidden caches, then give me a tiered cleanup plan."*
- *"Microsoft Edge keeps popping up and opening my PDFs—lock down its background auto-launch without breaking WebView2."*

---

## Acknowledgements & Inspiration

Safety boundaries and best practices in this skill are informed by:
- [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat) — safe UWP keep-list boundaries and reversible debloat philosophy.
- [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil) — Restore Point discipline and conservative Laptop/Desktop service defaults.
- [Agent Skills Open Standard (agentskills.io)](https://agentskills.io) — portable `SKILL.md` format and progressive disclosure design.

---

## License

[MIT](./LICENSE)
