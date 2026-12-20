# AGENTS.md — ReadyOrNot-MOD

> 完整模组文档与数据表详卷见 [lanex2000/dev-docs/04-项目文档/ReadyOrNot-MOD](https://github.com/lanex2000/dev-docs/tree/main/04-项目文档/ReadyOrNot-MOD)。

## 核心规矩

- **引擎与环境**：游戏引擎 UE 5.3，pak v11(Oodle 压缩，无 AES)；现役脚本注入器为 **RE-UE4SS v4.0.0**(`Binaries\Win64\ue4ss\Mods\<Mod>\Scripts\main.lua`)。
- **打包与安装**：改源在 `mods/<版本>` 进行，打包输出至 `out/`，命名 `pakchunkNN-Mod_<名称>_P.pak`；安装前先清游戏 `Content\Paks\mods\` 同名旧包，停用件勿留在该目录。
- **Lua 安全底线**：`RoNCombatTweaks` 未验原生 UFunction 默认停用，仅开启字段级动作与安全模块；不写 `.bak` 物理副本。