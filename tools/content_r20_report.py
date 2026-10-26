"""Write the R20 closeout only from the verified local receipts."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'docs/content/r20'

def read(name):
    return json.loads((OUT / name).read_text(encoding='utf8'))

def main():
    verified = read('verification.json')
    assert verified['status'] == 'VERIFIED' and verified['failures'] == 0
    audit = read('all-15-line-audit.json')
    assert audit['screenshots'] == 15 and audit['separator_orphans'] == 0
    perf = '\n'.join(f"| {tag} | {row['p95_median']:.1f}ms |" for tag, row in verified['performance'].items())
    slow = '、'.join(verified['performance_reference']['over_limit_views']) or '無'
    text = f'''# 七期：斷鏈行動｜新內容第二十輪

VERIFIED｜0.34.0｜main。本線路最後指示限定修正 R19 三項嚴重問題：拖曳浮卡遮欄名、分隔符孤行、美晴近景臉部模糊。已完整閱讀 Muse／GPT／Claude；未擴增案件或其他建議玩法。只做本機提交，沒有派工、推送、部署、商店操作或對外發訊。

共同入口：**暫停 → 查證 → 街坊查證簿・三宗新案**。封存後回來源公告欄，能回看原件及處置。人物與機構皆為虛構，只辨識文件矛盾，不指認犯罪。

## 三案修正、操作與原尺寸證據

| 案件 | 本輪修正與操作 | 精選截圖 |
|---|---|---|
| 第二次求助，第二次收費 | 標收費句、回看甲乙後選處置；封存回車店公告欄。沿用 R9 正常解析度立繪，以 300×310 頭部區域呈現 64px 頭像，近景人物也用同一頭像。停付、付款回放、單件留存均保留原結果與存檔。這是既有立繪重用，沒有新製 3D 頭模、骨架或動畫。 | `docs/content/r20/review-set/02-second_help-street-actual.png`、`03-second_help-street-payment-replay.png`、`04-second_help-single-retention-board.png` |
| 晚班之前的收據 | 排序、核對引用並逐張揭封後，拿起甲收據拖到投放欄。浮卡與陰影固定在欄位上方的專用安全帶；手指所在欄才是投放目標。乙丙拖過時同樣只顯示放下後核對；錯放沿安全帶退回，立即可重拖。來源標題重新分行，不再出現甲｜孤行。 | `docs/content/r20/review-set/06-before_night-all-revealed-not-attached.png`、`07-before_night-drag-to-b.png`、`08-before_night-release-over-b.png`、`09-before_night-over-c.png`、`10-before_night-attachment-sealed.png` |
| 三張嘴，一句真話 | 引用首末原件、配對完整原話，再逐欄釘選。錯釘卡改為你選的，不帶行尾分隔符；所有操作、錯釘、修復、原件與封存頁一起檢查。保留只拔錯釘、其他兩釘不變，以及修好後才開放封存。 | `docs/content/r20/review-set/11-three_voices-support-both-sides.png`、`12-three_voices-wrong-pin-with-two-preserved.png`、`13-three_voices-local-pin-unpinned.png`、`14-three_voices-local-pin-repaired.png`、`15-three_voices-archive-chain.png` |

VERIFIED｜`docs/content/r20/review-set/` 恰好 15 張、每案 5 張，全部 390×844 原尺寸 PNG，直接複製、SHA-256 一致，沒有縮放、拼貼或生成替代畫面。每案都有遊玩中畫面；07→08 呈現錯放退回，09 為重拖到丙，12→13→14 為局部修釘。01 仍呈現第一案鎖定／展開狀態，05 為單件證據鏈。來源與雜湊見 `review-set.json`。

另附 390 與 320 寬度的完整操作證據。拖乙、退回中、退回完成、拖丙兩格依序為：

- `docs/content/r20/phone-before_night-drag-to-b.png` → `phone-before_night-release-over-b.png` → `phone-before_night-return-complete.png`。
- `docs/content/r20/phone-before_night-drag-to-c.png` → `phone-before_night-over-c.png`。
- 320×568 對照使用上述檔名加上 `-320x568`，欄名與放入此處皆完整可見。

美晴三種分支的原生 64px 截圖裁切另見 `meiqing-second_help-street-actual-64px.png`、`meiqing-second_help-street-payment-replay-64px.png`、`meiqing-second_help-single-retention-board-64px.png`。裁切沒有重採樣，來源座標見 `portrait-64px.json`；完整畫面仍以上述三張原尺寸圖為準。

獨立揭封與回遮、展開兩原件解鎖、歷史回放不改正式封存、單件證據鏈，均有本輪截圖留在 r20 根目錄；不以測試數量當成動畫截圖。文件退回屬 UI 補間，沒有宣稱物理模擬或新增人物表演。

## 自動驗證

VERIFIED｜完整 **{verified['suites']} 套、{verified['checks']:,} 項檢查，零失敗**，另含匯入／解析；舊證據刪除後以最終來源重跑。見 `tests.json`。測試來源指紋與 Web 匯出一致，見 `export.json`。既有測試未刪除或放寬；R12 完整文字斷言只隨指定的你選的標籤去除行尾分隔符；R13 標題定位改為完整新標題，原有 4px 安全距離斷言保留。R17～R19 原本要求浮卡壓在手指中心的斷言，依本輪避讓要求改為同時驗證手指命中目標、hover 相符、浮卡留在安全帶且不碰投放欄的四項條件。

R16 自由拖曳的取樣點隨安全帶上移，改在投放框外空白；保留自由拖曳狀態斷言，並增加浮卡仍在安全帶、手指不命中候選的條件。

R20 新增檢查涵蓋乙丙框頂、中、底的實際拖曳，逐一檢查浮卡不碰任何文字／按鈕，退回中仍在安全帶；並保留三案完成、精確存檔、錯放重試、局部修釘與正式紀錄不變。全部 15 張精選共檢查 **{audit['rendered_lines']} 行文字**，分隔符孤行 **0**；街景資訊面板也納入，逐圖行數見 `all-15-line-audit.json`。

六視口 390×844、320×568、1290×2796、2064×2752、844×390、1024×768，均以可見觸控操作完成三案並冷重載比對完整存檔。觸控至少 44px、控制界內且不重疊，手機沒有鍵盤說明。單一 headless Chromium 使用指定 ANGLE D3D11 參數，遠端請求零筆。證據由既有未完成取證 fixture 接續，標句、揭封、投放、修釘與封存為實際操作；不宣稱從頭徒步走遍街區。見 `manifest.json`、`acceptance.json`。

### 效能參考

| 視口 | 三次並發 RAF p95 中位 |
|---|---|
{perf}

18ms 以上視口：{slow}。量測為並發瀏覽器呈現間隔，非原生 GPU 幀耗時；CPU、可用記憶體與 GPU 負載見 `host-load.json`。**BLOCKED｜乾淨機況原生 p95**，需另行安排不受其他線路干擾的原生量測；不把參考數據當成出貨效能通過。

## 美術、商店圖、清理與工作區

新增生成美術 **0 項**。沿用授權的 R9 美晴立繪、紙材、R14 封條與 R16 公告欄；原生成工具為 `image_gen.imagegen`，風格前綴與來源見 `docs/art/PROMPTS.json`。本輪只重用、排字與裁切，未呼叫生成工具；見 `art-manifest.json`。

追加商店原尺寸圖：`docs/store/screenshots/1290x2796-content-r20-receipt-filing.png`、`2064x2752-content-r20-receipt-filing.png`。保留全部既有商店截圖，沒有進入商店後台。

清除 **{verified['deleted_files']} 檔、{verified['released_bytes']:,} bytes（{verified['released_bytes']/1024**2:.2f} MiB）**已被取代的 R19 精選副本；保留 {len(read('cleanup.json')['retained_script_inputs']):,} 個驗證輸入，因測試／驗證腳本直接引用或動態讀取歷史 manifest。逐檔保留原因、刪前大小與 SHA-256 見 `cleanup.json`。所有 Markdown、評審意見、商店圖與既存未追蹤檔均保留，刪後全套重跑通過。

起始 **{verified['protected_files_unchanged']} 檔**他人修改／未追蹤檔雜湊不變。隔離受管來源採用受保護檔 HEAD 版，不混入 .gitignore、export_presets.cfg、touch_controls.gd、qa 或 native 草稿。四處活動版本同步 0.34.0。提交來源秘密掃描零命中，沒有讀取憑證目錄；明確路徑、每批至多 10 檔加入本機提交。

繁中文案依 mode 2 修正：

| 原句 | 原因 | 改成 |
|---|---|---|
| 甲｜車店收據／原件 | 窄欄讓甲｜獨佔一行 | 車店收據／甲件原件；乙、丙標題同時重排 |
| 你選的｜後強制換行 | 行尾沒有分隔對象 | 你選的，另行呈現原有判定 |
| 乙｜交接摘要、丙｜輪值資料 | 窄欄可能只剩件別加分隔符 | 乙件摘要／影本引用欄、丙件輪值／原件附件袋；原件文字與存檔保留 |

## 未完成與風險

BLOCKED：Muse 8 分需另行獨立複審，本輪未派工或自行評分。實體手機／iPad 與真人試玩需裝置與參與者；iOS 原生冷啟動與出貨驗證需 macOS／Xcode 及更新原生包；乾淨機況原生效能需獨立時段。以上均未假稱完成。

Apple 4.3 風險自評 **中**：原件／影本歸檔、逐張揭封、局部改判與街景回訪保留辨識度，三案仍共用案卷外殼。這是內部評估，不是 Apple 審核結論。本輪依指定只修三項，未擴做其餘五項建議或新增案件。
'''
    (ROOT/'docs/CODEX_RESPONSE_CONTENT_R20.md').write_text(text, encoding='utf8')

if __name__ == '__main__':
    main()
