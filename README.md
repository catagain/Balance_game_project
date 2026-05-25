# Balance Game Project

繁體中文 | English

## 專案簡介 | Project Overview

`balance` 是一個使用 Godot 4.6 製作的 3D 戰術戰鬥原型。玩家可以在戰鬥開始前調整雙方隊伍配置、角色站位與部分能力點數，接著觀察自動戰鬥結果，驗證關卡配置與角色平衡。

`balance` is a Godot 4.6 3D tactical battle prototype. Before combat starts, the player can adjust team composition, unit placement, and selected stat points, then run an auto-battle simulation to evaluate encounter setup and combat balance.

目前專案重心仍在戰鬥模擬與資料驅動配置，尚未完成主選單、存檔/讀檔、劇情分支關卡圖，以及關卡間對話演出。

The project is currently focused on battle simulation and data-driven encounter setup. A main menu, save/load flow, branching campaign map, and inter-level dialogue presentation are planned but not implemented yet.

## 目前功能 | Current Features

- Godot 4.6 專案，可直接從 [project.godot](project.godot) 啟動。
- 目前啟動即進入 [game_world.tscn](game_world.tscn) 與 [Scripts/GameBoard.gd](Scripts/GameBoard.gd) 控制的戰鬥場景。
- 兩個已註冊的可玩關卡資料：`level_001_opening`、`level_002_ridge`。
- 五種角色資源：Archer、Bloodlord、Fighter、Healer、Tank。
- 五種技能資源：Arrow Shot、Combo Slash、Fortress Taunt、Healing Wave、Vampiric Drain。
- 地圖以資料與場景混合驅動，支援不同隊伍配置與地形變化。
- 戰鬥前可調整單位站位、檢視個別能力、配置平衡點數與支線任務條件。
- 戰鬥為自動模擬流程，包含近戰、遠程、治療、嘲諷等角色行為。

- Godot 4.6 project that can be launched directly from [project.godot](project.godot).
- The current startup flow goes straight into the battle scene controlled by [game_world.tscn](game_world.tscn) and [Scripts/GameBoard.gd](Scripts/GameBoard.gd).
- Two registered playable level resources: `level_001_opening` and `level_002_ridge`.
- Five character resources: Archer, Bloodlord, Fighter, Healer, and Tank.
- Five skill resources: Arrow Shot, Combo Slash, Fortress Taunt, Healing Wave, and Vampiric Drain.
- Maps are driven by both data resources and scenes, allowing different team setups and terrain variants.
- Before battle, the player can move units, inspect per-unit stats, assign balance points, and choose side-mission conditions.
- Combat runs as an auto-battle simulation with melee, ranged, healing, taunt, and related role behaviors.

## 快速開始 | Quick Start

### 執行需求 | Requirements

- Godot 4.6.x
- Windows 開發環境已附上 Godot 執行檔：`Godot_v4.6.2-stable_win64.exe`

- Godot 4.6.x
- The repository already includes a Windows editor/runtime binary: `Godot_v4.6.2-stable_win64.exe`

### 啟動方式 | How to Run

1. 使用 Godot 4.6 開啟此專案根目錄。
2. 確認主專案檔為 [project.godot](project.godot)。
3. 直接按下 Play。當前啟動場景設定為 [game_world.tscn](game_world.tscn)。

1. Open the repository root with Godot 4.6.
2. Use [project.godot](project.godot) as the project entry.
3. Press Play. The current main scene is [game_world.tscn](game_world.tscn).

## 操作方式 | Controls and Flow

### 戰前操作 | Pre-battle Controls

- `Q / E`：旋轉視角。
- 滑鼠滾輪：縮放鏡頭。
- 左鍵點擊角色：選取角色並開啟個別調整選單。
- 左鍵拖曳角色：調整站位。
- 左側與右側支線選單：設定目前關卡的支線任務條件。
- `開始本回合模擬`：啟動自動戰鬥。

