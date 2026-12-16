# mods 分版本解包源

每个版本是一棵完整 `ReadyOrNot/` 树,可直接改、可直接 repak pack

> 2026-12-13 清理:v1、v2、v3、v4、v5、v6、v7、v8、v9、v1.0、v1.1、v1.2、v1.3、v1.4、v1.5 的目录已删(v1.6-full 与 v1.5 等价),下表保留作版本史;需要旧树时用 `git log --all -- <路径>` 找提交再 `git show <提交>:<路径>` 取回

| 版本 | 文件数 | 内容 | 状态 |
| --- | --- | --- | --- |
| v1.3 | 50 | 现役整合包(原记 v13)：玩家/SWAT 血量 3000、嫌犯 99/平民 25、投掷物与护甲材质、头盔耐久、CS 毒气持续 25 秒 | 已装，仅启动、血量、移速验过 |
| v1.4 | 56 | v1.3 + 590M/590M FDE/GEN-12 SBS 弹匣 12 发(`AmmoMax` 10/10/5→12，DLC3/DLC5 蓝图覆盖) | 已装，待进游戏验 |
| v1.5 | 90 | v1.4 + 持刀嫌犯归零(`MaxMeleeSuspects` 全0) + 嫌犯自杀关闭(17张 `AIDataTable` 的 `bCanEverSuicide` 全false) | 已装，待进游戏验 |
| v1.6-clean | 124 | 全 34 张关卡 `AIDataTable`(补齐漏网 17 张主线/DLC 表)统一禁自杀、删普通非 VIP 平民行(保留 Valley/Lawmaker/Beachfront/Island/Throttle/Dealer 等 VIP 剧情行) + ini 设平民 1/1(分组与游走全 0)、陷阱全 0、炸弹 1 颗/3600 秒 | 已装，待验 |
| v1.6-full | 124 | 全 34 张关卡 `AIDataTable` 统一禁自杀且保留完整平民行 + 平民 25/15、陷阱 20/20 满档 + 炸弹 1 颗/3600 秒，与 clean 二选一 | 备用 |
| v1.2 | 50 | v1.1 + 毒气与破片伤害归零 | 已装，未单独验 |
| v1.1 | 50 | v1.0 + 投掷物眩晕/持续/伤害、凯夫拉与钢板吸收、全部头盔耐久；探针加 inventory 与 HUD | 已装，启动、回血与移速验过 |
| v1.0 | 20 | v9 + 移速 +25%(`BasePlayer.uexp` @544)；玩家与 SWAT 3000、嫌犯 99、护甲插槽自实现同 v9 | 已装，进游戏验过血量与移速 |
| v1 | 22 | 嫌犯 30/20、平民 25/15、陷阱 20/20；嫌犯 400、SWAT 2000、平民 300；玩家 1500；陶瓷插板、三件护甲插槽、防毒面罩、闪光/毒气/震撼 40 米 | 未实测 |
| v2 | 30 | v1 + 标准/无配件/夜视/护目镜四件头盔耐久；难度表加嫌犯反应 0.8s、锁定 0.5s、每 10 米丢 0.35 度 | 未实测 |
| v3 | 50 | 嫌犯 99/50、SWAT 3000、玩家 3000；凯夫拉/钢板吸收、其余头盔、烟雾/破片、投掷物眩晕持续；嫌犯反应精度回原版 | 启动崩溃 |
| v8 | 14 | v7 去掉三件护甲插槽(那组补丁是崩溃元凶),插槽交给现有 MoreSlots mod；配置与其余资产同 v7 | 待实测 |
| v7 | 20 | v6 基础上修正精度方向：`SwatAccuracy` 6.0→0.5(该值越小越准,6.0 等于把队友变瞎) | 待实测 |
| v6 | 20 | v5 + 射速按原版减半(0.05/0.025/0.1/0.25)；`MaxBombs`/`BTMaxBombs`/爆炸背心上下限/`SuicideChance` 全部归零,场景炸弹与炸弹人不生成；视野保持原版 | 待实测 |
| v5 | 20 | v4 + SWAT 数值补齐：血 3000、视觉反应 0.02、听觉 0.05、锁敌 0.02、精度 6.0、每米丢失 0.02、每 10 米 0、每 20 米 +0.02、追踪 10s、射速 0.07/0.03/0.12/0.3 | 待实测 |
| v4 | 20 | 回退推断项,只留现成 mod 验证过的改动：玩家 3000、陶瓷插板、三件护甲插槽、防毒面罩、闪光/毒气 40 米、嫌犯 99/50、SWAT 3000 | 待实测 |

## 重打

各版本已平铺为 `mods/vN/Config`、`mods/vN/Content`(v1.4 起多一层 `mods/vN/Plugins`,用于覆盖 DLC 武器蓝图)

pak 内部路径必须带 `ReadyOrNot/`,所以打包前在临时目录套一层:

```
mkdir stage\ReadyOrNot
把 mods\v1.6-clean\ 下所有内容拷进 stage\ReadyOrNot\
tools\repak.exe pack stage out\pakchunk1600-Mod_RoN_Custom_P.pak --version V11 --compression Oodle
```

## 安装

- 包放 `ReadyOrNot\Content\Paks\mods\`
- 同目录不要留同名旧包,否则加载的是旧包(2026-12-12 踩过)

## 备注

- 平民数量上限只是「随机追加」；每关 `AIDataTable_<关卡>` 里还有写死的 `cv_*` 平民出生行(0–12个/关),把它们删掉才是真的无平民 —— `UAssetCli delrows <资产> cv_ <输出> [usmap]`
- 人质数/陷阱数在自定义任务页对应的项只有 Count 上下限与 Roaming；实测另有 `MinTrapsPrePlaced`(每关最低预置陷阱)会绕过上限,已一并归零
- Hostage Rescue 类关卡(Campus/Club/Gas/Hotel/Narcos/Penthouse)的人质由 `AIDataTable_*` 里的 `Civilian_Hostage` 原型按关卡布置,不吃数量上限,配置层清不掉
- v1.6-clean 把平民归零：依赖「必须解救特定平民」的关卡可能刷不出目标而无法结算,碰到就把 `.offpak` 换回 Full 版
- 版本号从 2026-12-13 起按 1.x 记：v10→`v1.0`、v11→`v1.1`、v12→`v1.2`、v13→`v1.3`；`v1`–`v9` 保持原名不改
- 全部改动基于官方 2026-12-04 新版基线
- v3 崩溃原因未定位,整版回退；v4 只保留有现成 mod 背书的字节改动
- 运行时脚本源码已模块化到 `mods\RoNCombatTweaks\Scripts\`（入口 main.lua + config/core/ui/modules），当前启用(`mods.txt` 里 `RoNCombatTweaks : 1`),同步后游戏内 Scripts 副本与仓库逐字节一致
- 安全默认(2026-12-16):未验原生UFunction默认停用(F8/F9/F10/F11、自动收枪/捆绑/汇报/解锁、平民投降);默认只做字段级被动动作与F5合匣;详情见 `mods\RoNCombatTweaks\README.md`
- `mods\ammo-expansion` 为独立弹药扩展包(整表覆盖 AmmoDataTable 加 35 行特供弹,块号 1610),见其 README
