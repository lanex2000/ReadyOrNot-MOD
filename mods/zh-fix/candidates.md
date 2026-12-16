# zh-fix 翻译候选清单（待勾选）

扫描基准：`work/locres/zh/Game.locres` 与 `work/locres/en/Game.locres`（2026-12-15 从 `pakchunk0-Windows.pak` 解出）
本清单只列候选项，尚未写入 `patches.json`；勾选后把选中键值补进 `patches.json`，再重跑 `node mods/zh-fix/build-locres.mjs` 与 `.\tools\sync.ps1 -Target zh`

## 已应用（首批 6 键 + 2 个共享字符串兜底键）

见 `mods/zh-fix/patches.json`
两个兜底键与首批键共享同一 `strIdx`，不改会导致分类/物品名残留旧译文：
- `loc_Loadout::class.Launcher` → `发射器`
- `ItemDataTable::/Game/Blueprints/Items/WeaponsRevised/Deployable_M32A1_ItemName` → `M32A1 闪光弹`

## A. M320 / M32A2 口径统一（计划点名）

| Key | 英文原文 | 当前中文 | 建议中文 |
| --- | --- | --- | --- |
| `::096403724044B6B7A49B2890ADC41EAC` | M320 Flash | M320闪光弹 | M320 闪光弹 |
| `::B671291F426B8154FBEDC8AF502A4651` | M320 Gas | M320瓦斯弹 | M320 催泪瓦斯 |
| `::60187F1D449B9F62E20C3D8022306986` | M320 Stinger | M320刺痛弹 | M320 刺痛弹 |
| `::1CCC148A4D251E57830549A2AE1376AF` | M320 with Flashbang | M320闪光弹发射器 | M320 闪光弹发射器 |
| `::34459C654A25737158D9199FED539218` | M320 with Gas | M320瓦斯发射器 | M320 催泪瓦斯发射器 |
| `::D9ACD2034B550BADFEE812B2400AB44C` | M320 with Stinger | M320刺痛弹发射器 | M320 刺痛弹发射器 |
| `::DFE0DD014A2A24A5660C94AC4F2FDD37` | M32A2 Baton | M32A2防暴子弹 | M32A2 防暴子弹 |
| `::729C5C0C4BAF98F1AD63CCAC291B4AAB` | M32A2 Flash | M32A2闪光弹 | M32A2 闪光弹 |
| `::D7F3D15D439D34C1D4BD108DEA453FFE` | M32A2 Gas | M32A2瓦斯 | M32A2 催泪瓦斯 |
| `::E6E84A274B8DA1F64782AC804136309C` | M32A2 Launcher with Batons | M32A2防暴子弹发射器 | M32A2 防暴子弹发射器 |
| `::9DE1545E4BC567CCC225EA9B56DF3181` | M32A2 Launcher with Flash | M32A2闪光弹发射器 | M32A2 闪光弹发射器 |
| `::59EF42034F28C957261F7587FA2C9EEC` | M32A2 Launcher with Gas | M32A2瓦斯发射器 | M32A2 催泪瓦斯发射器 |
| `::606B7E3A4E18BA52A5C64081199C5F2B` | M32A2 Launcher with Stingers | M32A2刺痛弹发射器 | M32A2 刺痛弹发射器 |
| `::17DB218B44743E3A509EE8BDF920493E` | M32A2 Stingers | M32A2刺痛弹 | M32A2 刺痛弹 |

## B. 明显错翻 / 型号错误 / 格式问题

