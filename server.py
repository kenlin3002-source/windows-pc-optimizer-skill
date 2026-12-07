#!/usr/bin/env python3
"""Windows 11 PC Health & Hardware/Software Dashboard MCP App Server.

Zero-dependency pure-Python stdio JSON-RPC 2.0 MCP server strictly enforcing a
100% read-only OS inspection architecture. Serves an interactive single-HTML
MCP App mounted under both the left sidebar Plugins menu (`global`) and the
right-side auxiliary pane (`aux_pane`).
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Any

SERVER_NAME = "pc-dashboard"
SERVER_VERSION = "1.0.0"
APP_URI = "ui://pc-dashboard/app.html"
SUPPORTED_PROTOCOL_VERSIONS = (
    "2025-11-25",
    "2025-06-18",
    "2025-03-26",
    "2024-11-05",
)

PLUGIN_DIR = Path(__file__).resolve().parent
if str(PLUGIN_DIR) not in sys.path:
    sys.path.insert(0, str(PLUGIN_DIR))

from collectors import hardware as hw_mod  # noqa: E402
from collectors import prefs as prefs_mod  # noqa: E402
from collectors import processes as proc_mod  # noqa: E402
from collectors import software as sw_mod  # noqa: E402
from collectors import storage as st_mod  # noqa: E402

PREFS_STORE = prefs_mod.PrefsStore(None, PLUGIN_DIR)


def build_app_html() -> str:
    """Assemble the single self-contained CSP-compliant HTML with ext-apps SDK inlined."""
    html_override = os.environ.get("PC_DASHBOARD_HTML")
    html_path = (
        Path(html_override) if html_override else (PLUGIN_DIR / "ui" / "dashboard.html")
    )
    sdk_path = PLUGIN_DIR / "ui" / "app-with-deps.js"

    html = html_path.read_text(encoding="utf-8")
    sdk_code = sdk_path.read_text(encoding="utf-8")

    # Convert ESM trailing `export{...};` into a global bridge inside the inline script.
    idx = sdk_code.rfind("export{")
    if idx != -1:
        export_stmt = sdk_code[idx:].strip()
        inner = export_stmt[len("export{") :].rstrip(";").rstrip("}")
        pairs = []
        for item in inner.split(","):
            item = item.strip()
            if " as " in item:
                local_name, exported_name = [p.strip() for p in item.split(" as ", 1)]
                pairs.append(f"{exported_name}:{local_name}")
            elif item:
                pairs.append(f"{item}:{item}")
        sdk_inline = (
            sdk_code[:idx] + "\nglobalThis.__McpExtApps={" + ",".join(pairs) + "};\n"
        )
    else:
        sdk_inline = sdk_code

    return html.replace("/*__MCP_EXT_APPS_SDK__*/", sdk_inline)


TOOLS_SPEC: list[dict[str, Any]] = [
    {
        "name": "open_pc_dashboard",
        "title": "電腦儀表板",
        "description": (
            "開啟 Windows 11 100% 唯讀電腦健康與軟硬體儀表板（支援繁體中文／English 即時切換）。"
            "立即載入硬體與健康總覽（CPU/降頻、RAM/焊死與壓縮、GPU、SSD/SMART、Defender），"
            "其餘即時程序、儲存快取與軟體背景分頁由儀表板透過 app-only 工具按需載入，不撐爆對話 context。"
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "tab": {
                    "type": "string",
                    "enum": ["hardware", "processes", "storage", "software", "handoff"],
                    "description": "預設開啟的分頁（省略則預設 hardware 硬體與健康總覽）",
                },
                "lang": {
                    "type": "string",
                    "enum": ["zh-Hant", "en"],
                    "description": "覆寫顯示語言（省略則讀取外掛記憶設定，預設 zh-Hant）",
                },
            },
            "additionalProperties": False,
        },
        "_meta": {
            "ui": {"resourceUri": APP_URI},
            "com.google.antigravity/ui": {
                "entrypoints": [
                    {"type": "global", "title": "電腦儀表板"},
                    {"type": "aux_pane", "title": "電腦儀表板"},
                ]
            },
        },
    },
    {
        "name": "get_hardware_overview",
        "title": "重新整理硬體與健康總覽",
        "description": "僅供儀表板前端呼叫：唯讀採集 CPU、RAM/Memory Compression/分頁檔、GPU、磁碟空間、SMART 與 Defender 狀態。",
        "inputSchema": {
            "type": "object",
            "properties": {},
            "additionalProperties": False,
        },
        "_meta": {"ui": {"visibility": ["app"]}},
    },
    {
        "name": "get_process_monitor",
        "title": "取得即時耗資源程序",
        "description": "僅供儀表板前端呼叫：唯讀採集目前 CPU/RAM 快照與 Top 記憶體／CPU 消耗程序清單。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "topCount": {
                    "type": "integer",
                    "minimum": 5,
                    "maximum": 50,
                }
            },
            "additionalProperties": False,
        },
        "_meta": {"ui": {"visibility": ["app"]}},
    },
    {
        "name": "get_storage_audit",
        "title": "掃描儲存與快取佔用",
        "description": "僅供儀表板前端呼叫：唯讀掃描 C/D 槽、使用者資料夾、AppData Local/Roaming、Temp、Downloads、資源回收筒與可重建快取（跳過 ReparsePoint）。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "topCount": {"type": "integer", "minimum": 5, "maximum": 30},
                "maxSeconds": {"type": "integer", "minimum": 5, "maximum": 40},
            },
            "additionalProperties": False,
        },
        "_meta": {"ui": {"visibility": ["app"]}},
    },
    {
        "name": "get_software_and_background",
        "title": "掃描已安裝軟體與背景常駐",
        "description": "僅供儀表板前端呼叫：唯讀列出 Win32/Store 應用程式、開機啟動項、非系統背景服務、非微軟排程工作與失效捷徑/.url 連結。",
        "inputSchema": {
            "type": "object",
            "properties": {},
            "additionalProperties": False,
        },
        "_meta": {"ui": {"visibility": ["app"]}},
    },
    {
        "name": "save_ui_prefs",
        "title": "儲存儀表板語言偏好",
        "description": "僅供儀表板前端呼叫：將介面語言偏好（zh-Hant / en）儲存至外掛專屬資料夾 PLUGIN_DATA/ui_prefs.json（不修改系統任何設定）。",
        "inputSchema": {
            "type": "object",
            "properties": {
                "lang": {
                    "type": "string",
                    "enum": ["zh-Hant", "en"],
                }
            },
            "required": ["lang"],
            "additionalProperties": False,
        },
        "_meta": {"ui": {"visibility": ["app"]}},
    },
]

RESOURCES_SPEC: list[dict[str, Any]] = [
    {
        "uri": APP_URI,
        "name": "Windows 11 電腦儀表板",
        "description": "100% 唯讀 Windows 11 電腦健康與軟硬體互動式儀表板（繁中／EN 雙語切換）",
        "mimeType": "text/html;profile=mcp-app",
        "_meta": {"ui": {"prefersBorder": False}},
    }
]


def _write_message(msg: dict[str, Any]) -> None:
    raw = (json.dumps(msg, ensure_ascii=False, separators=(",", ":")) + "\n").encode(
        "utf-8"
    )
    sys.stdout.buffer.write(raw)
    sys.stdout.buffer.flush()


def _reply_ok(req_id: Any, result: dict[str, Any]) -> None:
    _write_message({"jsonrpc": "2.0", "id": req_id, "result": result})


def _reply_err(req_id: Any, code: int, message: str) -> None:
    _write_message(
        {"jsonrpc": "2.0", "id": req_id, "error": {"code": code, "message": message}}
    )


def dispatch_tool_call(tool_name: str, args: dict[str, Any]) -> dict[str, Any]:
    """Execute a tool call and return an MCP CallToolResult dict."""
    if tool_name == "open_pc_dashboard":
        hw_data = hw_mod.collect_hardware()
        prefs = PREFS_STORE.load()
        lang_override = args.get("lang")
        if lang_override in prefs_mod.ALLOWED_LANGS:
            prefs["lang"] = lang_override
        initial_tab = args.get("tab") or "hardware"
        payload = {
            "initialTab": initial_tab,
            "uiPrefs": prefs,
            "hardware": hw_data,
        }
        return {
            "content": [
                {"type": "text", "text": hw_mod.format_hardware_text_summary(hw_data)}
            ],
            "structuredContent": payload,
            "isError": False,
        }

    if tool_name == "get_hardware_overview":
        hw_data = hw_mod.collect_hardware()
        return {
            "content": [
                {"type": "text", "text": hw_mod.format_hardware_text_summary(hw_data)}
            ],
            "structuredContent": {"hardware": hw_data, "uiPrefs": PREFS_STORE.load()},
            "isError": False,
        }

    if tool_name == "get_process_monitor":
        top_count = int(args.get("topCount") or 20)
        proc_data = proc_mod.collect_processes(top_count=top_count)
        snap = proc_data.get("snapshot") or {}
        summary = (
            f"CPU {snap.get('cpuLoadPct')}% | RAM {snap.get('ramUsedGB')}/{snap.get('ramTotalGB')} GB "
            f"({snap.get('ramUsedPct')}%) | Processes: {snap.get('totalProcesses')}"
        )
        return {
            "content": [{"type": "text", "text": summary}],
            "structuredContent": proc_data,
            "isError": False,
        }

    if tool_name == "get_storage_audit":
        top_count = int(args.get("topCount") or 15)
        max_sec = int(args.get("maxSeconds") or 20)
        st_data = st_mod.collect_storage(top_count=top_count, max_seconds=max_sec)
        summary = (
            f"Storage scan completed in {st_data.get('elapsedSeconds')}s "
            f"(volumes={len(st_data.get('volumes', []))}, partial={st_data.get('partialScan')})"
        )
        return {
            "content": [{"type": "text", "text": summary}],
            "structuredContent": st_data,
            "isError": False,
        }

    if tool_name == "get_software_and_background":
        sw_data = sw_mod.collect_software()
        cnt = sw_data.get("counts") or {}
        summary = (
            f"Win32={cnt.get('win32Apps', 0)}, Store={cnt.get('storeApps', 0)}, "
            f"Startup={cnt.get('startupEntries', 0)}, Services={cnt.get('services', 0)}, "
            f"Tasks={cnt.get('scheduledTasks', 0)}, BrokenLinks={cnt.get('brokenLinks', 0)}, "
            f"UrlLinks={cnt.get('urlLinks', 0)}"
        )
        return {
            "content": [{"type": "text", "text": summary}],
            "structuredContent": sw_data,
            "isError": False,
        }

    if tool_name == "save_ui_prefs":
        lang = str(args.get("lang") or "")
        try:
            saved = PREFS_STORE.save(lang)
        except ValueError as exc:
            return {
                "content": [{"type": "text", "text": str(exc)}],
                "isError": True,
            }
        return {
            "content": [{"type": "text", "text": f"Saved language preference: {saved['lang']}"}],
            "structuredContent": saved,
            "isError": False,
        }

    raise KeyError(f"Unknown tool: {tool_name}")


def process_jsonrpc_message(req: dict[str, Any]) -> dict[str, Any] | None:
    """Pure JSON-RPC 2.0 request handler returning response dict (or None for notifications)."""
    method = req.get("method")
    req_id = req.get("id")
    params = req.get("params") or {}

    if req_id is None:
        return None

    try:
        if method == "initialize":
            client_ver = params.get("protocolVersion")
            ver = (
                client_ver
                if client_ver in SUPPORTED_PROTOCOL_VERSIONS
                else SUPPORTED_PROTOCOL_VERSIONS[0]
            )
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {
                    "protocolVersion": ver,
                    "capabilities": {
                        "tools": {"listChanged": False},
                        "resources": {"subscribe": False, "listChanged": False},
                    },
                    "serverInfo": {"name": SERVER_NAME, "version": SERVER_VERSION},
                },
            }
        if method == "ping":
            return {"jsonrpc": "2.0", "id": req_id, "result": {}}
        if method == "tools/list":
            return {"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOLS_SPEC}}
        if method == "resources/list":
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {"resources": RESOURCES_SPEC},
            }
        if method == "resources/templates/list":
            return {"jsonrpc": "2.0", "id": req_id, "result": {"resourceTemplates": []}}
        if method == "resources/read":
            uri = params.get("uri")
            if uri != APP_URI:
                return {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32602, "message": f"Unknown resource URI: {uri}"},
                }
            html = build_app_html()
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {
                    "contents": [
                        {
                            "uri": APP_URI,
                            "mimeType": "text/html;profile=mcp-app",
                            "text": html,
                            "_meta": {"ui": {"prefersBorder": False}},
                        }
                    ]
                },
            }
        if method == "tools/call":
            tool_name = str(params.get("name") or "")
            args = params.get("arguments") or {}
            try:
                res = dispatch_tool_call(tool_name, args)
            except KeyError as exc:
                return {
                    "jsonrpc": "2.0",
                    "id": req_id,
                    "error": {"code": -32601, "message": str(exc)},
                }
            return {"jsonrpc": "2.0", "id": req_id, "result": res}
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "error": {"code": -32601, "message": f"Method not found: {method}"},
        }
    except Exception as exc:
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "error": {"code": -32603, "message": f"Internal error: {exc}"},
        }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Windows 11 PC Health & Hardware/Software Dashboard MCP Server"
    )
    parser.add_argument(
        "--data-dir",
        type=str,
        default=None,
        help="Persistent directory for ui_prefs.json (typically ${PLUGIN_DATA})",
    )
    parser.add_argument(
        "--dump-json",
        type=str,
        choices=["hardware", "processes", "storage", "software"],
        default=None,
        help="Run one collector once, print JSON, and exit",
    )
    args = parser.parse_args()

    data_dir_arg = args.data_dir or os.environ.get("PC_DASHBOARD_DATA_DIR")
    if data_dir_arg and "${" not in data_dir_arg:
        PREFS_STORE.data_dir = Path(data_dir_arg).expanduser()

    if args.dump_json:
        fn_map = {
            "hardware": hw_mod.collect_hardware,
            "processes": proc_mod.collect_processes,
            "storage": st_mod.collect_storage,
            "software": sw_mod.collect_software,
        }
        print(json.dumps(fn_map[args.dump_json](), ensure_ascii=False, indent=2))
        return

    stdin = sys.stdin.buffer
    while True:
        raw_line = stdin.readline()
        if not raw_line:
            break
        line = raw_line.decode("utf-8", errors="replace").strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except Exception:
            continue
        if isinstance(msg, dict):
            resp = process_jsonrpc_message(msg)
            if resp is not None:
                _write_message(resp)


if __name__ == "__main__":
    main()
