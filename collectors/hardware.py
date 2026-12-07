"""Tab 1: Hardware & Health Overview collector with root-cause diagnostic flags."""

from __future__ import annotations

from typing import Any

from .ps_runner import ensure_list, run_ps_json


def evaluate_hardware_findings(data: dict[str, Any]) -> list[dict[str, Any]]:
    """Generate structured diagnostic flags aligned with windows-pc-optimizer rules."""
    findings: list[dict[str, Any]] = []

    # 1. CPU throttling check
    for cpu in data.get("cpus", []):
        if cpu.get("throttlingSuspected"):
            findings.append(
                {
                    "id": "cpu_throttling",
                    "severity": "warning",
                    "category": "cpu",
                    "data": {
                        "name": cpu.get("name", ""),
                        "currentClockMHz": cpu.get("currentClockMHz"),
                        "maxClockMHz": cpu.get("maxClockMHz"),
                        "loadPct": cpu.get("loadPct"),
                    },
                }
            )

    # 2. RAM & Pagefile pressure
    mem = data.get("memory") or {}
    if mem.get("lowRamDevice"):
        findings.append(
            {
                "id": "low_ram",
                "severity": "warning",
                "category": "memory",
                "data": {
                    "totalGB": mem.get("totalGB"),
                    "solderedStatus": mem.get("solderedStatus"),
                },
            }
        )
    if mem.get("pagefilePressure"):
        findings.append(
            {
                "id": "pagefile_pressure",
                "severity": "warning",
                "category": "memory",
                "data": {
                    "virtualUsedGB": mem.get("virtualUsedGB"),
                    "totalGB": mem.get("totalGB"),
                    "memoryCompressionMB": mem.get("memoryCompressionMB"),
                },
            }
        )

    # 3. SMART Disk Health (never falsely report healthy!)
    for disk in data.get("physicalDisks", []):
        st = disk.get("smartStatus", "unknown")
        if st == "critical":
            findings.append(
                {
                    "id": "smart_critical",
                    "severity": "critical",
                    "category": "disk",
                    "data": {
                        "name": disk.get("friendlyName", ""),
                        "wearPct": disk.get("wearPct"),
                        "readErr": disk.get("readErrorsUncorrected"),
                        "writeErr": disk.get("writeErrorsUncorrected"),
                    },
                }
            )
        elif st == "warning":
            findings.append(
                {
                    "id": "smart_high_temp",
                    "severity": "warning",
                    "category": "disk",
                    "data": {
                        "name": disk.get("friendlyName", ""),
                        "temperatureC": disk.get("temperatureC"),
                    },
                }
            )
        elif st == "unknown":
            findings.append(
                {
                    "id": "smart_unknown",
                    "severity": "info",
                    "category": "disk",
                    "data": {
                        "name": disk.get("friendlyName", ""),
                        "busType": disk.get("busType", ""),
                        "reason": disk.get("smartReason", "counters_unavailable"),
                    },
                }
            )

    # 4. Volume low free space
    for vol in data.get("volumes", []):
        free_pct = vol.get("freePct")
        if free_pct is None:
            continue
        if free_pct < 10.0:
            findings.append(
                {
                    "id": "volume_critical_low",
                    "severity": "critical",
                    "category": "storage",
                    "data": {
                        "drive": vol.get("deviceId", ""),
                        "freeGB": vol.get("freeGB"),
                        "freePct": free_pct,
                    },
                }
            )
        elif free_pct < 15.0:
            findings.append(
                {
                    "id": "volume_low",
                    "severity": "warning",
                    "category": "storage",
                    "data": {
                        "drive": vol.get("deviceId", ""),
                        "freeGB": vol.get("freeGB"),
                        "freePct": free_pct,
                    },
                }
            )

    # 5. Windows Defender
    defender = data.get("defender") or {}
    if not defender.get("available"):
        findings.append(
            {
                "id": "defender_unknown",
                "severity": "info",
                "category": "security",
                "data": {},
            }
        )
    else:
        if defender.get("realTimeProtectionEnabled") is False:
            findings.append(
                {
                    "id": "defender_realtime_off",
                    "severity": "critical",
                    "category": "security",
                    "data": {},
                }
            )
        sig_age = defender.get("signatureAgeDays")
        if isinstance(sig_age, (int, float)) and sig_age > 7:
            findings.append(
                {
                    "id": "defender_stale_sig",
                    "severity": "warning",
                    "category": "security",
                    "data": {"signatureAgeDays": sig_age},
                }
            )

    # 6. GPU Driver age
    for gpu in data.get("gpus", []):
        age_years = gpu.get("ageYears")
        if isinstance(age_years, (int, float)) and age_years >= 1.5:
            findings.append(
                {
                    "id": "gpu_driver_old",
                    "severity": "info",
                    "category": "gpu",
                    "data": {
                        "name": gpu.get("name", ""),
                        "driverDate": gpu.get("driverDate"),
                        "ageYears": age_years,
                    },
                }
            )

    # 7. Uptime >= 7 days
    sys_info = data.get("system") or {}
    uptime = sys_info.get("uptimeDays")
    if isinstance(uptime, (int, float)) and uptime >= 7.0:
        findings.append(
            {
                "id": "high_uptime",
                "severity": "info",
                "category": "system",
                "data": {"uptimeDays": uptime},
            }
        )

    # 8. Power scheme balanced/saver on Modern Standby
    if sys_info.get("isBalancedOrSaver"):
        findings.append(
            {
                "id": "power_balanced",
                "severity": "info",
                "category": "tuning",
                "data": {"powerScheme": sys_info.get("powerScheme", "Balanced")},
            }
        )

    # 9. Edge background boost / auto-launch not locked down
    edge_pol = data.get("edgePolicy") or {}
    if edge_pol and not edge_pol.get("lockedDown"):
        findings.append(
            {
                "id": "edge_background_active",
                "severity": "info",
                "category": "tuning",
                "data": {
                    "autoLaunchTasksCount": edge_pol.get("autoLaunchTasksCount", 0),
                    "startupBoostBlocked": edge_pol.get("startupBoostBlocked", False),
                    "backgroundModeBlocked": edge_pol.get("backgroundModeBlocked", False),
                },
            }
        )

    return findings


