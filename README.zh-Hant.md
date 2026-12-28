<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <strong>繁體中文</strong> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/preview/duobar-zh-Hant.png" width="840" alt="DuoBar 面板範例，電量 82%，正在充電，已連上 Wi-Fi、藍牙音訊和 VPN">
</p>

<p align="center">
  <strong><a href="https://github.com/elovria/DuoBar/releases/latest">下載 Mac 版</a></strong>　·　<a href="https://elovria.com/apps/duobar?lang=zh">體驗互動示範（簡中）</a>　·　<a href="https://github.com/elovria/DuoBar/releases">更新紀錄</a>
  <br>
  <sub>macOS 14 或以上版本　·　Apple 晶片與 Intel 通用版　·　MIT 授權</sub>
</p>

DuoBar 把電量、網路和你在意的系統狀態放進 Mac 選單列的一個圖示。按一下，圖示會分成三列，每列都能展開查看詳細資訊。

## 看懂選單列圖示

| 位置 | 「日常」場景顯示的資訊 | 按一下可以做什麼 |
| --- | --- | --- |
| **外圈** | 圓環代表剩餘電量。閃電表示正在充電，插頭表示已接電源 | 查看剩餘時間、最大容量與循環次數 |
| **中央** | 目前使用 Wi-Fi、乙太網路或個人熱點 | 查看訊號強度、切換 Wi-Fi 網路 |
| **底部四點** | 從左到右依序是靜音、藍牙音訊、VPN 和記憶體壓力 | 將游標移到任一項，選單列上對應的圓點會亮起 |

**1.7.2 原始碼版**的「設定 → 圖示」可切換淺色和深色預覽。將游標移到任一列或圓點上，放大的圖示會標示對應位置。按一下圖示可預覽面板展開的效果。拖移各列或圓點可交換位置，也可以讓四個圓點一起顯示 CPU 使用率或網速。

## 開會、寫程式，或只看一眼

- **開會時**，切到「會議」查看麥克風是否正在使用、聲音是否已靜音。在「設定 → 場景」可設為使用麥克風時自動切換。
- **寫程式時**，切到「開發」就能隨時查看 CPU 使用率、網速與訊號強度。也能設為接上外接顯示器時自動切換。
- **臨時查看**，將游標移到圖示上，按住 <kbd>⌥ Option</kbd> 查看 CPU、網速與記憶體，放開就回到原來的配置。

<details>
<summary>儲存場景、最近變化與接電動畫</summary>

- 變更會自動儲存到目前場景。要保留原本的配置，請先另存一份。所有場景共用圖示大小與配色。
- 兩種自動切換預設都關閉。若同時觸發，會優先切換到「會議」，等面板和設定都關閉後才會切換。手動選擇會維持到條件改變為止。
- 「最近變化」僅保留本次執行的最近三筆紀錄，不儲存網路或裝置名稱，可隨時清除或關閉。
- 外圈顯示電量時，接上電源會播放一次動畫。可在「圖示 → 顏色與動畫」預覽或關閉。低耗電模式或「減少動態效果」會停用動畫。
- 外接螢幕的選單列較矮時，圖示會自動縮小，拔除後恢復。按住 <kbd>⌘</kbd> 拖移即可調整圖示位置。

</details>

## 安裝

1. 前往[最新版本](https://github.com/elovria/DuoBar/releases/latest)，下載檔名以 `-universal.dmg` 結尾的檔案。兩種架構共用同一份安裝檔。
2. 開啟磁碟映像檔，將 **DuoBar** 拖到「應用程式」並開啟。應用程式使用自簽憑證，尚未經 Apple 公證。若 macOS 阻擋首次啟動，確認下載來源可信後，可在「系統設定 → 隱私權與安全性」選擇「強制打開」。
3. 預設使用系統語言。前往「設定 → 一般 → 語言」可切換繁體中文、简体中文、English 和日本語。

通用版包含 `arm64` 和 `x86_64`。AMD 電腦須已能執行 x86-64 版 macOS，目前尚未在 AMD 實機驗證。

## 權限與回饋

顯示 Wi-Fi 名稱需要定位權限。展開 Wi-Fi 詳細資訊才會搜尋附近的網路。勾選「記住密碼」後，密碼會儲存到本機鑰匙圈，可在「一般」中清除。企業網路請從系統設定加入。藍牙指示燈只讀取開關狀態。

前往「設定 → 意見回饋」填寫草稿，或[檢視現有問題](https://github.com/elovria/DuoBar/issues)。點選「前往 GitHub」後，草稿會透過網址傳給 GitHub，由你確認發佈。**Issue 會公開顯示**，請勿填寫密碼、網路名稱或個人資料。

<details>
<summary>從原始碼建置</summary>

**1.7.1 原始碼版**在面板中以藍色 ↓ 顯示下載速度，橘色 ↑ 顯示上傳速度。展開網路或網速，沿著曲線移動游標就能查看最近 60 秒內的讀數。網速合計 Wi-Fi、乙太網路和 USB 網路共享的流量，停止取樣時會清除曲線。按一下 Wi-Fi 開關旁的重新整理按鈕，即可再次搜尋附近的網路。

請安裝支援兩種架構的完整 Xcode。

```bash
git clone https://github.com/elovria/DuoBar.git
cd DuoBar
swift test
scripts/build.sh
```

應用程式位於 `build/app.noindex/DuoBar.app`。執行 `scripts/package.sh` 可產生通用 DMG。

</details>

[MIT License](LICENSE) · DuoBar 為獨立專案，與 Apple Inc. 無關。
