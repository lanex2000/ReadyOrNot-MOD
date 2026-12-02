# 严阵以待(Ready or Not) MOD 工作区

自用工作目录。工具、解包素材、产出包都收在这里，不再散落到 Tools 与 Cache。

## 结构

- tools\  repak.exe(读写 pak v11)、UAssetGUI.exe(资产转 JSON，本机启动异常待换)、repak.zip、oo2core_9_win64.dll(Oodle 解压，repak 需要)
- work\   解包素材。vanilla2\ = 官方 BasePlayer 原始件，mod300hp\ = 300HP mod 解出的件，lists\ = pakchunk0/99 全路径清单(各 39 万行/1 万余行)
- out\    产出的 mod 包，命名 pakchunkNN-名称_P.pak

## 已核实的环境事实

- 引擎 UE 5.3（UE4SS 启动时 PS 扫描实测；pak 版本 11 是 4.27 与 5.x 共用，不能据 pak 版本反推引擎）
- pak 头部 magic 0x5A6F12E1 写在包尾，不在包头
- 索引明文，挂载点 ./../../../，无需 AES key
- 包内资源是 Oodle 压缩，repak 配 oo2core_9_win64.dll 可直接解
- 游戏加载 mod 的两个位置：官方 mod 目录 Content\Paks\mods\（大人指定），以及 Content\ 根目录（现装的那批老 mod 都在这里）
- 包命名 pakchunkNN-名称_P.pak，无 .sig 也能加载
- 装目录内未见 EasyAntiCheat；单机侧无拦截
- 官方 300HP mod = BasePlayer.uasset 完全一致 + BasePlayer.uexp 仅 3 字节差异：两处 float 160.0→300.0，一处 int 20→19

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
```

## UE4SS（2026-11-24 实测可用）

- 版本 v3.0.1（解包留档 tools\ue4ss\v3.0.1），装进 ReadyOrNot\Binaries\Win64
- 装入的文件：dwmapi.dll、UE4SS.dll、UE4SS-settings.ini、README.md、Changelog.md、Mods\（含 mods.txt 与官方示例 mod）
- 日志：Win64\UE4SS.log；GUI 控制台默认隐藏（GuiConsoleEnabled=1, Visible=0）
- 自建 Lua mod 放 Win64\Mods\<名字>\scripts\main.lua，配 enabled.txt，并在 mods.txt 加一行 <名字> : 1
- 卸载：删 dwmapi.dll、UE4SS.dll、UE4SS-settings.ini、README.md、Changelog.md、Mods\ 即可
- 实测：Steam 启动后 UE4SS 注入成功，Lua 事件循环已起；无 Steam 时直接跑 exe 会静默退出（UE4SS 日志停在 Constructed 15/23）

## 已产出的包

- out\pakchunk1500-RoN_HP400_P.pak：BasePlayer 血量 160 → 400（改 .uexp 两个 float，2 字节）。测试产物，已从游戏目录撤下，未留在游戏里
- 构建源目录 build\hp400\，与原版差异仅 2 字节
- 注意：Content 根目录另有 pakchunk1000-Mods_300HP_P.pak 也改同一资产，两个同时存在时只有一个生效，测前建议挪走一个

## UE4SS 探测结论

- 角色类链：BasePlayer_C → ReadyOrNot.PlayerCharacter → ReadyOrNot.ReadyOrNotCharacter → Engine.Character → Engine.Pawn → Engine.Actor
- 血量不挂在角色本体上，而是组件 ReadyOrNot.ReadyOrNotCharacter:CharacterHealth；另有 BleedComponent(BandageCount 等)、ArmorVisualizationComponent
- PlayerCharacter 上的数值项：RunSpeed、WalkSpeedMultiplier、SpeedModifier_Aim/Crouch/Sprint/SprintMax/SprintTime、ForwardStrafeSpeedMultiplier、MaxRunSpeedPercent、RecoilSpeed、MeleeDamage、GasDamageDecay 等
- 探测脚本已从游戏目录删除；脚本内容见本目录 work\dumps\（未落盘则抄 UE4SS.log）

## 未完成

- UAssetGUI 在本机启动即崩(异常处理里写剪贴板，后台会话拿不到剪贴板)；需换 UAssetAPI 自建 CLI 或其他工具，才能做需要改名/改结构的编辑
- 待定：目标数值(血量/护甲/伤害倍率/弹药)与是否安装 UE4SS
