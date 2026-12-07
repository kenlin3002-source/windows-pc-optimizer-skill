"""Tab 3: ReparsePoint-safe Storage & Cache Usage collector."""

from __future__ import annotations

from typing import Any

from .ps_runner import ensure_list, run_ps_json


def collect_storage(top_count: int = 15, max_seconds: int = 20) -> dict[str, Any]:
    """Collect volumes, AppData, Temp, Downloads, Recycle Bin, and rebuildable caches."""
    clamped_top = max(5, min(30, int(top_count)))
    clamped_sec = max(5, min(40, int(max_seconds)))
    raw = run_ps_json(
        "collect-storage.ps1",
        extra_args=["-TopCount", str(clamped_top), "-MaxSeconds", str(clamped_sec)],
        timeout_sec=clamped_sec + 15,
    )
    raw["volumes"] = ensure_list(raw.get("volumes"))
    raw["highlights"] = ensure_list(raw.get("highlights"))
    raw["rebuildableCaches"] = ensure_list(raw.get("rebuildableCaches"))
    for cache_item in raw["rebuildableCaches"]:
        cache_item["paths"] = ensure_list(cache_item.get("paths"))
    raw["appDataLocal"] = ensure_list(raw.get("appDataLocal"))
    raw["appDataRoaming"] = ensure_list(raw.get("appDataRoaming"))
    raw["userProfileFolders"] = ensure_list(raw.get("userProfileFolders"))
    raw["driveFolders"] = ensure_list(raw.get("driveFolders"))
    for df in raw["driveFolders"]:
        df["folders"] = ensure_list(df.get("folders"))
    raw["downloadFiles"] = ensure_list(raw.get("downloadFiles"))
    return raw
