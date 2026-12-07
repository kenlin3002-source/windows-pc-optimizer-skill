#!/usr/bin/env python3
"""Local HTTP preview harness with a realistic Mock Antigravity MCP Apps Host.

Serves the exact single-file HTML produced by server.build_app_html() inside an
iframe and bridges JSON-RPC postMessage calls directly to server.dispatch_tool_call(),
allowing live verification of both `global` and `aux_pane` surfaces, dark/light
theme switching, ZH/EN toggling, and all 5 tabs with real Windows telemetry.
"""

from __future__ import annotations

import argparse
import json
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

import server as mcp_server  # noqa: E402

HOST_PAGE_HTML = """<!doctype html>
<html lang="zh-Hant">
<head>
  <meta charset="utf-8" />
  <title>PC Dashboard Local Preview Harness</title>
  <style>
    * { box-sizing: border-box; }
    html, body { margin: 0; padding: 0; height: 100%; font-family: "Segoe UI", "Microsoft JhengHei", sans-serif; background: #0f172a; color: #f8fafc; }
    .topbar {
      display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px;
      padding: 8px 14px; background: #1e293b; border-bottom: 1px solid rgba(255,255,255,0.1); font-size: 12px;
    }
    .group { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
    button {
      background: #334155; color: #f8fafc; border: 1px solid rgba(255,255,255,0.16);
      padding: 5px 10px; border-radius: 6px; cursor: pointer; font-size: 12px; font-weight: 600;
    }
    button.active { background: #0ea5e9; border-color: #0ea5e9; color: #fff; }
    .stage {
      height: calc(100vh - 46px); display: flex; justify-content: center; background: #020617; overflow: hidden;
    }
    iframe { border: none; height: 100%; width: 100%; background: #ffffff; transition: width 0.2s; }
    iframe.aux { width: 440px; border-left: 1px solid rgba(255,255,255,0.14); border-right: 1px solid rgba(255,255,255,0.14); }
    #logBadge {
      font-family: ui-monospace, monospace; font-size: 11px; color: #38bdf8;
      max-width: 440px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
    }
  </style>
</head>
<body>
  <div class="topbar">
    <div class="group">
      <strong>MCP App Host Preview</strong>
      <button id="btnGlobal" class="active">Global (Full Page)</button>
      <button id="btnAux">Aux Pane (440px + AI Bridge)</button>
      <button id="btnLight" class="active">Light Theme</button>
      <button id="btnDark">Dark Theme</button>
    </div>
    <div id="logBadge">Ready</div>
  </div>
  <div class="stage">
    <iframe id="appFrame" src="/app.html"></iframe>
  </div>
  <script>
    const frame = document.getElementById('appFrame');
    const logBadge = document.getElementById('logBadge');
    let surface = 'global';
    let theme = 'light';

    const THEME_VARS = {
      light: {
        '--color-background-primary': '#ffffff',
        '--color-background-secondary': '#f6f8fb',
        '--color-background-tertiary': '#edf1f7',
        '--color-text-primary': '#14171f',
        '--color-text-secondary': '#525d6f',
        '--color-text-tertiary': '#7a8599',
        '--color-border-primary': 'rgba(20, 23, 31, 0.12)',
        '--color-border-secondary': 'rgba(20, 23, 31, 0.07)',
      },
      dark: {
        '--color-background-primary': '#0d1117',
        '--color-background-secondary': '#161b22',
        '--color-background-tertiary': '#21262d',
        '--color-text-primary': '#f0f6fc',
        '--color-text-secondary': '#9ea7b3',
        '--color-text-tertiary': '#7d8590',
        '--color-border-primary': 'rgba(240, 246, 252, 0.13)',
        '--color-border-secondary': 'rgba(240, 246, 252, 0.07)',
      }
    };

    function hostContext() {
      return {
        theme,
        platform: 'web',
        displayMode: 'inline',
        locale: 'zh-TW',
        styles: { variables: THEME_VARS[theme] }
      };
    }

    function hostCapabilities() {
      if (surface === 'aux_pane') {
        return { serverTools: {}, message: {}, updateModelContext: {} };
      }
      return { serverTools: {} };
    }

    async function callBackendTool(name, args) {
      const res = await fetch('/api/tool', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name, arguments: args || {} })
      });
      return res.json();
    }

    window.addEventListener('message', async (ev) => {
      if (ev.source !== frame.contentWindow) return;
      const msg = ev.data;
      if (!msg || msg.jsonrpc !== '2.0') return;
      const reply = (result) => frame.contentWindow.postMessage({ jsonrpc: '2.0', id: msg.id, result }, '*');

      if (msg.method === 'ui/initialize') {
        reply({
          protocolVersion: '2026-01-26',
          hostInfo: { name: 'Antigravity Preview', version: '1.0.0' },
          hostCapabilities: hostCapabilities(),
          hostContext: hostContext()
        });
      } else if (msg.method === 'ui/notifications/initialized') {
        logBadge.textContent = `Initialized (${surface}, ${theme}) — calling open_pc_dashboard...`;
        frame.contentWindow.postMessage({
          jsonrpc: '2.0',
          method: 'ui/notifications/tool-input',
          params: { arguments: {} }
        }, '*');
        const data = await callBackendTool('open_pc_dashboard', {});
        frame.contentWindow.postMessage({
          jsonrpc: '2.0',
          method: 'ui/notifications/tool-result',
          params: data
        }, '*');
        logBadge.textContent = `Loaded (${surface}, ${theme})`;
      } else if (msg.method === 'tools/call') {
        const name = msg.params?.name;
        logBadge.textContent = `tools/call -> ${name}`;
        const data = await callBackendTool(name, msg.params?.arguments || {});
        reply(data);
        logBadge.textContent = `Done: ${name}`;
      } else if (msg.method === 'ui/message') {
        const text = msg.params?.content?.[0]?.text || '';
        logBadge.textContent = `ui/message received (${text.length} chars)`;
        window.__lastMessage = text;
        reply({ isError: false });
      } else if (msg.method === 'ui/update-model-context') {
        const text = msg.params?.content?.[0]?.text || '';
        logBadge.textContent = `ui/update-model-context (${text.length} chars)`;
        window.__lastContext = text;
        reply({});
      } else if (msg.id != null) {
        reply({});
      }
    });

    function reloadFrame() {
      frame.classList.toggle('aux', surface === 'aux_pane');
      frame.src = '/app.html?t=' + Date.now();
    }

    document.getElementById('btnGlobal').onclick = () => {
      surface = 'global';
      document.getElementById('btnGlobal').classList.add('active');
      document.getElementById('btnAux').classList.remove('active');
      reloadFrame();
    };
    document.getElementById('btnAux').onclick = () => {
      surface = 'aux_pane';
      document.getElementById('btnAux').classList.add('active');
      document.getElementById('btnGlobal').classList.remove('active');
      reloadFrame();
    };
    document.getElementById('btnLight').onclick = () => {
      theme = 'light';
      document.getElementById('btnLight').classList.add('active');
      document.getElementById('btnDark').classList.remove('active');
      frame.contentWindow.postMessage({
        jsonrpc: '2.0',
        method: 'ui/notifications/host-context-changed',
        params: hostContext()
      }, '*');
    };
    document.getElementById('btnDark').onclick = () => {
      theme = 'dark';
      document.getElementById('btnDark').classList.add('active');
      document.getElementById('btnLight').classList.remove('active');
      frame.contentWindow.postMessage({
        jsonrpc: '2.0',
        method: 'ui/notifications/host-context-changed',
        params: hostContext()
      }, '*');
    };
  </script>
</body>
</html>
"""


class PreviewHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        return

    def _send(self, code: int, content_type: str, body: bytes) -> None:
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = self.path.split("?", 1)[0]
        if path in ("/", "/index.html"):
            self._send(200, "text/html; charset=utf-8", HOST_PAGE_HTML.encode("utf-8"))
        elif path == "/app.html":
            html = mcp_server.build_app_html()
            self._send(200, "text/html; charset=utf-8", html.encode("utf-8"))
        else:
            self._send(404, "text/plain; charset=utf-8", b"Not Found")

    def do_POST(self):
        if self.path == "/api/tool":
            length = int(self.headers.get("Content-Length") or 0)
            raw = self.rfile.read(length)
            body = json.loads(raw.decode("utf-8"))
            res = mcp_server.dispatch_tool_call(
                body.get("name", ""), body.get("arguments") or {}
            )
            self._send(
                200,
                "application/json; charset=utf-8",
                json.dumps(res, ensure_ascii=False).encode("utf-8"),
            )
        else:
            self._send(404, "text/plain; charset=utf-8", b"Not Found")


def main() -> None:
    parser = argparse.ArgumentParser(description="PC Dashboard Local Preview Server")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()

    # Keep preview UI preferences isolated in a temp directory
    mcp_server.PREFS_STORE.data_dir = Path(tempfile.mkdtemp(prefix="pc_dash_preview_"))
    srv = ThreadingHTTPServer(("127.0.0.1", args.port), PreviewHandler)
    print(f"PC Dashboard preview running at http://127.0.0.1:{args.port}/", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        srv.server_close()


if __name__ == "__main__":
    main()
