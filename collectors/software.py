"""Tab 4: Installed Software, Startup, Services, Scheduled Tasks & Shortcuts collector."""

from __future__ import annotations

import re
from typing import Any

from .ps_runner import ensure_list, run_ps_json

_NON_ALNUM_RE = re.compile(r"[^a-z0-9]+")


def _norm_app_token(name: str) -> str:
    """Extract normalized product key to detect Store AppX + Win32 dual installations."""
    low = name.lower()
    # Strip common Store package publisher prefixes like "DropboxInc.Dropbox" or "SpotifyAB.SpotifyMusic"
    if "." in low and " " not in low:
        low = low.split(".")[-1]
    # Remove common suffixes
    for suffix in ("desktop", "for windows", "x64", "x86", "music", "app"):
        low = low.replace(suffix, "")
    return _NON_ALNUM_RE.sub("", low)


def detect_dual_installations(
    win32_apps: list[dict[str, Any]], store_apps: list[dict[str, Any]]
) -> list[dict[str, Any]]:
    """Find apps present as both Win32 Desktop and Microsoft Store AppX packages."""
    known_keywords = (
        "dropbox",
        "spotify",
        "itunes",
        "roblox",
        "line",
        "telegram",
        "whatsapp",
        "discord",
        "slack",
        "zoom",
        "notion",
    )
    win32_by_key: dict[str, list[dict[str, Any]]] = {}
    for w in win32_apps:
        wname = str(w.get("name") or "")
        tok = _norm_app_token(wname)
        if len(tok) >= 4:
            win32_by_key.setdefault(tok, []).append(w)
        for kw in known_keywords:
            if kw in wname.lower():
                win32_by_key.setdefault(kw, []).append(w)

    duals: list[dict[str, Any]] = []
    seen_pairs: set[tuple[str, str]] = set()
    for s in store_apps:
        sname = str(s.get("name") or "")
        stok = _norm_app_token(sname)
        matched: list[dict[str, Any]] = []
        if stok in win32_by_key:
            matched.extend(win32_by_key[stok])
        for kw in known_keywords:
            if kw in sname.lower() and kw in win32_by_key:
                matched.extend(win32_by_key[kw])
        for w in matched:
            wname = str(w.get("name") or "")
            pair = (wname, sname)
            if pair in seen_pairs:
                continue
            seen_pairs.add(pair)
            duals.append(
                {
                    "win32Name": wname,
                    "win32SizeMB": w.get("sizeMB"),
                    "storeName": sname,
                }
            )
    return duals


def collect_software() -> dict[str, Any]:
    """Collect Win32/Store apps, startup entries, non-system services, tasks, and shortcuts."""
    raw = run_ps_json("collect-software.ps1", timeout_sec=35)
    raw["win32Apps"] = ensure_list(raw.get("win32Apps"))
    raw["storeApps"] = ensure_list(raw.get("storeApps"))
    raw["startupEntries"] = ensure_list(raw.get("startupEntries"))
    raw["services"] = ensure_list(raw.get("services"))
    raw["scheduledTasks"] = ensure_list(raw.get("scheduledTasks"))
    raw["shortcuts"] = ensure_list(raw.get("shortcuts"))
    duals = detect_dual_installations(raw["win32Apps"], raw["storeApps"])
    raw["dualInstalls"] = duals
    counts = raw.get("counts") or {}
    counts["dualInstalls"] = len(duals)
    raw["counts"] = counts
    return raw