- `Q / E`: rotate the camera.
- Mouse wheel: zoom the camera.
- Left click a unit: select the unit and open the unit-specific adjustment panel.
- Drag with left mouse button: reposition selected units.
- Left/right side-mission selectors: choose the current side-mission condition for the level.
- `開始本回合模擬`: start the auto-battle simulation.

### 目前遊玩流程 | Current Play Loop

1. 專案啟動後直接載入第一關。
2. 玩家可在下方控制區調整站位、能力點數與支線目標。
3. 啟動模擬後，戰鬥會自動進行直到分出勝負或時間結束。
4. 結算面板顯示結果，若勝利則目前流程會以前進到下一個線性關卡為主。

1. The project currently loads the first level immediately on startup.
2. The player can adjust placement, stat points, and side-mission settings in the lower control panel.
3. Once simulation starts, combat runs automatically until victory, defeat, or timeout.
4. A settlement overlay shows the result, and the current progression flow mainly advances linearly to the next level.

## 專案結構 | Project Structure

```text
.
├─ project.godot                  # Godot project entry and main-scene config
├─ game_world.tscn                # Current playable battle scene
├─ Scripts/
│  ├─ GameBoard.gd                # Main battle flow, UI construction, progression handling
│  ├─ BoardMap.gd                 # Procedural board mesh and obstacle generation
│  └─ data/
│     ├─ CharacterDef.gd          # Character resource definition
│     ├─ CharacterDatabase.gd     # Character lookup/build helpers
│     ├─ LevelDef.gd              # Level resource definition
│     ├─ LevelDatabase.gd         # Level lookup by id
│     ├─ SkillDef.gd              # Skill resource definition
│     ├─ TeamSetupDef.gd          # Team layout definition
│     └─ UnitPlacementDef.gd      # Per-unit placement/override definition
├─ Data/
│  ├─ characters_db.tres          # Registered character resources
│  ├─ levels_db.tres              # Registered playable levels
│  ├─ Characters/                 # Character resources
│  ├─ Levels/                     # Level and team-setup resources
│  └─ Skills/                     # Skill resources
├─ Scenes/
│  └─ Maps/                       # Board scenes such as default_board and ridge_board
└─ addons/github_copilot/         # Editor plugin, not core gameplay runtime
```

## 核心系統概覽 | Core Systems

### 戰鬥流程 | Battle Flow

[Scripts/GameBoard.gd](Scripts/GameBoard.gd) 是目前專案的核心控制器。它同時負責：

- 建立戰鬥用 2.5D 場景與 UI
- 載入關卡與地圖
- 套用隊伍配置與角色資料
- 管理戰鬥流程、回合時間與結算畫面
- 顯示支線條件與當前結果

[Scripts/GameBoard.gd](Scripts/GameBoard.gd) is the central controller of the current project. It currently owns:

- building the 2.5D battle scene and runtime UI
- loading levels and maps
- applying team setup and character data
- running combat, timers, and settlement UI
- showing side-mission state and current results

### 地圖系統 | Board and Map System

[Scripts/BoardMap.gd](Scripts/BoardMap.gd) 會動態生成格狀地圖、高低差與中央障礙物，作為不同關卡場景的基礎。

[Scripts/BoardMap.gd](Scripts/BoardMap.gd) procedurally generates the tile-based board, terrain height variation, and central obstacles used by the playable map scenes.

### 資料驅動資源 | Data-driven Resources

- [Scripts/data/LevelDef.gd](Scripts/data/LevelDef.gd)：定義關卡顯示名稱、地圖、隊伍、規則覆寫與額外 metadata。
- [Scripts/data/LevelDatabase.gd](Scripts/data/LevelDatabase.gd)：提供依 id 查找關卡的能力，但目前主要流程仍偏向線性 index 推進。
- [Data/levels_db.tres](Data/levels_db.tres)：目前已掛入兩個可玩主關卡資源。

