# 弹药扩展(35 种特供弹,一期 17 + 二期 15 + 补三)

整表覆盖 `Content/Blueprints/DataTables/AmmoDataTable`:原版 41 行原样保留,末尾追加 35 行特供弹(全表 76 行)
不动原有行,因此对任何引用原版行的枪都是零回归

## 产物

- `Content/Blueprints/DataTables/AmmoDataTable.uasset` / `.uexp`:改过的整表(76 行)
- `ammo-rows.json`:加行规格(行名/基准行/字段值),`UAssetCli addrows` 读它
- `row-fields.json`:`AmmoVariety` 标签规格,`UAssetCli setrowfields` 读它
- `Content/`、`Plugins/`:76 把被改武器的成品资产(67 把主包,含 `MK18_Blue`、`P250` + 9 把 DLC),直接当打包源
- 打包产物:`out/pakchunk1610-Mod_AmmoExpansion_P.pak`(154 项,约 558KB,V11/Oodle),装到 `ReadyOrNot/Content/Paks/mods/`

## 重打

```
mkdir stage\ReadyOrNot
xcopy mods\ammo-expansion\Content stage\ReadyOrNot\Content /E /I /Y
xcopy mods\ammo-expansion\Plugins stage\ReadyOrNot\Plugins /E /I /Y
tools\repak.exe pack stage out\pakchunk1610-Mod_AmmoExpansion_P.pak --version V11 --compression Oodle
```

资产已在仓里,别再只拷 `AmmoDataTable`:那样会把 154 项的包覆盖成 2 项

从原版表重做(需要 `Binaries\Win64\Mappings.usmap`):

```
tools\repak.exe unpack <pakchunk0> -o work\ammo -i ReadyOrNot/Content/Blueprints/DataTables/AmmoDataTable.uasset -i ReadyOrNot/Content/Blueprints/DataTables/AmmoDataTable.uexp
dotnet tools\uassetapi\cli\bin\Release\net10.0\UAssetCli.dll addrows work\ammo\ReadyOrNot\Content\Blueprints\DataTables\AmmoDataTable.uasset mods\ammo-expansion\ammo-rows.json <out>.uasset <usmap>
dotnet tools\uassetapi\cli\bin\Release\net10.0\UAssetCli.dll setrowfields <out>.uasset mods\ammo-expansion\row-fields.json <final>.uasset <usmap>
```

第二步不能漏:只跑 `addrows` 会得到没有标签、没有独立 GUID、也没 `ArmouredHitsChance` 的半成品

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
| 12ga_Flechette | 12gaBuck | 12 针,伤害 22.5,无视护甲,穿透 450 |
| 12ga_Sabot | 12gaSlug | 无视护甲,穿透 2000,耐久 5.0,头 5.0 |
| 12ga_MagnumBuck | 12gaBuck | 12 弹丸,穿透 300,臂腿 1.6 |
| 357_HardCast | 357FMJ | 无视护甲,穿透 900 |
| 50AE_Juggernaut | 50AEFMJ | 伤害 65,无视护甲,穿透 1200 |

全部新行 `RicochetChance = 0.0001`(避开 float 写 0 的异常)

## 名称与介绍

- 标签只放弹种,不带口径:配装台已经单列一行显示口径,再带一次就是 `7.62X51MM 7.62X51 FMJ` 这种重复
- 新增 17 行同时给独立 `AmmoVariety` GUID(`5A1000NN…`),沿用基准行 GUID 会被界面并到基准弹那一条上
- 新增行 `AmmoDescription` 改挂同类型家族键:AP/BP/HC→`ammo.MidCaliber.FMJ`、OTM→`ammo.MidCaliber.JHP`、手枪类→`ammo.SmallCaliber.*`、SABOT→`ammo.Slug`、FLE/MAG→`ammo.Buckshot`
- 自定义介绍文案三条路都不通:① 写回 `loc_ItemDescriptions` 会让游戏异步加载时报 Corrupt data(实测崩);② 把 `AmmoDescription` 改成 `TextHistoryType.None` 内联文本,写回后资产直接退化成 RawExport(实测);③ `RoNCustomAmmoNamer` 纯 Lua 改显示名,UE4SS 3.0.1 不支持向 FText 写入;已升级到 RE-UE4SS v4.0.0(2026-12-13),待游戏内验证能否生效
- 重打顺序:`addrows`(ammo-rows.json)→ `setrowfields`(row-fields.json,一份规格里含标签、独立 GUID、描述键、`ArmouredHitsChance=1.0` 与 6.5x48 口径修正)

## 文本校准(2026-12-13)

按 74 把玩家武器逐把核对「弹药行 vs 枪口径」,抓出 5 把枪的 `CurrentAmmoType.AmmoCaliber` 文本写错(4 把为原版,`Primary_MP7` 为 `4.6x30FMJ` 带弹种后缀),已修:

