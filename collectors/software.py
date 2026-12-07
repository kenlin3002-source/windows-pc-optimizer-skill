"""Tab 4: Installed Software, Startup, Services, Scheduled Tasks & Shortcuts collector."""

from __future__ import annotations

from typing import Any

from .ps_runner import ensure_list, run_ps_json


def collect_software() -> dict[str, Any]:
    """Collect Win32/Store apps, startup entries, non-system services, tasks, and shortcuts."""
    raw = run_ps_json("collect-software.ps1", timeout_sec=35)
    raw["win32Apps"] = ensure_list(raw.get("win32Apps"))
    raw["storeApps"] = ensure_list(raw.get("storeApps"))
    raw["startupEntries"] = ensure_list(raw.get("startupEntries"))
    raw["services"] = ensure_list(raw.get("services"))
    raw["scheduledTasks"] = ensure_list(raw.get("scheduledTasks"))
    raw["shortcuts"] = ensure_list(raw.get("shortcuts"))
    return raw