- [Scripts/data/LevelDef.gd](Scripts/data/LevelDef.gd): defines level display name, map, teams, rule overrides, and extra metadata.
- [Scripts/data/LevelDatabase.gd](Scripts/data/LevelDatabase.gd): provides level lookup by id, although the current runtime flow still behaves mostly like linear index-based progression.
- [Data/levels_db.tres](Data/levels_db.tres): currently registers two main playable level resources.

## 內容資產摘要 | Content Snapshot

### 關卡資源 | Level Resources

- `level_001_opening.tres`
- `level_002_ridge.tres`
- `level_001_opening_left.tres` / `level_001_opening_right.tres`
- `level_002_ridge_left.tres` / `level_002_ridge_right.tres`

Note: `*_left.tres` and `*_right.tres` are currently team setup resources, not standalone branching campaign nodes.

### 角色資源 | Character Resources

- `archer_basic.tres`
- `bloodlord_basic.tres`
- `fighter_basic.tres`
- `healer_basic.tres`
- `tank_basic.tres`

### 技能資源 | Skill Resources

- `arrow_shot.tres`
- `combo_slash.tres`
- `fortress_taunt.tres`
- `healing_wave.tres`
- `vampiric_drain.tres`

## 已知限制 | Current Limitations

- 目前沒有主選單，啟動後直接進入戰鬥場景。
- 目前沒有正式的存檔 / 讀檔流程。
- 關卡推進仍以線性流程為主，尚未做成劇情分支樹狀圖。
- 關卡間對話演出尚未建立。
- 流程控制、戰鬥邏輯與 UI 建構目前大量集中在 [Scripts/GameBoard.gd](Scripts/GameBoard.gd)。
- README 所描述的 branch demo 與 narrative flow 目前仍屬規劃中內容。

- There is no main menu yet; the project starts directly in the battle scene.
- There is no formal save/load flow yet.
- Level progression is still mostly linear and has not been turned into a branching campaign tree.
- Inter-level dialogue presentation has not been implemented.
- Flow control, combat logic, and UI construction are still heavily concentrated in [Scripts/GameBoard.gd](Scripts/GameBoard.gd).
- Any branching demo and narrative flow described below are roadmap items, not current features.

## Roadmap 摘要 | Roadmap Summary

以下是目前 demo 的主要目標。

The following items describe the current target direction for the demo.

1. 建立主選單 UI，提供新遊戲、讀取進度、設定與離開遊戲。
2. 建立真正寫入 `user://` 的進度存檔系統。
3. 把線性關卡推進改成三層樹狀分支關卡圖。
4. 讓同一關依不同支線完成結果解鎖不同後續節點。
5. 加入經典左右角色站位、底部對話框的關卡間對話系統。
6. 整理目前流程架構，降低 [Scripts/GameBoard.gd](Scripts/GameBoard.gd) 的耦合度。

1. Build a main menu UI with New Game, Load Game, Settings, and Quit.
2. Add real progression save data written to `user://`.
3. Replace linear level progression with a three-layer branching campaign tree.
4. Unlock different downstream nodes based on different side-mission outcomes from the same level.
5. Add a classic left-portrait, right-portrait, bottom dialogue-box presentation for inter-level scenes.
6. Refactor the current flow architecture to reduce coupling inside [Scripts/GameBoard.gd](Scripts/GameBoard.gd).

## TODO 分類整理 | Categorized TODO

### 1. 流程外殼 | Flow Shell

- 新增遊戲入口場景，讓專案不再直接進入戰鬥。
- 建立主選單、讀取、設定、離開遊戲的基本流程。
- 讓戰鬥結束後回到進度流程層，而不是直接假設進入下一個 index 關卡。

- Add a real application entry scene so the project no longer boots directly into battle.
- Implement the base flow for Main Menu, Load, Settings, and Quit.
- Route battle completion back to a progression layer instead of assuming the next level index.

