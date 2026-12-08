"""Safe, read-only PowerShell subprocess runner with UTF-8 JSON parsing."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any

SCRIPTS_DIR = Path(__file__).resolve().parent.parent / "scripts"


def ensure_list(val: Any) -> list[Any]:
    """Normalize PowerShell ConvertTo-Json single-object vs array ambiguity."""
    if val is None:
        return []
    if isinstance(val, list):
        return val
    return [val]


def run_ps_json(
    script_name: str,
    extra_args: list[str] | None = None,
    timeout_sec: int = 30,
) -> dict[str, Any]:
    """Execute a bundled read-only PowerShell script and parse its JSON output."""
    script_path = SCRIPTS_DIR / script_name
    if not script_path.is_file():
        raise FileNotFoundError(f"Collector script not found: {script_path}")

    cmd = [
        "powershell.exe",
        "-NoProfile",
        "-NonInteractive",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        str(script_path),
    ]
    if extra_args:
        cmd.extend(extra_args)

    creationflags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    proc = subprocess.run(
        cmd,
        capture_output=True,
        timeout=timeout_sec,
        creationflags=creationflags,
    )
    stdout = proc.stdout.decode("utf-8", errors="replace").strip()
    stderr = proc.stderr.decode("utf-8", errors="replace").strip()

    if not stdout:
        raise RuntimeError(
            f"Collector {script_name} returned empty output (rc={proc.returncode}): {stderr[:400]}"
        )

    # Guard against any stray leading warning line before JSON object
    json_start = stdout.find("{")
    if json_start == -1:
        raise RuntimeError(
            f"Collector {script_name} did not output JSON (rc={proc.returncode}): {stdout[:300]}"
        )
    data = json.loads(stdout[json_start:])
    if not isinstance(data, dict):
        raise RuntimeError(f"Collector {script_name} returned non-object JSON")
    return data
