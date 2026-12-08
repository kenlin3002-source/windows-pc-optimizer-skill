"""Automated protocol, safety, invariant, and live-collector tests for PC Dashboard MCP."""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

import server as mcp_server  # noqa: E402
from collectors import hardware as hw_mod  # noqa: E402
from collectors import prefs as prefs_mod  # noqa: E402
from collectors import software as sw_mod  # noqa: E402


class TestProtocolAndManifest(unittest.TestCase):
    def test_plugin_manifest_fields(self) -> None:
        manifest = json.loads((REPO_ROOT / "plugin.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["name"], "pc-dashboard")
        self.assertEqual(manifest["displayName"], "PC Health Dashboard")
        self.assertTrue((REPO_ROOT / manifest["logo"]).is_file())
        self.assertEqual(len(manifest["suggestedPrompts"]), 3)

    def test_mcp_initialize_and_capabilities(self) -> None:
        resp = mcp_server.process_jsonrpc_message(
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {"protocolVersion": "2025-11-25"},
            }
        )
        self.assertIsNotNone(resp)
        assert resp is not None
        res = resp["result"]
        self.assertEqual(res["protocolVersion"], "2025-11-25")
        self.assertIn("tools", res["capabilities"])
        self.assertIn("resources", res["capabilities"])

    def test_tools_list_entrypoints_and_app_only_visibility(self) -> None:
        resp = mcp_server.process_jsonrpc_message(
            {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}}
        )
        assert resp is not None
        tools = {t["name"]: t for t in resp["result"]["tools"]}
        self.assertIn("open_pc_dashboard", tools)

        open_meta = tools["open_pc_dashboard"]["_meta"]
        self.assertEqual(open_meta["ui"]["resourceUri"], "ui://pc-dashboard/app.html")
        eps = open_meta["com.google.antigravity/ui"]["entrypoints"]
        ep_types = {ep["type"]: ep["title"] for ep in eps}
        self.assertEqual(ep_types.get("global"), "電腦儀表板")
        self.assertEqual(ep_types.get("aux_pane"), "電腦儀表板")

        for app_only_name in (
            "get_hardware_overview",
            "get_process_monitor",
            "get_storage_audit",
            "get_software_and_background",
            "save_ui_prefs",
        ):
            self.assertIn(app_only_name, tools)
            self.assertEqual(
                tools[app_only_name]["_meta"]["ui"]["visibility"], ["app"]
            )

    def test_resource_html_single_file_and_csp_safe(self) -> None:
        resp = mcp_server.process_jsonrpc_message(
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "resources/read",
                "params": {"uri": "ui://pc-dashboard/app.html"},
            }
        )
        assert resp is not None
        contents = resp["result"]["contents"]
        self.assertEqual(len(contents), 1)
        item = contents[0]
        self.assertEqual(item["mimeType"], "text/html;profile=mcp-app")
        html = item["text"]
        size_bytes = len(html.encode("utf-8"))
        self.assertGreater(size_bytes, 100_000)
        self.assertLess(size_bytes, 10 * 1024 * 1024)
        self.assertIn("globalThis.__McpExtApps=", html)
        self.assertNotIn("/*__MCP_EXT_APPS_SDK__*/", html)
        # Strict CSP check: no external script/style/img/font links in bundled HTML
        self.assertIsNone(re.search(r"<script[^>]+src=", html, re.IGNORECASE))
        self.assertIsNone(re.search(r"<link[^>]+href=", html, re.IGNORECASE))
        self.assertIsNone(re.search(r"<img[^>]+src=['\"]https?://", html, re.IGNORECASE))
        raw_template = (REPO_ROOT / "ui" / "dashboard.html").read_text(encoding="utf-8")
        self.assertNotIn("https://", raw_template)
        self.assertNotIn("http://", raw_template)
        self.assertIn("hwNotesDetails", raw_template)
        self.assertIn("checkNeverTouch", raw_template)
        self.assertIn("【強制安全守則】", raw_template)