def normalize_hardware_payload(raw: dict[str, Any]) -> dict[str, Any]:
    """Normalize array fields, enforce SMART non-misreporting, and attach findings."""
    raw["cpus"] = ensure_list(raw.get("cpus"))
    raw["gpus"] = ensure_list(raw.get("gpus"))
    raw["volumes"] = ensure_list(raw.get("volumes"))
    raw["physicalDisks"] = ensure_list(raw.get("physicalDisks"))

    mem = raw.get("memory") or {}
    mem["modules"] = ensure_list(mem.get("modules"))
    mem["pagefiles"] = ensure_list(mem.get("pagefiles"))
    raw["memory"] = mem

    # Enforce strict SMART non-misreporting invariant in Python as defense-in-depth
    for disk in raw["physicalDisks"]:
        has_counters = any(
            disk.get(k) is not None
            for k in (
                "wearPct",
                "temperatureC",
                "readErrorsUncorrected",
                "writeErrorsUncorrected",
            )
        )
        if not has_counters:
            disk["smartStatus"] = "unknown"

    raw["findings"] = evaluate_hardware_findings(raw)
    return raw


def collect_hardware() -> dict[str, Any]:
    """Run read-only hardware collector and return normalized JSON dict."""
    raw = run_ps_json("collect-hardware.ps1", timeout_sec=25)
    return normalize_hardware_payload(raw)


def format_hardware_text_summary(data: dict[str, Any]) -> str:
    """Compact text summary for model context (keeps conversation context small)."""
    sys_info = data.get("system") or {}
    cpus = data.get("cpus") or []
    mem = data.get("memory") or {}
    vols = data.get("volumes") or []
    disks = data.get("physicalDisks") or []
    defender = data.get("defender") or {}
    findings = data.get("findings") or []

    cpu_str = (
        f"{cpus[0].get('name', 'N/A')} ({cpus[0].get('currentClockMHz', 0)}/{cpus[0].get('maxClockMHz', 0)} MHz, 負載 {cpus[0].get('loadPct', 'N/A')}%)"
        if cpus
        else "N/A"
    )
    vol_str = ", ".join(
        f"{v.get('deviceId')} {v.get('freeGB')}/{v.get('sizeGB')} GB 可用 ({v.get('freePct')}%)"
        for v in vols
    )
    smart_str = ", ".join(
        f"{d.get('friendlyName')} [SMART: {d.get('smartStatus')}]" for d in disks
    )
    def_str = (
        f"即時防護={'開啟' if defender.get('realTimeProtectionEnabled') else '關閉'} (病毒碼 {defender.get('signatureAgeDays')} 天)"
        if defender.get("available")
        else "Unknown"
    )

    lines = [
        f"Windows 11 電腦儀表板（唯讀健康總覽）— {sys_info.get('manufacturer', '')} {sys_info.get('model', '')} / {sys_info.get('osCaption', '')}",
        f"- CPU：{cpu_str}",
        f"- RAM：已用 {mem.get('usedGB')}/{mem.get('totalGB')} GB ({mem.get('usedPct')}%)｜Memory Compression：{mem.get('memoryCompressionMB')} MB｜架構：{mem.get('solderedStatus')}",
        f"- 磁碟空間：{vol_str or 'N/A'}",
        f"- SSD / SMART：{smart_str or 'N/A'}",
        f"- Windows Defender：{def_str}",
        f"- 偵測到診斷項目：{len(findings)} 項（互動式細節請見電腦儀表板 UI）",
    ]
    return "\n".join(lines)