### 2. 存檔與分支進度 | Save and Branching Progression

- 設計 `user://` 存檔格式，記錄目前節點、已解鎖節點、已完成結果與設定。
- 將關卡載入流程改為以 level id / node id 為主，而不是以陣列順序為主。
- 建立 campaign graph 資料，定義三層節點、解鎖條件與分支結果。

- Design a `user://` save format that stores current node, unlocked nodes, completion results, and settings.
- Switch level loading to level-id / node-id driven flow instead of array-order assumptions.
- Create a campaign graph resource that defines three-layer nodes, unlock rules, and branch outcomes.

### 3. UI 與關卡圖 | UI and Campaign Map

- 以左到右樹狀圖取代目前的下拉式關卡選擇。
- 顯示節點狀態：鎖定、已解鎖、已完成、目前所在。
- 將目前功能型 UI 整理成更一致的視覺版型。

- Replace the current level dropdown with a left-to-right branching node map.
- Show clear node states: locked, unlocked, completed, and current.
- Bring the current functional UI toward a more consistent visual presentation.

### 4. 劇情與對話 | Narrative and Dialogue

- 建立關卡前後的對話資料格式。
- 支援左右角色槽位、講者名稱、文字內容與可替換肖像貼圖。
- 把對話系統放在戰鬥流程之外，作為節點進入前/完成後的演出層。

- Define data resources for pre-level and post-level dialogue.
- Support left/right portrait slots, speaker names, dialogue text, and swappable portrait textures.
- Keep dialogue outside the battle loop as a presentation layer before and after campaign nodes.

### 5. 關卡與內容資料 | Level and Content Data

- 將 demo 擴展為三層分支內容，而不只是兩個線性主關卡。
- 清楚區分 campaign node 與 team setup resource，避免把 `*_left` / `*_right` 命名誤當成分支節點。
- 補齊不同分支對應的對話與關卡資源。

- Expand the demo content into a three-layer branching structure instead of two linear main levels.
- Clearly separate campaign nodes from team setup resources so `*_left` / `*_right` files are not mistaken for branch nodes.
- Add the required dialogue and level resources for each branch path.

### 6. 程式整理 | Codebase Cleanup

- 把流程管理、存檔、對話、分支圖 UI 從 [Scripts/GameBoard.gd](Scripts/GameBoard.gd) 拆分出去。
- 讓 [Scripts/data/LevelDatabase.gd](Scripts/data/LevelDatabase.gd) 的 id-based 查找成為主要使用路徑。
- 視需要補上架構說明與更多開發文件。

- Split flow control, save handling, dialogue, and campaign-map UI concerns out of [Scripts/GameBoard.gd](Scripts/GameBoard.gd).
- Promote id-based lookup in [Scripts/data/LevelDatabase.gd](Scripts/data/LevelDatabase.gd) into the main level-loading path.
- Add architecture notes and further development documentation as the project grows.

## 倉庫備註 | Repository Notes

- Git remote 已設定為 GitHub `origin`。
- 目前文件以 README 作為第一份專案整理文件。
- `addons/github_copilot/` 為編輯器插件程式碼，不是主要遊戲玩法核心。

- A GitHub `origin` remote is already configured for the repository.
- This README is intended to be the first consolidated project-facing document.
- `addons/github_copilot/` contains editor plugin code and is not the main gameplay runtime.

## 後續建議 | Suggested Next Steps

1. 先實作主選單與存檔外殼，再開始做分支關卡圖。
2. 在擴充分支內容前，先決定 campaign graph 與 dialogue 資料格式。
3. 之後可補上截圖、GIF 或更細的架構文件，讓公開 repo 更容易理解。

1. Implement the main menu and save shell first, then build the branching campaign map on top of it.
2. Lock down the campaign graph and dialogue data format before adding more branch content.
3. Add screenshots, GIFs, or deeper architecture documentation later to improve public repository onboarding.