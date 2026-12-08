# Windows 11 電腦儀表板（PC Dashboard MCP App Plugin）

一個專為 Windows 11 與 Antigravity 打造的 **100% 唯讀安全架構** MCP App 外掛，同時支援左側邊欄全頁入口（`global`）與右側輔助視窗（`aux_pane`），自動跟隨 Antigravity 深淺色主題並支援 **繁體中文／English** 即時切換。

## 核心特色

- **100% 唯讀系統安全**：不執行任何刪檔、反安裝、修改登錄檔、停止服務或提權操作；僅於外掛專屬目錄 `${PLUGIN_DATA}/ui_prefs.json` 記憶語言偏好。
- **五大功能分頁**：
  1. **硬體與健康總覽**：CPU 時脈／降頻偵測、RAM／Memory Compression／分頁檔壓力與焊死記憶體辨識、GPU 驅動日期、C/D 槽進度條、SSD SMART（讀不到計數器時明確標示 `Unknown` 絕不誤報健康）、Windows Defender 狀態。
  2. **即時耗資源監控**：Top 20 記憶體與 CPU 程序清單，支援手動重新整理與選用自動更新（3 秒，切頁自動暫停）。
  3. **儲存與快取佔用**：固定磁碟槽、使用者目錄（嚴格跳過 `ReparsePoint` 與雲端掛載）、`AppData\Local` & `Roaming`、Temp／資源回收筒／Downloads（含大檔與安裝檔）、常見瀏覽器／Electron／IDE 可重建快取。
  4. **軟體與背景常駐**：已安裝 Win32／Store 應用程式（即時搜尋與排序）、開機啟動項、非系統背景服務、非微軟排程工作、開始功能表與桌面失效 `.lnk` 與 `.url` 連結。
  5. **AI 診斷交接（僅 `aux_pane` 顯示）**：偵測具備 `message`／`updateModelContext` 能力時自動顯示，可勾選異常項目並一鍵交由 `windows-pc-optimizer` skill 安全處理；全頁 `global` 模式自動隱藏並改提供「複製摘要」。

## 本機測試與安裝

```powershell
# 執行自動化測試
python -m unittest discover -s D:\vibecoding\pc-dashboard-mcp\tests -v

# 啟動本機預覽伺服器（含 global / aux_pane 與深淺色主題切換）
python D:\vibecoding\pc-dashboard-mcp\scripts_dev\preview_server.py

# 安裝至 ~/.gemini/config/plugins/pc-dashboard/
powershell -ExecutionPolicy Bypass -File D:\vibecoding\pc-dashboard-mcp\scripts_dev\install_plugin.ps1
```
