# RoN_Custom 解包源

这是 `out\pakchunk1600-RoN_Custom_P.pak` 的解包内容,可直接改、可直接重打

## 改动清单

| 文件 | 改动 |
| --- | --- |
| `Config/AILevelData.ini`、`Config/Difficulties/*.ini` | 嫌犯 `MaxSuspects` 99、`MinSuspects` 50、分组 20/5；平民 25/15；陷阱 20/20；`SwatHealth` 3000 |
| `Content/Blueprints/Characters/BasePlayer.uexp` | 玩家血量 float 160 → 3000(@3988/@3992) |
| `ArmorRevised/Armor_Heavy_V2`、`Armor_Light_V2`、`Armor_NoArmor` | 插槽 11/13/9 → 100 |
| `ArmorMaterials/AM_Ceramic` | 吸收 0.4→1.0、耐久 4.0→1e10、计数 6→10 |
| `ArmorRevised/Facewear/BP_Facewear_Gasmask` | 耐久 1.0→1e10、受击系数 0.25→0 |
| `WeaponsRevised/Grenade_Flashbang_V2` | 半径 1000→4000 |
| `WeaponsRevised/Grenade_CSGas_V2` | 半径 700→4000 |

## 重打

```
tools\repak.exe pack mod\RoN_Custom out\pakchunk1600-RoN_Custom_P.pak --version V11 --compression Oodle
```

打出来的包放 `ReadyOrNot\Content\` 根；`Content\Paks\mods\` 里若有同名旧包必须先挪走,否则游戏加载旧包

## 备注

- 所有改动都是在官方 2026-12-04 新版基线上做的
- 头盔只动了防毒面罩；凯夫拉/钢板、其余头盔、烟雾/破片、投掷物持续与眩晕字段都因未验证已回退
- 运行时回血/移速脚本在 `mod\RoNCombatTweaks\main.lua`,当前禁用且未验