| Key | 英文原文 | 当前中文 | 建议中文 | 备注 |
| --- | --- | --- | --- | --- |
| `ItemDataTable::FAD083CF4A46CAE94201A7BD22241312` | DDM4PDW | DM4PDW | DDM4PDW | 型号漏一个 D |
| `ItemDataTable::/Game/Blueprints/Items/ArmorRevised/Helmet_Goggles_ItemName` | ANTI-FLASH GOGGLES | 防炫护目镜 | 防闪光护目镜 | 错字「炫」 |
| `ItemDataTable::/Game/Blueprints/Items/ArmorRevised/Helmet_Gasmask_V2_ItemName` | CBRN RIOT GASMASK | CBRN暴乱防毒面具 | CBRN防暴防毒面具 | 用词 |
| `ItemDataTable::/Game/Blueprints/Items/ArmorRevised/Helmet_UpArmor_ItemName` | UPARMORING | 上部装甲 | 附加装甲 | 机翻嫌疑，待核 |
| `::DDB707DB49C21FA377EBB5AA31BC730F` | 870MCS <BOLD>(12 Gauge)</> | 870CQB<BOLD>（12号铅弹）</> | 870MCS<BOLD>（12号口径）</> | 型号错成 870CQB |
| `::3A89D6F34193B32339C05288CFC82AAB` | Calico <BOLD>(9x19 mm)</> | 印花布<BOLD>（9x19毫米）</> | Calico<BOLD>（9x19毫米）</> | 型号名误译成「印花布」 |
| `::F1DFF4AD4DA094471CCB809BDD8C7DE1` | LVAR <BOLD>(.300 Blackout)</> | LVAW<BOLD>(.300 BLK)</> | LVAR<BOLD>(.300 BLK)</> | 型号不符 |
| `::002F6C79433D33255CDDAF9F0032A7EB` | FiveSeven <BOLD>(5.7x28 mm)</> | 57手枪<BOLD>（5.7x28毫米）</> | FiveSeven<BOLD>（5.7x28毫米）</> | 型号名建议保留 |
| `::CA8E2A464ED6BDDD489F69A0177A07E6` | 14.5 Barrel | 14.5口径枪管 | 14.5英寸枪管 | 14.5 是枪管长度 |
| `::22EC771F44DAE3A3F13E699BE737B041` | 14.5 Barrel Suppressed | 14.5口径消音枪管 | 14.5英寸消音枪管 | 同上 |
| `::3D78F85F4408852F5DB238B55B628B94` | PepperBall TRP | TRPL | PepperBall TRP | 型号不符 |
| `::6F6D2E4741DFC65BFC14D8B3A979F8A1` | PepperBall VKS | VPL-25 | PepperBall VKS | 型号不符 |
| `::0D13C82B4CA4EFFE33480388D6403E1C`、`::35AB626B40584E6CF59D9AA02EFEB84A`、`::5EF005C74ED0B72A0F8AE19472D56ECC`、`::A5A6018C4A65A13611CAE99BD76BCD9F` | 12 Gauge | 12号铅弹 | 12号口径 | 共用字符串，口径不等于铅弹 |
| `::C0809CE747F59006E76F85A2A62B71DB` | Beanbag Shotgun <BOLD>(12 Gauge)</> | 豆袋弹霰弹枪<BOLD>（12号铅弹）</> | 豆袋弹霰弹枪<BOLD>（12号口径）</> | 同上 |
| `::11E6A28D4E1448876ADCC48606DF9CDD` | MP510 <BOLD>(10 mm Auto)</> | MP510<BOLD>(10毫米自动弹)</> | MP510<BOLD>（10毫米 Auto）</> | 口径写法 |
| `::changedParameters.ActiveShooterTimer1` | Active Shooter Timer: <BOLD>UNCHANGED</> | 现场行凶倒计时：<BOLd>未更改</> | 现场行凶倒计时：<BOLD>未更改</> | 富文本标签大小写错 |
| `::changedParameters.SuspectFakeSurrender1` | Suspect Fake Surrender: <BOLD>UNCHANGED </> | 嫌疑人假投降：<BOLD>未更改<//> | 嫌疑人假投降：<BOLD>未更改</> | 富文本闭合标签错 |

## C. 口径混用备注（建议统一，尚未逐条列）

- `Gas` 有译成「瓦斯」的（如 `::0C9998EC414A656B85EB3BA69ED827FB`），也有译成「催泪瓦斯」的；SwatCommandTable 多条仍写「投掷瓦斯」，`ItemDataTable` 已用「催泪瓦斯」
- 建议统一为「催泪瓦斯」，但涉及命令文案多条，等勾选后再批量改