class TestSafetyAndInvariants(unittest.TestCase):
    def test_smart_unknown_never_falsely_healthy(self) -> None:
        mock_raw = {
            "system": {"uptimeDays": 2.0},
            "cpus": [
                {
                    "name": "Test CPU",
                    "currentClockMHz": 2400,
                    "maxClockMHz": 2400,
                    "loadPct": 20,
                    "throttlingSuspected": False,
                }
            ],
            "memory": {
                "totalGB": 16.0,
                "usedGB": 8.0,
                "freeGB": 8.0,
                "usedPct": 50.0,
                "virtualTotalGB": 20.0,
                "virtualUsedGB": 10.0,
                "memoryCompressionMB": 120.0,
                "pagefilePressure": False,
                "lowRamDevice": False,
                "solderedStatus": "upgradeable",
                "modules": [],
                "pagefiles": [],
            },
            "gpus": [],
            "volumes": [{"deviceId": "C:", "sizeGB": 500, "freeGB": 200, "freePct": 40.0}],
            "physicalDisks": [
                {
                    "friendlyName": "NVMe Behind VMD",
                    "busType": "RAID",
                    "osHealthStatus": "Healthy",
                    "smartStatus": "healthy",  # deliberately wrong to test defense-in-depth
                    "temperatureC": None,
                    "wearPct": None,
                    "readErrorsUncorrected": None,
                    "writeErrorsUncorrected": None,
                }
            ],
            "defender": {"available": True, "realTimeProtectionEnabled": True, "signatureAgeDays": 0},
        }
        norm = hw_mod.normalize_hardware_payload(mock_raw)
        self.assertEqual(norm["physicalDisks"][0]["smartStatus"], "unknown")
        finding_ids = [f["id"] for f in norm["findings"]]
        self.assertIn("smart_unknown", finding_ids)

    def test_tuning_findings_and_dual_install_detection(self) -> None:
        mock_hw = {
            "system": {"uptimeDays": 1.0, "powerScheme": "Balanced", "isBalancedOrSaver": True},
            "edgePolicy": {"startupBoostBlocked": False, "backgroundModeBlocked": False, "autoLaunchTasksCount": 2, "lockedDown": False},
            "cpus": [],
            "memory": {},
            "gpus": [],
            "volumes": [],
            "physicalDisks": [],
            "defender": {"available": True, "realTimeProtectionEnabled": True, "signatureAgeDays": 0},
        }
        norm = hw_mod.normalize_hardware_payload(mock_hw)
        fids = [f["id"] for f in norm["findings"]]
        self.assertIn("power_balanced", fids)
        self.assertIn("edge_background_active", fids)

        duals = sw_mod.detect_dual_installations(
            [{"name": "Dropbox", "sizeMB": 320.0}, {"name": "7-Zip 24.08 (x64)", "sizeMB": 5.0}],
            [{"name": "DropboxInc.Dropbox"}, {"name": "Microsoft.WindowsNotepad"}],
        )
        self.assertEqual(len(duals), 1)
        self.assertEqual(duals[0]["win32Name"], "Dropbox")
        self.assertEqual(duals[0]["storeName"], "DropboxInc.Dropbox")

    def test_prefs_store_persistence_and_validation(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            store = prefs_mod.PrefsStore(Path(td), Path(td))
            self.assertEqual(store.load(), {"lang": "en"})
            store.save("en")
            self.assertEqual(store.load(), {"lang": "en"})
            store.save("zh-Hant")
            self.assertEqual(store.load(), {"lang": "zh-Hant"})
            with self.assertRaises(ValueError):
                store.save("fr")

    def test_strict_read_only_static_audit(self) -> None:
        forbidden = [
            r"\bRemove-Item\b",
            r"\bClear-RecycleBin\b",
            r"\bStop-Service\b",
            r"\bSet-Service\b",
            r"\bDisable-ScheduledTask\b",
            r"\bUnregister-ScheduledTask\b",
            r"\bRemove-AppxPackage\b",
            r"\breg\s+delete\b",
            r"\breg\s+add\b",
            r"\bSet-ItemProperty\b",
            r"\bRemove-ItemProperty\b",
            r"\bStop-Process\b",
            r"\btaskkill\b",
        ]
        files_to_audit = (
            list((REPO_ROOT / "scripts").glob("*.ps1"))
            + list((REPO_ROOT / "collectors").glob("*.py"))
            + [REPO_ROOT / "server.py"]
        )
        for path in files_to_audit:
            text = path.read_text(encoding="utf-8")
            for pat in forbidden:
                self.assertIsNone(
                    re.search(pat, text, re.IGNORECASE),
                    f"Forbidden mutating pattern {pat} found in {path.name}",
                )

    def test_reparse_point_junction_skipped_in_storage_walker(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            real_dir = Path(td) / "real"
            real_dir.mkdir()
            (real_dir / "payload.bin").write_bytes(b"x" * 4096)

            target_dir = Path(td) / "target_outside"
            target_dir.mkdir()
            (target_dir / "big.bin").write_bytes(b"y" * 65536)

            junction = real_dir / "loop_junction"
            subprocess.run(
                ["cmd", "/c", "mklink", "/J", str(junction), str(target_dir)],
                check=True,
                capture_output=True,
            )

            ps_cmd = (
                f"$src = Get-Content -Raw '{REPO_ROOT / 'scripts' / 'collect-storage.ps1'}'; "
                "$sw = [System.Diagnostics.Stopwatch]::StartNew(); "
                "$deadlineMs = 10000; $script:partialScan = $false; "
                "$fnStart = $src.IndexOf('function Get-SafeFolderBytes'); "
                "$fnEnd = $src.IndexOf('function Convert-BytesToGB'); "
                "Invoke-Expression $src.Substring($fnStart, $fnEnd - $fnStart); "
                f"Get-SafeFolderBytes -LiteralPath '{real_dir}'"
            )
            res = subprocess.run(
                ["powershell.exe", "-NoProfile", "-Command", ps_cmd],
                check=True,
                capture_output=True,
                text=True,
            )
            counted = int(res.stdout.strip().splitlines()[-1])
            # Must count ONLY payload.bin (4096) and completely skip junction (65536)
            self.assertEqual(counted, 4096)


class TestLiveCollectorsSmoke(unittest.TestCase):
    def test_live_open_pc_dashboard_under_1mib(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            mcp_server.PREFS_STORE.data_dir = Path(td)
            res = mcp_server.dispatch_tool_call("open_pc_dashboard", {})
            self.assertFalse(res["isError"])
            sc = res["structuredContent"]
            self.assertIn("hardware", sc)
            hw = sc["hardware"]
            self.assertGreaterEqual(len(hw["cpus"]), 1)
            self.assertGreater(hw["memory"]["totalGB"], 0)
            self.assertGreaterEqual(len(hw["volumes"]), 1)
            payload_size = len(json.dumps(res, ensure_ascii=False).encode("utf-8"))
            self.assertLess(payload_size, 512 * 1024)

    def test_live_processes_storage_software(self) -> None:
        proc_res = mcp_server.dispatch_tool_call("get_process_monitor", {"topCount": 10})
        self.assertFalse(proc_res["isError"])
        self.assertGreaterEqual(len(proc_res["structuredContent"]["topMemory"]), 1)
        self.assertGreaterEqual(len(proc_res["structuredContent"]["topCpu"]), 1)

        st_res = mcp_server.dispatch_tool_call(
            "get_storage_audit", {"topCount": 8, "maxSeconds": 10}
        )
        self.assertFalse(st_res["isError"])
        self.assertTrue(st_res["structuredContent"]["reparsePointSafe"])
        self.assertGreaterEqual(len(st_res["structuredContent"]["volumes"]), 1)

        sw_res = mcp_server.dispatch_tool_call("get_software_and_background", {})
        self.assertFalse(sw_res["isError"])
        self.assertIn("counts", sw_res["structuredContent"])


if __name__ == "__main__":
    unittest.main()
