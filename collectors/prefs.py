"""Plugin-scoped UI preferences persistence (strictly inside PLUGIN_DATA)."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ALLOWED_LANGS = ("zh-Hant", "en")
DEFAULT_PREFS = {"lang": "zh-Hant"}


class PrefsStore:
    """Stores only whitelisted UI preferences (language) inside PLUGIN_DATA."""

    def __init__(self, data_dir: Path | None, fallback_dir: Path) -> None:
        self.data_dir = data_dir
        self.fallback_dir = fallback_dir

    @property
    def path(self) -> Path:
        base = self.data_dir if self.data_dir is not None else self.fallback_dir
        return base / "ui_prefs.json"

    def load(self) -> dict[str, Any]:
        p = self.path
        if not p.is_file():
            return dict(DEFAULT_PREFS)
        try:
            raw = json.loads(p.read_text(encoding="utf-8"))
            lang = raw.get("lang") if isinstance(raw, dict) else None
            if lang in ALLOWED_LANGS:
                return {"lang": lang}
        except Exception:
            pass
        return dict(DEFAULT_PREFS)

    def save(self, lang: str) -> dict[str, Any]:
        if lang not in ALLOWED_LANGS:
            raise ValueError(f"Unsupported language: {lang}. Allowed: {ALLOWED_LANGS}")
        prefs = {"lang": lang}
        p = self.path
        p.parent.mkdir(parents=True, exist_ok=True)
        tmp = p.with_suffix(".tmp")
        tmp.write_text(json.dumps(prefs, ensure_ascii=False, indent=2), encoding="utf-8")
        tmp.replace(p)
        return prefs
