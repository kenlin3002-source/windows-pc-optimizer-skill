"""Tab 2: Live Process Resource Monitor collector."""

from __future__ import annotations

from typing import Any

from .ps_runner import ensure_list, run_ps_json


def collect_processes(top_count: int = 20) -> dict[str, Any]:
    """Collect live CPU/RAM snapshot and top memory & CPU processes."""
    clamped = max(5, min(50, int(top_count)))
    raw = run_ps_json(
        "collect-processes.ps1",
        extra_args=["-TopCount", str(clamped)],
        timeout_sec=20,
    )
    raw["topMemory"] = ensure_list(raw.get("topMemory"))
    raw["topCpu"] = ensure_list(raw.get("topCpu"))
    return raw