| 枪 | 原文本 | 改为 |
| --- | --- | --- |
| BP_Primary_GA12_SBS | 5.56x45 | 12 Gauge |
| BP_Primary_MK17 | 5.56x45 | 7.62x51mm |
| Primary_MP17 | 4.6x30FMJ | 9x19mm |
| Primary_MP7 | 4.6x30FMJ | 4.6x30mm |
| Primary_RTWC | 5.56x45 | 6.5x48mm |

- 表内 `6.5x48FMJ/JHP` 两行口径原文带弹种后缀,改为 `6.5x48mm`
- 工具:`setstructtext <资产> <CDO> <结构属性> <子字段> <值> <out> [usmap]`

## 口径对齐(2026-12-13 修正)

原版武器多数由父类克隆,`CurrentAmmoType` 常残留父类占位值,**不能拿它反推弹种**,真实口径以原版 `AmmunitionTypes` 为准
`2394cba` 曾按 CDO 反推改反 5 把,之后已改回:

| 枪 | 真实口径 | 现行 `AmmunitionTypes` |
| --- | --- | --- |
| Primary_MCX / Primary_F90 | 5.56x45mm | 556x45FMJ, 556x45JHP, 556x45_M995, 556x45_Mk262 |
| Primary_DDM4PDW | .300 BLK | 300AACFMJ, 300AACJHP, 300AAC_AP |
| Secondary_FN509 | 9x19mm | 9x19FMJ, 9x19JHP, 9x19_7N31 |
| Primary_UMP9 | 9x19mm | 9x19FMJ, 9x19JHP, 9x19_7N31 |

`Primary_MK18_Blue` 改挂 556x45 符合真实口径,保留
这 5 把的 `CurrentAmmoType.AmmoCaliber` 显示文本同时用 `setstructtext` 校正过

工具:`setnamearray <武器> <CDO> AmmunitionTypes <列表> <out> [usmap]`(整体替换,不追加)

## 弹药显示名

标签只写弹种,口径交给配装台那一行显示;原版 40 行与新 17 行同一套(`row-fields.json`):

- 原版:`FMJ/JHP`、`Buck/Slug/Beanbag/Breach/Flash`、`Taser`、`Pepperball`、`Sawn-off`、`JHP-S`
- 新增:`AP`、`OTM`、`BP`、`HC`、`RIP`、`FLE`、`SABOT`、`MAG`
- 顺手修了 `6.5x48` 两行口径原文写成 `6.5x48FMJ` 的问题,改为 `6.5x48mm`
- 新增行同时给独立 `AmmoVariety` GUID(`5A1000NN…`):沿用基准行 GUID 会被界面并到基准弹那一条上
- 上述全部写在 `row-fields.json` 一份规格里,一次 `setrowfields` 应用;含穿甲型 14 行的 `ArmouredHitsChance = 1.0`
- `setrowfields` 只在规格显式给出 `value` 时才覆写文本 Key,只给 `civ` 不会清空 GUID(旧版本会清空,已修)

## 二期新增(2026-12-14,15 种)

在一期 17 行基础上按口径补 15 行,全表 **73 行**(原版 41 + 新增 32),新行 GUID 顺延 `5A100011`–`5A10001F`:

| 行名 | 基准行 | 标签 | 要点 |
| --- | --- | --- | --- |
| 300AAC_VMAX | 300AACJHP | VMAX | 穿透 200,臂腿 1.4,致伤 90 |
| 300AAC_Sub | 300AACFMJ | SUB | 伤害 42,穿透 450,耐久 5.0 |
| 6.5x48_ELD | 6.5x48JHP | ELD | 伤害 40,穿透 600,致伤 85 |
| 762x39_8M3 | 762x39JHP | 8M3 | 伤害 38,穿透 400,致伤 90 |
| 762x51_ELD | 762x51JHP | ELD | 伤害 45,穿透 700,致伤 95 |
| 762x51_M198 | 762x51FMJ | DUP | 双弹丸 + 球扫,单头伤害 20,穿透 900 |
| 4.6x30_Action | 4.6x30JHP | ACT | 穿透 250,臂腿 1.3 |
| 57x28_SS198 | 57x28JHP | SS198 | 伤害 36,穿透 280 |
| 9x19_HST | 9x19JHP | HST | 伤害 38,穿透 350 |
| 9x19_RIP | 9x19JHP | RIP | 穿透 200,臂腿 1.45,致伤 80 |
| 10x25_XTP | 10x25JHP | XTP | 伤害 42,穿透 300,臂腿 1.5 |
| 45ACP_THV | 45FMJ | THV | 无视护甲,穿透 700 |
| 45ACP_Super | 45FMJ | SUP | 伤害 58,耐久 8.0 |
| 357_XTP | 357JHP | XTP | 伤害 48,头 7.0,致伤 90 |
| 50AE_Spall | 50AEJHP | SPALL | 伤害 70,溅射 35/180 |

