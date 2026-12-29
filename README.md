# 七期：斷鏈行動

客服說錢匯進公司專戶，收據上怎麼寫著一個人的名字？

![七期：斷鏈行動封面](https://mars-tw.github.io/seven-district-reckoning/district-cover.webp)

## 下載

[下載 Android APK](https://github.com/mars-tw/seven-district-reckoning/releases/download/seven-v1.5.0-open.30/SevenDistrict-1.5.0-open.apk)　[遊戲介紹](https://mars-tw.github.io/seven-district-reckoning/android.html)　iPhone、iPad 版審查中。

開源 APK 和商店版、試玩版分開安裝，進度不會自動共用。請先備份，保留原本的 App。

這份 APK 可離線玩，沒有內購、廣告或線上登入。Play Games 連線預設關閉。開發者可另行設定登入、成就、排行榜與玩家確認的備份及還原。本版保留音效和環境音，未附背景配樂。

## 手機畫面

| 和美晴核對案情 | 雨夜沿街找線索 |
| --- | --- |
| ![和美晴核對案情](https://mars-tw.github.io/seven-district-reckoning/bike-shop.png) | ![雨夜沿街找線索](https://mars-tw.github.io/seven-district-reckoning/rain.png) |

| 看準出拳時機 | 開車通過路口 |
| --- | --- |
| ![看準出拳時機](https://mars-tw.github.io/seven-district-reckoning/encounter.png) | ![開車通過路口](https://mars-tw.github.io/seven-district-reckoning/intersection.png) |

## 怎麼玩

- **核對第一張收據**　在車店和美晴比對戶名。選錯了就翻回原件，看看哪一條線索站得住腳。
- **穿過七期街口**　步行、騎車或開車追查線索。看準對手出拳的時機，架開、抓摔或閃身反擊。
- **選擇怎麼收尾**　第一章要先救人、留證還是拆掉設備？你的決定會改變第二章的任務條件與結局。
- **回頭問問老朋友**　再去找美晴、予安和周成，聽聽他們後來的事。委託簿裡還有三份案卷可以推理。

支援繁體中文、簡體中文、英文、日文和韓文。第一次跟隨裝置，也可在「設定」切換。

## 把進度帶到 App

在原本的 App 打開「暫停 → 存檔與換手機」，複製整段 SD7 進度碼。再到新 App 的「換手機」貼上並確認。不同網站或裝置的資料無法自動搬過來，請保留原始存檔。

## 自己編譯

安裝 Godot 4.7.2 和同版匯出範本。在 Godot 開啟 `godot/project.godot`，等資源匯入完成。

### Android

安裝 JDK 21 和 Android SDK 36，在 Godot 編輯器設定兩者的路徑。到「專案 → 匯出」，選 `Android APK unsigned`，填入自己的套件識別碼，匯出 Release APK。用 Android SDK 的 zipalign 對齊後，再用 apksigner 與自己的金鑰簽署。若要重現本頁的獨立安裝設定，套件名稱填 `tw.mars.sevendistrictreckoning.open`。

[Play Games 整合說明](tools/play-games/README.md)保留自訂專案、登入、成就、排行榜及手動備份。要啟用時，請用獨立專案副本安裝 Gradle 範本後再套用整合程式，另行設定自己的 Google 遊戲服務與測試帳號。

### iPhone

在 Mac 選 `iOS Xcode unsigned`，填入自己的 Team、Bundle ID。匯出後開啟 SevenDistrict.xcodeproj，確認語言、開發團隊和簽署設定，再選 iPhone 或 iPad 執行。完整流程見[原生建置說明](native/README.md)。

## 授權

程式碼採用 [MIT](LICENSE)。圖片、角色、字型和音效依[素材授權](LICENSE-ASSETS.md)及[製作名單](CREDITS.md)所列條款使用。

[Android 隱私權政策](https://mars-tw.github.io/seven-district-reckoning/android-privacy.html)　[遊戲隱私權政策](https://mars-tw.github.io/taiwan-train-math/games/seven-district-reckoning/privacy.html)　[支援](https://mars-tw.github.io/taiwan-train-math/games/seven-district-reckoning/support.html)
