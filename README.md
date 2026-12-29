# 幽靈頻段 GHOSTBAND

> **冷戰高機密電子戰沙盤 · 隱形情報戰術棋（Godot 4.8）**
>
> 雙方在 8×8 加密戰術沙盤中指揮完全隱形的特遣小隊，透過雷達回波、聲紋噪音框、無線電測向與盲射空間音訊反推敵軍座標，運用 26 名專屬幹員技能與 10 張全域戰術卡牌，執行決死斬首作戰——**擊殺敵方指揮官即刻獲勝**。

---

## 核心特色

- **完全隱形情報戰與防探針架構（Anti-Probe）**：伺服器端 [AuthoritativeMatchEngine](scripts/core/match_engine.gd) 透過 [FogFilter](scripts/core/fog_filter.gd) 為雙方裁切專屬視角；合法性驗證絕不洩漏隱藏敵軍座標，敵方隱藏反偵察屏蔽區亦完全不可見。
- **盲射空間音訊推理**：盲射任意格位會依優先權回傳五級戰場音訊線索（無線電斷訊擊殺 > 電弧破盾 > 命中悶響 > 掩體跳彈 > 空揮），配合橘色聲紋噪音框與 8 方位測向扇區進行邏輯推演。
- **26 名定位鮮明的單位（1 指揮官 + 5 常規兵 + 20 特種幹員）**：涵蓋突擊、防禦、支援、偵查四大科系，支援同格附著協防、5x5 遠程免疫防護傘、隱藏反偵察屏蔽陣、無限闊劍地雷、免費機動指令網、九宮格全隊空投與技能冷卻重置等深度機制。
- **10 張全圖高張力戰術卡牌（5–9 BW）**：全部可全圖施放，包含全域透視、全軍光學隱匿、神經崩潰、時間回朔、雙向傳送裂隙、雷射隔離牆、四象限空間置換、4x4 集束轟炸與軌道穿甲點殺。
- **2XKO 風格三幕式必殺演出 & 逐格走路動畫**：33 組角色／卡牌專屬必殺 Cut-In 動畫（外部手繪像素／厚塗影格表 + 黑白作畫衝擊幀，零 AI 生圖）、24 支 DSP 合成高質感戰術音效、單位逐格步伐與煙塵粒子動畫、不透明高可讀性戰術懸停說明卡。
- **完整遊玩模式**：單人對戰貝氏機率地圖 AI（標準／困難）、線上 WebSocket 多人連線（含 UPnP 映射與專屬伺服器腳本）、5 關戰術殘局解謎、戰後全場霧散復盤播放器。

---

## 完整文件

- **[完整遊戲規則與單位／卡牌百科（docs/RULES.md）](docs/RULES.md)** — 收錄回合流程、頻寬經濟、反偵察與測向原理、6 階段戰鬥結算、縮圈機制、全 26 單位與全 10 戰術卡精準數值表。
- **[美術方向與演出規範（docs/art_direction.md）](docs/art_direction.md)** — 冷戰電子戰視覺風格與三幕式 Cut-In 美術設計規格。

---

## 快速開始

### 環境需求
- **Godot Engine 4.8+**（專案使用 Godot 4 GDScript，渲染後端支援 Forward+ / Compatibility）

### 啟動遊戲
```bash
# 以 Godot 編輯器開啟專案
godot --path .

# 或直接執行主場景
godot --path . scenes/main.tscn
```

