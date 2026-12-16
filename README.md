# 严阵以待(Ready or Not) MOD 工作区

自用工作目录。工具、解包素材、产出包都收在这里，不再散落到 Tools 与 Cache。

远端(公开)：https://github.com/lanex2000/ReadyOrNot-MOD

## 结构

- tools\  repak.exe(读写 pak v11)、oo2core_9_win64.dll(Oodle 解压，repak 需要)；uassetapi\cli\ = 自建 UAssetAPI 命令行(tojson/fromjson/usmap 查询/数值与文本修改)；fmodel\、hexeditor\、sysinternals\、ue4ss\ 逐件约定见 tools\README.md；同步打包统一走 tools\sync.ps1
- work\   解包素材。vanilla2\ = 旧版官方 BasePlayer 原始件；upd-baseplayer\ = 2026-12-04 更新后的新版官方件(mod300hp 已清理)
- build\  旧构建源已清(hp400 过期删除)；现行解包源在 mods\v1.6-clean、v1.6-full
- mods\   分版本解包源(v1.6-clean、v1.6-full,平铺 Config/Content/Plugins)、翻译修正 mods\zh-fix、模块化 Lua 源码 mods\RoNCombatTweaks\Scripts\；`mods\cmb` = 官方自定义任务(Mission Builder)解包源,见其 README；打包前在临时目录套 ReadyOrNot 层
- 注意(2026-12-16):RoNCombatTweaks 未验原生UFunction默认停用(F8/F9/F10/F11、自动收枪/捆绑/汇报/解锁、平民投降);默认只做字段级动作与F5合匣,实验开关见 mods\RoNCombatTweaks\README.md
- out\    产出的 mod 包，命名 pakchunkNN-名称_P.pak
- docs\   工作记录(工作记录.md)与原版数据快照(弹药表.md：41行×11字段原值)

## 已核实的环境事实

- 引擎 UE 5.3（UE4SS 启动时 PS 扫描实测；pak 版本 11 是 4.27 与 5.x 共用，不能据 pak 版本反推引擎）
- pak 头部 magic 0x5A6F12E1 写在包尾，不在包头
- 索引明文，挂载点 ./../../../，无需 AES key
- 包内资源是 Oodle 压缩，repak 配 oo2core_9_win64.dll 可直接解
- 游戏加载 mod 的两个位置：官方 mod 目录 Content\Paks\mods\（大人指定），以及 Content\ 根目录（现装的那批老 mod 都在这里）
- 包命名 pakchunkNN-名称_P.pak，无 .sig 也能加载
- 装目录内未见 EasyAntiCheat；单机侧无拦截
- 官方 300HP mod = BasePlayer.uasset 完全一致 + BasePlayer.uexp 仅 3 字节差异：两处 float 160.0→300.0，一处 uint16 276→275

## 关键路径

- 游戏: E:\SteamLibrary\steamapps\common\Ready Or Not\ReadyOrNot
- 可改数值的位置: 血量/护甲在 Blueprints\Characters\BasePlayer；弹药在 Blueprints\DataTables\AmmoDataTable；伤害衰减在 Blueprints\Items\DamageCurves\Curve_Damage_*
- 行为/逻辑: 需 UE4SS(Lua)，装到 Binaries\Win64，可撤(dwmapi.dll)

## 常用命令

```
tools\repak.exe list <pak>
tools\repak.exe unpack <pak> -o <dir> -f -q
tools\repak.exe get <pak> <内部路径> > 文件    # 二进制建议用 node/pwsh 定位写入
tools\repak.exe pack <目录> out\<名>.pak --version V11
.\tools\sync.ps1 -Target all
.\tools\sync.ps1 -Target zh              # 自动重编 Game.locres 后打包同步 `pakchunk1620-Mod_ZH_Fix_P.pak`，源在 mods\zh-fix
.\tools\sync.ps1 -Target lua             # 同步 mods\RoNCombatTweaks\Scripts\ 全部 Lua 到 UE4SS Scripts\
```

## UE4SS（2026-12-13 升级 RE-UE4SS v4.0.0）

