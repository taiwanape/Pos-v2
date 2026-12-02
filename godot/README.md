# 五結大腸麵線點餐 · Godot 試用版

用 Godot 4.7.2 標準版匯入 `project.godot`，按 F5 即可開啟。採 GDScript、原生控制項和 Compatibility 渲染。

- 沿用 21 個品項、價格與品項順序，四種煎類可加蛋 $10。加蛋按鈕每次切換一份。
- 21 個品項各有餐點縮圖，大小份也各有對應的示意圖。
- 點餐點或訂單中的品名後，用菜單底部的 1 到 10 快選鍵直接設定該項的份數。加蛋和未加蛋的明細可分開設定。
- 點菜單品項時，Door Chow 女聲會念出品名。快速點多道時會播放最新的品名。
- iPad Safari 會在首次觸碰菜單時啟用瀏覽器的播放音訊。如果畫面出現「開啟語音」，點一次即可重播最近點的品名。
- 手機直向上下排列菜單與訂單，寬螢幕左右並排。可以從菜單卡片、訂單明細或歷史紀錄上直接按住拖曳捲動。點「輸入現金」以數字鍵盤輸入金額，留白時按應收金額結帳。
- 結帳完成會顯示取餐號浮窗，當天從 `001 號` 依序編號。從右上角「購買紀錄」點取餐號，可再查看品項、份數、合計、收現與找零，也可修改訂單、匯出 CSV 或列印收據。
- Godot 版的紀錄分別存於 Windows 的 `user://wujie-pos-orders.json` 或網頁瀏覽器儲存。各裝置和既有 HTML 版各自保存紀錄。
- 收據在 Windows 版會用系統瀏覽器開啟；網頁版會下載 HTML 收據，開啟收據後可列印。

## 匯出

Windows 使用 x86-64 發行範本。Web 使用單執行緒發行範本，輸出資料夾透過 HTTP 或 HTTPS 開啟。Web 預設需要 WebGL 2、WebAssembly 和瀏覽器儲存。舊 Safari 可使用[既有 HTML 點餐版](https://taiwanape.github.io/Pos-v2/)。iOS 原生專案的匯出、簽名和實機安裝需要 macOS 與 Xcode。

## 字型與引擎

- 完整 Noto Sans TC 可變字型來自 [Google Fonts](https://github.com/google/fonts/tree/main/ofl/notosanstc)，OFL 1.1，附 `assets/OFL-NotoSansTC.txt`。字型檔未改動，SHA-256 為 `864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f`。
- Godot 4.7.2 標準版及匯出範本來自 [Godot 官方發行](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)，引擎與第三方授權文件在 `licenses/`。
- `assets/wujie-menu-hero.jpg` 是為此介面生成的大腸麵線與蚵仔煎示意圖。
- `assets/menu/` 是本專案生成的餐點示意圖，以菜單品號命名。
- `assets/voice/` 是本專案於 2026-12-02 用 ElevenLabs v4 和 Door Chow（Voice Library）生成的 21 段品名短音檔，對應 `menu.json` 的品號。生成工作區的 Pro 方案已核對。[ElevenLabs 付費方案音訊使用說明](https://elevenlabs.io/docs/overview/administration/billing)。
