# RoNCombatTweaks 使用手册（v4.4 安全降级版）

面向 Ready or Not（UE 5.3 + RE-UE4SS v4.0.0）的运行时战斗与 QOL 增强脚本.

- 源码:`mods/RoNCombatTweaks/Scripts/main.lua` + `config.lua` + `core/{safe_ue,lifecycle,scheduler}.lua` + `ui/toast.lua` + `modules/*.lua`.
- 游戏内加载路径:`ReadyOrNot/Binaries/Win64/ue4ss/Mods/RoNCombatTweaks/Scripts/main.lua`.
- 2026-12-16:旧单文件`mods/RoNCombatTweaks/main.lua`已删除;同步工具`tools/sync.ps1 -Target lua`同步整个Scripts目录.
- **未验原生API默认停用**:阶段一usmap只给出字段,未提供这些UFunction的正式参数签名;以下原生方法/RPC在运行期未经反射确认,默认不自动执行,也不以pcall保护宣称安全:
  - `Server_ReportTarget`、`ArrestComplete`、`OnRep_EvidenceState`、`Surrender`、`UnlockDoor`、`Unlock`
  - `RemoveInventoryItem`、`EquipItem`、`MoveToActor`、`SetFocus`、`ReportNoiseEvent`、`ConfigureSense`、`StopBleeding`、`ResetAllLimbHealth`、`ResetAllLimbTickets`、`SetHealthStatus`、`UpdateHealthBP`、`SetCanBeDamaged`、`SetActorHiddenInGame`、`SetActorEnableCollision`、`GetDefaultObject`
  - 旧`LoadAsset`与裸`world:SpawnActor`已删除.

## 一、默认开关与降级(关键)

`Scripts/config.lua`默认值:

| 配置 | 默认值 | 含义 |
| --- | --- | --- |
| `AUTO_COLLECT_WEAPONS` | `false` | 自动收枪/证物迁移默认停用(需同时打开`EXPERIMENTAL_EVIDENCE_COLLECT`) |
| `AUTO_ARREST_ENABLED` | `false` | 自动捆绑/自动汇报默认停用(需同时打开`EXPERIMENTAL_ARREST_REPORT`) |
| `AUTO_UNLOCK_DOORS` | `false` | 自动解锁门默认停用(需同时打开`EXPERIMENTAL_UNLOCK_DOORS`) |
| `CIV_BEHAVIOR_MODE` | `off` | 平民行为默认关闭;F11默认停用(需`EXPERIMENTAL_CIVILIAN_BEHAVIOR=true`) |
| `EXPERIMENTAL_NATIVE_METHODS` | `false` | 玩家/SWAT原生方法、持刀隐藏/碰撞、平民SetCanBeDamaged、盾牌CDO等默认不调 |
| `EXPERIMENTAL_F8_RUSH` | `false` | F8自动拉人默认停用 |
| `EXPERIMENTAL_F9_ECO` | `false` | F9 Eco默认停用 |
| `EXPERIMENTAL_F10_RIFLE` | `false` | F10无已确认生成签名,保持停用(即使改true也不执行) |
| `EXPERIMENTAL_CIVILIAN_BEHAVIOR` | `false` | 平民投降/往出口默认停用 |
| `EXPERIMENTAL_ARREST_REPORT` | `false` | 自动汇报/ArrestComplete默认停用 |
| `EXPERIMENTAL_EVIDENCE_COLLECT` | `false` | 自动收枪/证物OnRep默认停用 |
| `EXPERIMENTAL_UNLOCK_DOORS` | `false` | 自动解锁门默认停用 |
| `RECOIL_RUNTIME_MULT` | `1.0` | pakchunk1610 CDO已按字段静态烘焙约0.4/0.5/0.6;禁止再叠旧0.25 |
| `TICK_INTERVAL_MS` | `1000` | 主循环间隔 |
| `AUTO_SWEEP_INTERVAL` | `15` | 15秒节拍(仅控制默认字段级动作的周期) |
| `HOTKEY_COOLDOWN` | `0.35` | 热键限流秒 |

启动时还会写`UE4SS.log`并尝试弹Toast: "未验原生API默认停用: F8/F9/F10/F11与自动收枪/捆绑/汇报/解锁; 详见UE4SS.log".

