# ReadyOrNot-MOD — 严阵以待(Ready or Not) MOD 工作区

> 完整工具链说明、模组清单、原版弹药数据表与工作记录详卷统一归口至 [lanex2000/dev-docs/04-项目文档/ReadyOrNot-MOD](https://github.com/lanex2000/dev-docs/tree/main/04-项目文档/ReadyOrNot-MOD)。

## 目录

- `mods/`：分版本解包源(`v1.6-clean`、`v1.6-full`、`ammo-expansion`、`zh-fix`、`cmb`)与模块化 Lua 源码(`RoNCombatTweaks/Scripts/`)
- `out/`：产出的 `.pak` 模组包(`pakchunk1600` / `1610` / `1620`)
- `tools/`：repak、oo2core、UAssetAPI CLI、UE4SS 与统一同步脚本 `sync.ps1`
- `work/`：官方解包素材与对照件

## 常用同步命令

```powershell
.\tools\sync.ps1 -Target all
.\tools\sync.ps1 -Target zh     # 重编 Game.locres 并同步 pakchunk1620-Mod_ZH_Fix_P.pak
.\tools\sync.ps1 -Target lua    # 同步 RoNCombatTweaks/Scripts/ 到 RE-UE4SS v4.0.0
```