# 弹药扩展(17 种特供弹)

整表覆盖 `Content/Blueprints/DataTables/AmmoDataTable`:原版 41 行原样保留,末尾追加 17 行特供弹
不动原有行,因此对任何引用原版行的枪都是零回归

## 产物

- `Content/Blueprints/DataTables/AmmoDataTable.uasset` / `.uexp`:改过的整表(58 行)
- `ammo-rows.json`:加行规格(行名/基准行/字段值),`UAssetCli addrows` 读它
- `row-fields.json`:`AmmoVariety` 标签规格,`UAssetCli setrowfields` 读它
- `Content/`、`Plugins/`:71 把被改武器的成品资产(65 把主包 + 6 把 DLC),直接当打包源
- 打包产物:`out/pakchunk1610-Mod_AmmoExpansion_P.pak`(146 项,约 520KB,V11/Oodle),装到 `ReadyOrNot/Content/Paks/mods/`

## 重打

```
mkdir stage\ReadyOrNot
xcopy mods\ammo-expansion\Content stage\ReadyOrNot\Content /E /I /Y
xcopy mods\ammo-expansion\Plugins stage\ReadyOrNot\Plugins /E /I /Y
tools\repak.exe pack stage out\pakchunk1610-Mod_AmmoExpansion_P.pak --version V11 --compression Oodle
```

资产已在仓里,别再只拷 `AmmoDataTable`:那样会把 144 项的包覆盖成 2 项

从原版表重做(需要 `Binaries\Win64\Mappings.usmap`):

```
tools\repak.exe unpack <pakchunk0> -o work\ammo -i ReadyOrNot/Content/Blueprints/DataTables/AmmoDataTable.uasset -i ReadyOrNot/Content/Blueprints/DataTables/AmmoDataTable.uexp
dotnet tools\uassetapi\cli\bin\Release\net10.0\UAssetCli.dll addrows work\ammo\ReadyOrNot\Content\Blueprints\DataTables\AmmoDataTable.uasset mods\ammo-expansion\ammo-rows.json <out>.uasset <usmap>
```

## 新增行

| 行名 | 基准行 | 要点 |
| --- | --- | --- |
| 556x45_M995 | 556x45FMJ | 无视护甲,穿透 1500,耐久 2.5 |
| 556x45_Mk262 | 556x45JHP | 穿透 500,臂腿 1.3,致伤 80 |
| 300AAC_AP | 300AACFMJ | 无视护甲,穿透 1200,耐久 2.8 |
| 545x39_7N39 | 545x39FMJ | 无视护甲,穿透 1400 |
| 6.5x48_AP | 6.5x48FMJ | 无视护甲,穿透 1800,耐久 3.0 |
| 762x39_BP | 762x39FMJ | 无视护甲,穿透 1600,耐久 3.0 |
| 762x51_M993 | 762x51FMJ | 无视护甲,穿透 2500,耐久 4.0 |
| 4.6x30_DM11 | 4.6x30FMJ | 无视护甲,穿透 800 |
| 57x28_SS190 | 57x28FMJ | 无视护甲,穿透 750 |
| 9x19_7N31 | 9x19FMJ | 无视护甲,穿透 650 |
| 10x25_Underwood | 10x25FMJ | 无视护甲,穿透 800,臂腿 1.2 |
| 45ACP_RIP | 45JHP | 穿透 300,臂腿 1.5,致伤 85 |
| 12ga_Flechette | 12gaBuck | 16 针,无视护甲,穿透 600 |
| 12ga_Sabot | 12gaSlug | 无视护甲,穿透 2000,耐久 5.0,头 5.0 |
| 12ga_MagnumBuck | 12gaBuck | 12 弹丸,穿透 300,臂腿 1.6 |
| 357_HardCast | 357FMJ | 无视护甲,穿透 900 |
| 50AE_Juggernaut | 50AEFMJ | 伤害 65,无视护甲,穿透 1200 |

全部新行 `RicochetChance = 0.0001`(避开 float 写 0 的异常)

## 名称与介绍

- 标签只放弹种,不带口径:配装台已经单列一行显示口径,再带一次就是 `7.62X51MM 7.62X51 FMJ` 这种重复
- 新增 17 行同时给独立 `AmmoVariety` GUID(`5A1000NN…`),沿用基准行 GUID 会被界面并到基准弹那一条上
- 新增行 `AmmoDescription` 改挂同类型家族键:AP/BP/HC→`ammo.MidCaliber.FMJ`、OTM→`ammo.MidCaliber.JHP`、手枪类→`ammo.SmallCaliber.*`、SABOT→`ammo.Slug`、FLE/MAG→`ammo.Buckshot`
- 自定义介绍文案三条路都不通:① 写回 `loc_ItemDescriptions` 会让游戏异步加载时报 Corrupt data(实测崩);② 把 `AmmoDescription` 改成 `TextHistoryType.None` 内联文本,写回后资产直接退化成 RawExport(实测);③ `RoNCustomAmmoNamer` 纯 Lua 改显示名,但 UE4SS 3.0.1 不支持向 FText 写入(`push_textproperty ... not supported`)
- 重打顺序:`addrows`(ammo-rows.json)→ `setrowfields`(row-fields.json)

## 文本校准(2026-12-13)

按 72 把玩家武器逐把核对「弹药行 vs 枪口径」,又抓出 4 把枪的 `CurrentAmmoType.AmmoCaliber` 文本写错,已修:

| 枪 | 原文本 | 改为 |
| --- | --- | --- |
| BP_Primary_GA12_SBS | 5.56x45 | 12 Gauge |
| BP_Primary_MK17 | 5.56x45 | 7.62x51mm |
| Primary_MP17 | 4.6x30FMJ | 9x19mm |
| Primary_RTWC | 5.56x45 | 6.5x48mm |

- 表内 `6.5x48FMJ/JHP` 两行口径原文带弹种后缀,改为 `6.5x48mm`
- 工具:`setstructtext <资产> <CDO> <结构属性> <子字段> <值> <out> [usmap]`

## 口径对齐(2026-12-13 补)

原版有 6 把枪的 `AmmunitionTypes` 与自身 `CurrentAmmoType` 口径对不上,已按 CDO 口径重挂:

| 枪 | 原挂 | 改为 |
| --- | --- | --- |
| Primary_MCX / Primary_F90 | 556x45FMJ/JHP | 300AACFMJ, 300AACJHP, 300AAC_AP |
| Primary_DDM4PDW | 300AACFMJ/JHP | 556x45FMJ, 556x45JHP, 556x45_M995, 556x45_Mk262 |
| Secondary_FN509 | 9x19FMJ/JHP | 57x28FMJ, 57x28JHP, 57x28_SS190 |
| Primary_UMP9 | 9x19FMJ/JHP | 45FMJ, 45JHP, 45JHP_S, 45ACP_RIP |
| Primary_MK18_Blue | 9x19JHP | 556x45FMJ, 556x45JHP, 556x45_M995, 556x45_Mk262 |

工具:`setnamearray <武器> <CDO> AmmunitionTypes <列表> <out> [usmap]`(整体替换,不追加)

## 弹药显示名

标签只写弹种,口径交给配装台那一行显示;原版 40 行与新 17 行同一套(`row-fields.json`):

- 原版:`FMJ/JHP`、`Buck/Slug/Beanbag/Breach/Flash`、`Taser`、`Pepperball`、`Sawn-off`、`JHP-S`
- 新增:`AP`、`OTM`、`BP`、`HC`、`RIP`、`FLE`、`SABOT`、`MAG`
- 顺手修了 `6.5x48` 两行口径原文写成 `6.5x48FMJ` 的问题,改为 `6.5x48mm`
- 新增:`5.56 AP`、`5.56 OTM`、`.300 AP`、`5.45 AP`、`6.5 AP`、`7.62 BP`、`7.62 AP`、`4.6 AP`、`5.7 AP`、`9mm AP`、`10mm HC`、`.45 RIP`、`12ga FLE/SABOT/MAG`、`.357 HC`、`.50 AP`
- 新增行同时给独立 `AmmoVariety` GUID(`5A1000NN…`):沿用基准行 GUID 会被界面并到基准弹那一条上
- 上述全部写在 `row-fields.json` 一份规格里,一次 `setrowfields` 应用
- 穿甲型 14 行按方案补 `ArmouredHitsChance = 1.0`(`row-ahc.json`)

## 已知与未验

- `AmmoCaliber` / `LoadoutIcon` 沿用基准行;`LoadoutIcon` 是图标索引,新弹图标与基准弹相同
- 新行已在配装台出现(5.56 变 4 条),选弹机制确认可用
- 已装进游戏 `Paks\mods\`,块号 1610 高于现役 1600,两者资产不重叠

## 武器侧(2026-12-13 补)

- 可选弹种写在武器蓝图 CDO 的 `AmmunitionTypes` 数组里,新行必须挂进该数组才会出现在配装台
- 工具:`addname <武器.uasset> <CDO导出名> AmmunitionTypes <新行名> <out> [usmap]`
- 已处理 71 把:主包 65 把(`WeaponsRevised/`)+ DLC 6 把
- DLC 已补:`BP_Primary_Mossberg590Mv2`、`_FDE`、`BP_Primary_GA12_SBS`(这三把从 `mods/v1.6-clean` 的 12 发底板改,避免 1610 顶掉 1600 的弹容)、`BP_Secondary_G18C`、`Primary_RTWC`(6.5x48)、`Primary_KRISSVector`
- DLC 跳过:`BP_Primary_GA12_SBSLL`(豆袋)、`Primary_W870LL_FlashThunder`(闪光弹)
- 跳过 8 把:`MK18_Blue`、`G19_Blue`(单弹种变体)、`P250`(9x17 不在扩展范围)、`VKS`、`VKS_V2`、`TCR`、`Pepperball_MLO`(辣椒球)、`W870LL`(训练豆袋)
- 只动玩家武器,嫌犯武器不在本包

## 后坐力(同一包)

- 旧做法是 Lua 运行时按字段名乘系数,部分字段名在武器类上不存在(如 `RecoilMultiplierYaw`),属于空打
- 改成 201 的做法:用 `mulprops` 把同一条系数表静态烤进这 65 把武器的 CDO,数值表不变
- 命中字段:`RecoilFireStrength`、`RecoilFireStrengthFirst`、`RecoilAngleStrength`、`RecoilRandomness`、`FirstShotRecoil`、`ADSRecoilMultiplier`、`RecoilFireADSModifier`、`RecoilMultiplierPitch`、`FirstShotSpread`、`ADSSpreadMultiplier`、`VelocitySpreadMultiplier`
- Lua 里的运行时乘法已删,避免二次相乘