- 挂载按口径追加到对应武器(`addname` 只追加、不重跑 `mulprops`,避免后坐力二次相乘):.300→2 行、6.5x48→1、7.62x39→1、7.62x51→2、4.6→1、5.7→1、9x19→2、10mm→1、.45→2、.357→1、.50 AE→1
- 5.56 与 12ga 这期没有新行,对应武器不追加
- `762x51_M198` 与 `50AE_Spall` 已抽查:`ProjectileCount=2`、`bUseSphereTrace=true`、`SpallingDamage/Radius` 均成功序列化

## 补三(2026-12-14)

| 行名 | 基准行 | 标签 | 要点 |
| --- | --- | --- | --- |
| 9x17_AP | 9x17FMJ | AP | 无视护甲,穿透 450,挂 `Secondary_P250`,补齐最后一把实弹手枪 |
| 556x45_M198 | 556x45FMJ | DUP | 双弹丸 + 球扫,单头伤害 20,穿透 900,挂全部 5.56 武器 |
| 12ga_Frag12 | 12gaSlug | FRAG | 伤害 60,低穿透 120,溅射 60/320,挂全部 12ga 武器 |

顺手把机制字段补了几行:`45ACP_Super`/`10x25_XTP`/`762x51_ELD`/`762x39_8M3` 的 `HitsChance=1.0`(必打断),`45ACP_RIP` 与 `762x39_8M3` 的 `ArteryHitChance` 提到 0.8/0.7

## 已知与未验

- `AmmoCaliber` / `LoadoutIcon` 沿用基准行;`LoadoutIcon` 是图标索引,新弹图标与基准弹相同
- 新行已在配装台出现(5.56 变 4 条),选弹机制确认可用
- 已装进游戏 `Paks\mods\`,块号 1610 高于 1600;其中 3 把 DLC 霰弹(`590M`、`590M FDE`、`GA-12 SBS`,共 6 个文件)与 1600 重叠,1610 用 1600 的 12 发底板,弹容继承不倒退

## 武器侧(2026-12-13 补)

- 可选弹种写在武器蓝图 CDO 的 `AmmunitionTypes` 数组里,新行必须挂进该数组才会出现在配装台
- 工具:`addname <武器.uasset> <CDO导出名> AmmunitionTypes <新行名> <out> [usmap]`
- 已处理 76 把:主包 67 把(`WeaponsRevised/` + `MK18_Blue` + `P250`)+ DLC 9 把
- DLC 已补:`BP_Primary_Mossberg590Mv2`、`_FDE`、`BP_Primary_GA12_SBS`(这三把从 `mods/v1.6-clean` 的 12 发底板改,避免 1610 顶掉 1600 的弹容)、`BP_Secondary_G18C`、`Primary_RTWC`(6.5x48)、`Primary_KRISSVector`、`BP_Secondary_LARGrizzly` / `_Chrome`(即目录里的 MK-V / MK-V HC,.50 AE)、`BP_Pis_Secondary_S2011`(即 S2011-P,9x19)
- 命名注意:`BP_Pis_Secondary_S2011` 文件名是 `BP_Pis_` 前缀,按 `Primary_/Secondary_` 扫会漏,以后扫武器要把 `BP_Pis_`/`BP_Rif_`/`BP_SMG_`/`BP_WP_` 一并算上
- `BP_Secondary_LARGrizzly` 与 `_Chrome` 原 CDO 口径文本写错成 `.45 ACP`,已按弹种改成 `.50 Action Express`,并挂上 `50AE_Juggernaut`
- DLC 跳过:`BP_Primary_GA12_SBSLL`(豆袋)、`Primary_W870LL_FlashThunder`(闪光弹)
- 跳过:`G19_Blue`(单弹种变体)、`VKS`、`VKS_V2`、`TCR`、`Pepperball_MLO`(辣椒球)、`W870LL`(训练豆袋)、`BP_Secondary_TRP`(辣椒球)、`Primary_TAC700`(辣椒球)、`Primary_S590_Beanbag_V2`(豆袋)、`Secondary_Taser_V2`(电击)
- 预留行:`545x39_7N39`(玩家枪池无 5.45 枪),留表无害
- `50AE_Juggernaut` 已挂 `BP_Secondary_LARGrizzly` 与 `_Chrome`
- 只动玩家武器,嫌犯武器不在本包

## 后坐力(同一包)

- 旧做法是 Lua 运行时按字段名乘系数,部分字段名在武器类上不存在(如 `RecoilMultiplierYaw`),属于空打
- 改成 201 的做法:用 `mulprops` 把同一条系数表静态烤进这 76 把武器的 CDO,数值表不变
- 命中字段:`RecoilFireStrength`、`RecoilFireStrengthFirst`、`RecoilAngleStrength`、`RecoilRandomness`、`FirstShotRecoil`、`ADSRecoilMultiplier`、`RecoilFireADSModifier`、`RecoilMultiplierPitch`、`FirstShotSpread`、`ADSSpreadMultiplier`、`VelocitySpreadMultiplier`
- Lua 里的运行时乘法已删,避免二次相乘