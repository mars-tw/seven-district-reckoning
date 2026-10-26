import json,hashlib
from pathlib import Path
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[2];QA=ROOT/'qa/art'
manifest=json.loads((QA/'asset-manifest.json').read_text(encoding='utf-8'));validation=json.loads((QA/'asset-validation.json').read_text(encoding='utf-8'));roundtrip=json.loads((QA/'blender-roundtrip.json').read_text(encoding='utf-8'))
for clip in ('walk','attack','pedal'):
 files=sorted(QA.glob('hero_'+clip+'_[0-9][0-9].png'));sheet=Image.new('RGBA',(512*len(files),542),(22,31,44,255));draw=ImageDraw.Draw(sheet)
 for i,p in enumerate(files):
  im=Image.open(p).convert('RGBA');sheet.alpha_composite(im,(i*512,30));draw.text((i*512+20,10),p.stem,fill=(240,245,255,255))
 sheet.save(QA/('hero_'+clip+'_contact.png'))
lines=['# Alpha 美術製作與驗證報告','', '日期：2026-10-03。範圍：可玩 alpha 的 25 個模型，沒有將企劃清冊 70 項列為完成。','', '實際使用 Blender 5.2.0 LTS 背景 CLI 匯入授權源模型、調整尺寸、原點與材質、加入面部配件與膝關節權重、製作受擊與踩踏動作，並保存 `.blend`、GLB 與渲染 PNG。Blender MCP 的兩個前置查詢均無法連線；啟動獨立隱藏 instance 的動作遭自動審查拒絕，回應僅為 `blocked by policy`。本次沒有聲稱透過 MCP 製作成功。','', '## 已交付','', '| 模型 | 尺寸 X/Y/Z（Blender 公尺） | 三角面 | 材質 | 動作數 |','| --- | --- | ---: | ---: | ---: |']
for r in manifest:lines.append(f"| `{r['name']}.glb` | {' / '.join(f'{v:.3f}' for v in r['dimensions'])} | {r['triangles']} | {r['materials']} | {len(r['clips'])} |")
lines+=['','所有模型前方採 Blender -Y，匯出後對應 Godot +Z；單位為公尺。角色腳底與載具底部原點為零，角色完整輪廓高 1.75 公尺，汽車長 4.2 公尺，自行車長 1.8 公尺。角色的來源為 CC0 人形網格，沒有以程序化方塊拼裝人物或高樓。','', '三角色各有 9 個骨骼，包含重新分配權重的左右膝關節。動作名稱為 `idle`、`walk`、`run`、`attack`、`hit`、`drive`、`pedal`、`knockdown`，全部有輸出到骨骼節點的動畫 channel。外送員具藍橙制服與背包，警衛具帽沿與胸章，受困者具不同髮型與暖色便服；三人都具 UV 材質對應的眼睛、眉毛、鼻子與嘴。`HandToolSocket` 跟隨手臂骨骼，`SeatHipSocket` 提供臀部對齊參考。','', '自行車保留真正輪胎、輪圈、輻條、車架、座墊與握把。`WheelFront`、`WheelRear` 與 `Crank` 已分離並設置軸心；輪半徑 0.357 公尺。RiderSeat 的 Godot 座標為 `(0, 1.049, -0.295)`。握把為 `(±0.29, 0.943, 0.44)`。模型內標記優先於手寫座標。','', '商辦保留原始多層玻璃帷幕拓撲，加入合法源雨遮與入口柱。大廳為 12 × 10 公尺的真家具 kit 裝配，中央動線保持開放。機櫃以來源框架重工，加入機架單元、通風孔與狀態燈；樹木使用 Nature Kit 的樹木網格。六個互動模型為 sign、glass、desk、display、server、barrier。三工具為原創車製球棒、開口扳手及虛構脈衝工具。','', '## 可執行驗證','',f"- GLB 容器驗證：{validation['status']}，{len(validation['assets'])} 個檔案；額外屬性沒有私人絕對路徑。",f"- Blender 二次匯入：{roundtrip['status']}，{len(roundtrip['assets'])} 個檔案的命名、面數、bounds、UV、骨名及動作簽章一致。",'- 渲染證據：角色正／側／背與 64px 縮圖；步行、攻擊、踩踏四幀接觸表；每個靜態模型亦有 PNG 預覽。','', '| 角色 | 平均亮度 | 平均飽和度 | 近黑比例 | 低飽和比例 | 數值閘門 |','| --- | ---: | ---: | ---: | ---: | --- |']
for g in validation['character_gates']:lines.append(f"| {g['character']} | {g['mean_luminance']:.3f} | {g['mean_saturation']:.3f} | {g['near_black_fraction']:.1%} | {g['low_saturation_fraction']:.1%} | {'PASS' if g['numeric_gate_pass'] else 'FAIL'} |")
lines+=['', '量測僅計透明背景內 alpha > 220 的人物像素。亮度採 sRGB 像素加權值，近黑為 HSV V < 0.15，低飽和為 HSV S < 0.32；閘門為平均亮度 0.30–0.75、近黑 < 35%、平均飽和 ≥ 0.32、低飽和 < 20%。','', '## 仍需整合與後續製作','', '- 六個破壞物目前交付完整狀態源模型；固定同原點的受損／完全破壞美術狀態及預切碎片尚未完成。本次不將該工單列為通過。','- 踩踏有真實髖／膝動畫與可旋轉曲柄，精準腳掌接踏板、手掌接握把的 IK、坡道姿勢與完整上下車動畫仍需整合驗收。','- 沒有聲稱作者網格包含完整肘、指、腳掌控制器。其比例採低面數遊戲角色風格。','- 每個模型有 UV0 與固定簡化材質；獨立 UV1、手製 LOD、碰撞、導航與 Godot 匯入 LOD 的出貨驗證由後續整合工單處理。','- 全地圖效能、破壞尖峰、鏡頭遮擋、任務、存讀檔與正式發布由根工作驗收。本報告不將單模型面數視為效能通過證明。','', '## 來源與可重建','', '來源、作者、下載日期、許可文字與 SHA-256 保存在 `assets/provenance/`。原始 ZIP 保存在未提交的 downloads 目錄；公開源模型只包含實際使用的 mesh、必要貼圖與許可文本。所有 `.blend` 的圖片與 render 路徑已改為相對路徑。','', '在專案根目錄執行：','', '```powershell','& "<Blender 5.2 安裝位置>/blender.exe" --background --factory-startup --python tools/blender/build_alpha_assets.py','& "<Blender 5.2 安裝位置>/blender.exe" --background --factory-startup --python tools/blender/verify_blender_roundtrip.py','python tools/blender/validate_assets.py','```','', '完整規劃資產與本次 alpha 交付範圍分開記錄，未交付項目保留 Planned。']
(ROOT/'docs/asset-build-report.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
print('Report written; triangles',sum(x['triangles'] for x in manifest))


