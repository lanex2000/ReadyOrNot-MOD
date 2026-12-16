# RoNCombatTweaks 使用手册（v4.4）

面向 Ready or Not（UE 5.3 + RE-UE4SS v4.0.0）的运行时战斗与 QOL 增强脚本。
源码：`mods/RoNCombatTweaks/main.lua`｜游戏内加载路径：`ReadyOrNot/Binaries/Win64/ue4ss/Mods/RoNCombatTweaks/Scripts/main.lua`。

---

## 一、热键总表（已避开 UH-60 键位）

触发或切换时，屏幕上方会弹出 3.5 秒青色中文状态提示（同时写入 `Binaries/Win64/ue4ss/UE4SS.log`）。

| 热键 | 归属 | 功能说明 |
| --- | --- | --- |
| **`F5`** | RoNCombatTweaks | **按弹种合并 / 恢复弹匣**：按 `AmmoType` 把主/副武器同弹种弹匣合并为 1 个满匣（如 AP 30×3 → 90×1、JHP 30×3 → 90×1）；再按一次按**当前实际剩余发数**无损拆回原容量，不刷弹不吞弹 |
| **`F6`** | UH-60 Air Support | 呼叫 / 撤离黑鹰空中支援（默认也支持手持平板 → `AIR` 标签页） |
| **`F7`** | UH-60 Air Support | 重设黑鹰盘旋目标点 |
| **`F8`** | RoNCombatTweaks | **自动拉人冲脸开关**：按 `人数 / 2` 秒动态节拍分波调动 6 米外最近的 1–5 名存活嫌犯，并每 2 秒同步续推最近最多 6 人（4.5 米停步护栏），直到全图清光或再按 `F8` 手动中止 |
| **`F9`** | RoNCombatTweaks | **嫌犯 Eco 手枪局**：缴掉全图存活嫌犯主武器，逼切手枪 |
| **`F10`** | RoNCombatTweaks | **嫌犯长枪局**：从 8 款步枪池（`AK102`/`AK103`/`M4A1`/`MK18`/`HK416`/`G36C`/`FAL`/`SCARL`）随机给全图存活嫌犯发步枪 |
| **`F11`** | RoNCombatTweaks | **切换平民行为模式**：`自觉投降不起身` ↔ `往出口跑` |

---

## 二、常驻自动功能（全部串行跑在 GameThread）

| 模块 | 触发周期 | 行为说明 |
| --- | --- | --- |
| **血量 / 移速 / 回血 / 清伤** | 1s | 玩家与 SWAT 血量置 `3000`、`MaxWalkSpeed = 450`；每秒回血 5%、自动止血并重置肢体伤势与腿部减速；玩家清伤同步刷新纸娃娃 `W_DamagePaperdoll_C` |
| **玩家自身免控** | 1s | 仅对玩家生效（SWAT 本身不吃负面），清除闪光/毒气/震撼/压制，适配 40 米大范围投掷物 |
| **SWAT 感知拉宽** | 开局一次 | 按 `SightConfig` / `HearingConfig` 配置对象去重拉宽视野（上限 22000）与听觉（上限 20000），治背身发呆 |
| **运行时后坐力压制** | 2s（去重） | 对玩家背包内主/副武器（含第三方枪 mod）的 11 项后坐力/散布字段乘 `0.25`（`0.5 × 0.5`），每把枪仅乘一次 |
| **禁劫持 & 禁处决人质** | 实时钩子 + 2s | 拦截 `TakeHostageActivity`（松手时间归零）并清零 `KillHostageChanceAnimNotify` 处决概率 |
| **自动完成平民/炸弹目标** | 开局 5s 起 | 自动将 `RescueAllOfTheCivilians` 与 `DefuseBombThreats` 置为完成；**不碰** `BringOrderToChaos` 与 `RescueCivilianByTag`（VIP） |
| **全图自动解锁门** | 开局 4s | 解锁全图 `Door` 锁门，防止冲脸嫌犯被锁门卡死 |
| **平民免伤保护** | 15s（去重） | 对场上 `CivilianCharacter` 设 `bCanBeDamaged = false`，防高溅射弹/流弹误杀平民引发队友反水 |
| **禁持刀嫌犯** | 15s（去重） | 清零嫌犯近战刀伤害并移除 `MeleeWeapon`（与 ini `MaxMeleeSuspects = 0` 双保险） |
| **自动收枪 / 捆人 / 报死** | 15s（单轮限 4 人） | 原生 `CanBeCollected()` 收落地武器，普通掉落武器无主复核后直接销毁防 SWAT 复捡（不动任务证物箱）；站/跪姿投降嫌犯与活平民自动 `ArrestComplete`；死亡、断肢与晕厥布娃娃统一走 `Server_ReportTarget` 安全汇报，并实时拦截 SWAT 重复收尾活动 |
| **警局大厅守卫** | 常驻 | 在 `RoN_Station` / `Lobby` / `MainMenu` 自动跳过战局收枪、捆人、解锁门、自动目标等逻辑，只保留血量/移速/后坐力/`F5` 合匣 |
| **盾牌闪光调参** | 开局一次 | 对 `BP_BallisticShield_MW3` CDO 设 `FlashCount = 6`、`FlashCD = 15.0` |

---

## 三、顶部常用开关（`main.lua` 第 47–64 行）

改完保存后，执行同步命令即可热重载（游戏已开启 `EnableAutoReloadingLuaMods = 1`，无需重启）：

- `TARGET_HP = 3000.0` / `TARGET_WALK = 450.0`
- `RECOIL_RUNTIME_MULT = 0.5 * 0.5`（设为 `1.0` 关闭）
- `RUSH_MIN_DIST = 600.0` / `RUSH_STOP_RADIUS = 450.0`（厘米）
- `AUTO_COMPLETE_CIV_BOMB = true`（玩 `v1.6-full` 想手动救人拆弹时改 `false`）
- `AUTO_SWEEP_INTERVAL = 15`（收枪/捆人/报死周期，秒）
- `CIV_BEHAVIOR_MODE = "surrender"`（`"surrender"` / `"exit"` / `"off"`）

---

## 四、一键打包与同步（`tools/sync.ps1`）

```powershell
# 仅同步 Lua（游戏开着可直接热重载）
.\tools\sync.ps1 -Target lua

# 默认重打 Clean 版(1600) + 同步 Lua
.\tools\sync.ps1

# 重打全部包(clean/full/ammo/zh)并同步 clean + ammo + zh + lua（需先关闭游戏）
.\tools\sync.ps1 -Target all

# 切换游戏为 Full 满档版（自动移除冲突的 Clean 包）
.\tools\sync.ps1 -Target full
```

---

## 五、后续待办（已探明口子，待排期）

- **动态补刷嫌犯（突破地图出生点硬上限）**：
  - 实证入口：复用地图原生 `/Script/ReadyOrNot.AISpawn`（自带合法 NavMesh 坐标、本关嫌犯原型、武器与 GOAP Controller）；
  - 思路：筛选离玩家 **15 米开外**且原 `SpawnedCharacter` 已死/已捆的 `AISpawn`，清空 `SpawnedCharacter` 后调用原生生成函数（首跑挂 `probeFunctionsOnce("AISpawn", ...)` 锁真函数名）；
  - 待定项：触发方式（热键 `F4` 手动刷波 vs 场上存活 `< 15` 自动补刷）与单局总增援上限（如 `100` / `150` / `200`）。

---
*整理落款：`Gemini 4 Neon`*
