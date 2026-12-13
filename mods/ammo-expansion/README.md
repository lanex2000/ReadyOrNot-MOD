# 弹药扩展(17 种特供弹)

整表覆盖 `Content/Blueprints/DataTables/AmmoDataTable`:原版 41 行原样保留,末尾追加 17 行特供弹
不动原有行,因此对任何引用原版行的枪都是零回归

## 产物

- `Content/Blueprints/DataTables/AmmoDataTable.uasset` / `.uexp`:改过的整表(58 行)
- `ammo-rows.json`:加行规格(行名/基准行/字段值),`UAssetCli addrows` 读它
- `Content/Localization/Game/en/loc_ItemDescriptions.uasset` / `.uexp`:新增 17 条中文名称与介绍
- 打包产物:`out/pakchunk1610-Mod_AmmoExpansion_P.pak`(134 项,V11/Oodle),装到 `ReadyOrNot/Content/Paks/mods/`

## 重打

```
mkdir stage\ReadyOrNot\Content\Blueprints\DataTables
copy mods\ammo-expansion\Content\Blueprints\DataTables\AmmoDataTable.* stage\ReadyOrNot\Content\Blueprints\DataTables\
tools\repak.exe pack stage out\pakchunk1610-Mod_AmmoExpansion_P.pak --version V11 --compression Oodle
```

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

- 每行 `AmmoVariety` 用独立 GUID(`5A1000NN…`)并带标签(M995/Mk262/SABOT 等),配装台标题显示 `<口径> <标签>`
- `AmmoDescription` 指向新增本地化键(键名即行名),文案在 `Content/Localization/Game/en/loc_ItemDescriptions`,17 条中文
- 重打顺序:`addrows`(ammo-rows.json)→ `setrowfields`(row-fields.json)→ `addstrtable`(loc-entries.json)

## 已知与未验

- `AmmoVariety` / `AmmoCaliber` / `AmmoDescription` / `LoadoutIcon` 直接沿用基准行,没有生成新 GUID 与本地化键;配装界面如果读这几项,新弹会显示成基准弹的名字与图标
- 新行能否被原版武器选到未验:取决于武器蓝图是否按口径枚举弹药行;若配装台看不到新行,就只能改成「改现有行数值」这条保底路
- 已装进游戏 `Paks\mods\`,块号 1610 高于现役 1600,两者资产不重叠

## 武器侧(2026-12-13 补)

- 可选弹种写在武器蓝图 CDO 的 `AmmunitionTypes` 数组里,新行必须挂进该数组才会出现在配装台
- 工具:`addname <武器.uasset> <CDO导出名> AmmunitionTypes <新行名> <out> [usmap]`
- 已处理 65 把玩家武器(全部 `Primary_*`/`Secondary_*`),按各枪现有行名映射同口径新弹种
- 跳过 8 把:`MK18_Blue`、`G19_Blue`(单弹种变体)、`P250`(9x17 不在扩展范围)、`VKS`、`VKS_V2`、`TCR`、`Pepperball_MLO`(辣椒球)、`W870LL`(训练豆袋)
- 只动玩家武器,嫌犯武器不在本包

## 后坐力(同一包)

- 旧做法是 Lua 运行时按字段名乘系数,部分字段名在武器类上不存在(如 `RecoilMultiplierYaw`),属于空打
- 改成 201 的做法:用 `mulprops` 把同一条系数表静态烤进这 65 把武器的 CDO,数值表不变
- 命中字段:`RecoilFireStrength`、`RecoilFireStrengthFirst`、`RecoilAngleStrength`、`RecoilRandomness`、`FirstShotRecoil`、`ADSRecoilMultiplier`、`RecoilFireADSModifier`、`RecoilMultiplierPitch`、`FirstShotSpread`、`ADSSpreadMultiplier`、`VelocitySpreadMultiplier`
- Lua 里的运行时乘法已删,避免二次相乘