### 執行自動化測試套件（10 大套件 / 156 項斷言）
```bash
godot --headless --path . --script res://tests/run_all_tests.gd
```
測試涵蓋：
1. 棋盤幾何與移動合法性（`test_geometry_and_move.gd`）
2. 26 單位、10 卡牌、5 殘局與平衡規則斷言（`test_units_and_cards.gd`）
3. 6 階段戰鬥管線與音訊優先權（`test_pipeline_and_intel.gd`）
4. 迷霧裁切安全與防探針驗證（`test_fog_security_and_antiprobe.gd`）
5. 線上網路協定與連線模組（`test_network_e2e.gd`）
6. 殘局、復盤與困難 AI 批量模擬（`test_puzzles_replay_and_sim.gd`）
7. 美術／動畫／音效資產與純 ASCII 原始碼檢查（`test_asset_integrity.gd`）
8. 繁體中文介面與模式切換（`test_ui_chinese_and_modes.gd`）
9. 2D 戰場視圖與互動流程（`test_playable_flow_2d_e2e.gd`）
10. 34 組必殺演出與 2D 鏡頭系統（`test_vfx_cutin_and_cam2d.gd`）

### 線上多人與獨立伺服器
- 遊戲主選單進入 **「線上多人對戰」** 可直接建立房主（支援自動 UPnP 映射）或輸入伺服器位址與房間代碼加入。
- 亦可使用無頭伺服器腳本架設獨立房間伺服器：
```bash
godot --headless --path . --script res://scripts/net/dedicated_server.gd
```

---

## 基本操作鍵位

| 操作 | 功能 |
| :--- | :--- |
| `滑鼠左鍵` | 選取我方單位、點擊高亮格移動／攻擊／施放技能、重複點同格切換附著單位 |
| `滑鼠右鍵` / `ESC` | 取消瞄準或取消選取 |
| `WASD` / `方向鍵` / `中鍵或右鍵拖曳` | 平移戰術沙盤視角 |
| `滑鼠滾輪` | 縮放沙盤視角 |
| `F` / `雙擊格位` | 聚焦至指定格位 |
| `R` | 重置視角至全圖置中 |
| `H` | 開關滑鼠懸停說明卡 |
| `?` | 開關戰術作戰手冊 |
| `空白鍵` / `點擊畫面` | 跳過目前播放中的必殺演出動畫 |

---

## 專案架構

```text
ghostband/
├── data/                   # 遊戲資料表（全數資料驅動）
│   ├── units.json          # 26 名單位數值、移動模式、技能費用與冷卻
│   ├── cards.json          # 10 張全域戰術卡牌定義
│   ├── presets.json        # 4 組預設戰術隊伍與雙邊部署配置
│   ├── puzzles.json        # 5 關戰術殘局謎題與標準解
│   ├── locale_zh_tw.json   # 繁體中文完整語系（預設）
│   └── locale_en.json      # 英文語系
├── scripts/
│   ├── core/               # 權威規則核心（match_engine, combat_pipeline, intel_manager, fog_filter, board_geo, contracts, replay_recorder）
│   ├── ai/                 # 隱藏情報貝氏推論 AI（belief_map, tactical_ai, batch_simulator）
│   ├── net/                # WebSocket 連線大廳、房主、客戶端與獨立伺服器
│   ├── view2d/             # 2D 戰術沙盤、逐格走路動畫、鏡頭震動與特寫
│   ├── vfx/                # 2XKO 三幕式必殺演出（cutin_overlay_2d, vfx_2d_choreographer）
│   └── ui/                 # 主選單、編制部署、戰場 HUD、不透明懸停卡、殘局與復盤介面
├── assets/                 # 手繪單位精靈表、角色立繪、2XKO VFX 影格表、24 支 DSP 音效、字型
├── shaders/                # 2XKO 漫畫網點、衝擊幀與戰術介面 Shader
├── scenes/                 # Godot 場景檔（main, battle_2d 及各 UI 場景）
├── tests/                  # 10 套無頭自動化測試（run_all_tests.gd）
├── tools/                  # 外部資產與 DSP 音效生成工具腳本
└── docs/                   # 完整規則書（RULES.md）與美術規範（art_direction.md）
```

---

## 分支說明

- `main`：原始版本保留分支，完全不受影響。
- `remake/mega-2xko-upgrade`：全面重製與平衡升級版（26 單位、10 戰術卡、33 組專屬 2XKO 必殺演出、24 支高質感音效、逐格移動動畫、不透明懸停卡與最新 7 項平衡改動）。