- 旧版 v3.0.1 解包留档在 `tools\ue4ss\v3.0.1`,当前装的是 RE-UE4SS v4.0.0
- v4 布局:`dwmapi.dll` 在 `Binaries\Win64` 根,`UE4SS.dll`、`UE4SS-settings.ini`、`Mods\` 都在 `Binaries\Win64\ue4ss\` 下;脚本 mod 放 `ue4ss\Mods\<名字>`,启用写 `ue4ss\Mods\mods.txt`
- 升级前旧文件备份在 `E:\Dev\Cache\dsh-scratch\20261213-ue4ss\backup301`(原 `dwmapi.dll` / `UE4SS.dll` 已改名 `.bak301` 留在 Win64 根部)
- 热载:实测 `HotReloadKey = F11` 不生效,已改用 `EnableAutoReloadingLuaMods = 1`(改 `Scripts\` 下文件自动重载,下次启动后生效)
- 脚本 mod 的实际加载路径是 `<Mod>\Scripts\main.lua`,不是 `<Mod>\main.lua`;改完必须同步到 `Scripts\`
- 日志：`Binaries\Win64\ue4ss\UE4SS.log`（`Win64\UE4SS.log` 为旧版 v3 遗留）；GUI 控制台默认隐藏（`GuiConsoleEnabled=1, Visible=0`）
- 启用方式：脚本 mod 放 `Binaries\Win64\ue4ss\Mods\<名字>\Scripts\main.lua`，配 `enabled.txt`，并在 `ue4ss\Mods\mods.txt` 加一行 `<名字> : 1`
- 卸载：删 dwmapi.dll、UE4SS.dll、UE4SS-settings.ini、README.md、Changelog.md、Mods\ 即可
- 实测：Steam 启动后 UE4SS 注入成功，Lua 事件循环已起；无 Steam 时直接跑 exe 会静默退出（UE4SS 日志停在 Constructed 15/23）

## 已产出的包

- 公共底子(v1.5 起)：安全版 + SWAT 数值 + 禁炸弹 + 投掷物/材质/头盔 + 移速与后坐力 + 三把霰弹枪弹匣 12 发 + 持刀嫌犯归零 + 嫌犯自杀关闭；嫌犯上限 99/下限 50；版本沿革见 mods\README.md
- 命名统一 `pakchunk<块号>-Mod_<名字>_P.pak`
- out\pakchunk1600-Mod_RoN_Custom_Clean_P.pak：v1.6-clean（124 项，全 34 张表禁自杀+仅留 VIP 平民行，ini 非 VIP 平民 1/1、陷阱全 0、炸弹 1 颗/3600 秒），源在 mods\v1.6-clean，已装进游戏 Content\Paks\mods\
- out\pakchunk1600-Mod_RoN_Custom_Full_P.pak：v1.6-full（124 项，全 34 张表禁自杀+保留全部平民行，平民 25/15、陷阱 20/20 满档，炸弹 1 颗/3600 秒），源在 mods\v1.6-full，放 out 备用
- out\pakchunk1610-Mod_AmmoExpansion_P.pak：弹药扩展(35 行特供弹 + 76 把玩家武器挂新弹种 + 后坐力静态烤制)，源在 mods\ammo-expansion，块号 1610
- out\pakchunk1620-Mod_ZH_Fix_P.pak：简中翻译修正，源在 mods\zh-fix（patches.json → build-locres.mjs → Content\Localization\Game\zh\Game.locres），块号 1620
- 换版：把 `out` 里对应的 pak 复制进 `mods`、覆盖同名文件即可(停用件别放 mods 目录——实测游戏启动会清掉非 `.pak` 文件，`.offpak` 两次消失)
- 注意：Content 根目录另有 pakchunk1000-Mods_300HP_P.pak 与 pakchunk1500-RoN_HP400_P.pak 也改同一资产，1600 优先，其余会被盖住

## 安装与卸载

- 装：把 `out\pakchunk1600-Mod_RoN_Custom_Clean_P.pak`(或 `_Full_`)、`out\pakchunk1610-Mod_AmmoExpansion_P.pak` 与 `out\pakchunk1620-Mod_ZH_Fix_P.pak` 一起复制到 `ReadyOrNot\Content\Paks\mods\`（或用 sync.ps1）
- 先清 `Content\Paks\mods\` 里的同名旧包，否则游戏会加载旧包(2026-12-12 实测踩过)
- 卸：删除该 pak 即可；Lua 源码在 `mods\RoNCombatTweaks\Scripts\`（入口 Scripts\main.lua，模块 config/core/ui/modules），当前启用(`mods.txt` 里 `RoNCombatTweaks : 1`），同步后游戏内 Scripts 副本与仓库逐字节一致

## UE4SS 探测结论

- 角色类链：BasePlayer_C → ReadyOrNot.PlayerCharacter → ReadyOrNot.ReadyOrNotCharacter → Engine.Character → Engine.Pawn → Engine.Actor
- 血量不挂在角色本体上，而是组件 ReadyOrNot.ReadyOrNotCharacter:CharacterHealth；另有 BleedComponent(BandageCount 等)、ArmorVisualizationComponent
- PlayerCharacter 上的数值项：RunSpeed、WalkSpeedMultiplier、SpeedModifier_Aim/Crouch/Sprint/SprintMax/SprintTime、ForwardStrafeSpeedMultiplier、MaxRunSpeedPercent、RecoilSpeed、MeleeDamage、GasDamageDecay 等
- 探测脚本已从游戏目录删除；脚本内容见本目录 work\dumps\（未落盘则抄 UE4SS.log）

## 待办(2026-12-12 复核)

- 待验：v1.4 三把霰弹枪弹匣 12 发、CS 毒气 25 秒、投掷物那组数值，进游戏确认
- 待定：弹药表(穿甲/爆头倍率)与敌人护甲表是否要动
- 当前未验清单见 docs\工作记录.md 第五节(已按 2026-12-13 现状重写)
