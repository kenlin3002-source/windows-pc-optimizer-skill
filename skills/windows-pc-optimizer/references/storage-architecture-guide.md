# Proactive Storage Architecture & File Organization Guide (Pillar C)

A truly optimized PC doesn't just delete temporary files—it **organizes storage intentionally** so the OS drive (`C:`) stays fast, cloud sync stops thrashing the CPU, and personal/project files are effortless to find.

> **Proactive Trigger**: Whenever Phase 1 / Phase 2 reveals (a) an underutilized secondary drive/partition (`D:` with `> 70%` free while `C:` holds bulk media/downloads), (b) developer repositories inside cloud-synced folders (`OneDrive`/`Dropbox`), or (c) cluttered `Downloads`/`Desktop`/`Documents` directories, **proactively propose a clean storage architecture plan**—don't wait for the user to think of it!

---

## 1. Partition-Aware Layout Strategy (`C:` vs. `D:`)

When a machine has both an OS partition (`C:`) and a data partition/drive (`D:`):

| Drive | Role | Target Free Space | What Belongs Here |
| :--- | :--- | :--- | :--- |
| **`C:` (OS & Apps)** | Fast OS, installed software, pagefile, active caches | Keep **`>= 35–40%` free** for healthy NVMe wear-leveling and virtual memory headroom | Windows, `Program Files`, user app settings, temporary caches |
| **`D:` (Data & Work)** | Clean, structured personal data & local dev workspaces | Flexible (scales cleanly) | `D:\Projects\` (code repos), `D:\Study\` or `D:\Work\` (categorized courses/documents), `D:\Media\` (bulk videos/photos), `D:\Assets\` |

---

## 2. Cloud-Sync Boundary Design (`OneDrive` / `Dropbox` / `Google Drive`)

1. **Move Dev Repositories Out of Cloud Sync**:
   - Code projects containing `node_modules`, `.venv`, `.git`, or build artifacts generate tens of thousands of small-file writes that cause cloud sync clients to thrash CPU and disk continuously.
   - Recommend moving code repositories to a dedicated local folder (e.g., `D:\Projects\` or `C:\dev\`) and relying on **Git** for backup/version control instead of OneDrive.
2. **Respect Active Workspaces & Shared Folders**:
   - Before relocating any folder inside `OneDrive` or `Documents`, check whether an active IDE/agent conversation or family/team sync depends on that path—explicitly ask or leave active cloud-shared folders intact unless the user approves moving them.

---

## 3. Content-Aware Classification & Zero-Loss Relocation

When the user approves organizing scattered files (`Downloads`, `Videos`, `Documents`):

1. **Inspect Before Classifying**:
   - Never guess a file's subject from cryptic names (e.g., `13.pdf`, `HW3.pdf`, `final.pdf`)—inspect metadata or first-page text when safe/available, or group uncertain files into an explicit `To_Review` folder for the user.
   - Leave actively needed installers (e.g., a freshly downloaded GPU driver) in `Downloads` until installed.
2. **Enforce Copy -> Verify -> Delete Source (Cross-Drive Safety)**:
   - For large folders across drives (`C:` -> `D:`): use `robocopy <src> <dst> /E /COPY:DAT /R:2 /W:2`, verify `$LASTEXITCODE -lt 8` AND `DestFileCount -eq SrcFileCount` AND `DestTotalBytes -eq SrcTotalBytes` before removing `<src>`.
   - For individual documents/media: `Copy-Item` -> verify `SHA-256(src) -eq SHA-256(dst)` -> remove `<src>`.
3. **Strict SHA-256 Deduplication**:
   - Only remove a duplicate copy (e.g., `Report.docx` vs. `Report (1).docx` across `Downloads` and `OneDrive`) when **SHA-256 hashes match 100%**.
   - If hashes differ, **preserve both** (place older edits into an `Archive` / `Old_Versions` subfolder).
4. **Update File Explorer Quick Access (`Home`)**:
   - After creating the clean `D:` hierarchy, unpin stale/moved paths and pin the new top-level folders (e.g., `D:\Work`, `D:\Projects`) via `Shell.Application` `InvokeVerb("pintohome")` so the user can jump straight to their organized folders in one click.
