# AGENTS.md — Ready Or Not MOD 工作区

> 2026-12-16 建｜适用于 `E:\Dev\严阵以待MOD`；说明见 `README.md` 与 `mods/README.md`

## 目录

- `mods/`: 分版本解包源(`v1.6-clean`、`v1.6-full`、`ammo-expansion`、`RoNCombatTweaks`、`cmb`)与 Lua 源
- `out/`: 产出 pak(`pakchunk1600-Mod_RoN_Custom_Clean_P.pak`、`_Full_P.pak`、`pakchunk1610-Mod_AmmoExpansion_P.pak`、`pakchunk1620-Mod_ZH_Fix_P.pak` 等)
- `tools/`: repak、oo2core、UAssetAPI、UE4SS、FModel；`work/`: 解包素材；`docs/`: 工作记录与弹药表

## 环境与安装

- 游戏: `E:\SteamLibrary\steamapps\common\Ready Or Not\ReadyOrNot`
- MOD 加载位置: `Content\Paks\mods\`；旧 mod 在 `Content\Paks\` 根
- UE4SS 现为 RE-UE4SS v4.0.0: `dwmapi.dll` 在 `Binaries\Win64`，`UE4SS.dll`/`UE4SS-settings.ini`/`Mods\` 在 `Binaries\Win64\ue4ss\`
- 脚本 mod 放 `ue4ss\Mods\<名字>\Scripts\main.lua`，配 `enabled.txt` 并在 `mods.txt` 启用
- pak 命名 `pakchunkNN-名称_P.pak`；打包用 `tools\repak.exe pack <目录> out\<名>.pak --version V11`

## 规矩

- 改源在 `mods\<版本>` 做；打包放 `out\`；装前清同名旧包
- 停用件别放 `mods` 目录(会清非 pak 文件)
- 不写 `.bak`；临时件放 `E:\Dev\Cache\dsh-scratch\<日期>-<任务>`；文本口径按全局 AGENTS