## 二、热键状态

| 热键 | 默认状态 | 说明 |
| --- | --- | --- |
| F5 | **可用(字段级)** | 两趟ForEach合并/恢复弹匣,优先`MagIndex`当前槽;仅改`Ammo`/`AmmoMax`字段与结构体,不调用未验原生方法 |
| F8 | **未验默认停用** | 需`EXPERIMENTAL_F8_RUSH=true`才启用;否则Toast提示停用 |
| F9 | **未验默认停用** | 需`EXPERIMENTAL_F9_ECO=true`;否则提示停用;启用时仍依赖未正式确认的RemoveInventoryItem/EquipItem |
| F10 | **停用** | 无已确认的生成/入包函数签名;旧加载/裸生成已删除;按F10只提示停用 |
| F11 | **未验默认停用** | 需`EXPERIMENTAL_CIVILIAN_BEHAVIOR=true`;默认CIV_BEHAVIOR_MODE=off;否则Toast提示停用 |

## 三、默认被动字段级动作(无未验原生UFunction调用)

- 玩家/SWAT血量、移速、回血、免责字段复位、腿部减速字段、SWAT感知字段、SWAT/CDO字段:只做字段读写;涉及`ConfigureSense/StopBleeding/ResetAllLimb*/SetHealthStatus/UpdateHealthBP/GetDefaultObject`的调用在`EXPERIMENTAL_NATIVE_METHODS=false`时跳过.
- 玩家免控:仅把`bRepStunned/bStunAimLocked/GasDamage*/StunMovementSpeedMultiplier/FearSuppressionScale/BoneSuppressionAmount`等字段复位;阶段一未确认`EndStun`签名,不调用.
- 平民免伤:默认仅写`civ.bCanBeDamaged=false`;调用`SetCanBeDamaged`需`EXPERIMENTAL_NATIVE_METHODS=true`.
- 自动完成`RescueAllOfTheCivilians`/`DefuseBombThreats`目标:仅写`ObjectiveStatus=1`,不调候选完成函数、不手工Broadcast.
- 禁劫持:仅周期把`TakeHostageActivity.TimeToSurrenderHostage`归零;不注册半构造hook,不调用Abort/Finish/End/Cancel,不清KillHostageChance字段(字段名未查清).
- 禁持刀:默认只把`MeleeDamage=0/bApplyBleed=false`及交互组件的字段关掉;隐藏/禁碰撞需`EXPERIMENTAL_NATIVE_METHODS=true`.
- F10停用、自动收枪/自动捆绑/自动汇报/自动解锁/平民投降默认停用,分别保留`EXPERIMENTAL_*`开关作显式实验入口;这些实验入口即使打开也属于运行期未验,不得当作已修复.

## 四、常驻安全底座

- `core/safe_ue.lua`:isAlive拆分`IsValid`/`HasAnyFlags`(失败即false)/`IsActorBeingDestroyed`仅对`IsA("/Script/Engine.Actor")`对象调用(失败即false);对象TArray先`snapshotObjectArray`.
- `main.lua`:用`debug.getinfo(1,"S").source`取Scripts目录,去重前置注入`package.path`.
- `core/scheduler.lua`:下一次tick写在`ExecuteInGameThread`回调末尾;延迟回调只传原始值,禁止闭包捕获UObject.
- `ui/toast.lua`:UserWidget只用`WidgetBlueprintLibrary:Create`;TextBlock用`StaticConstructObject(tCls,tree,FName(""))`并`SetFont`;绑定worldKey/session,切图不强拆旧控件.

## 五、同步与验证

```powershell
.\tools\sync.ps1 -Target lua              # 同步整个Scripts目录到游戏
.\tools\sync.ps1 -Target zh -PackOnly     # 自动重编locres并打包1620
.\tools\sync.ps1 -Target all              # 重打并同步全部
```

- 2026-12-16:12个Lua通过luaparser语法解析;UAssetCli通过dotnet build;scratch下sync lua/zh/clean通过;未启动游戏/UE4SS,实机行为未验.
- 旧单文件`mods/RoNCombatTweaks/main.lua`已回收站;脚本改动只在仓库,游戏安装目录Scripts需按发布流程同步后才生效.
