# cmb — 官方自定义任务(Mission Builder)解包源

来源 `pakchunk0-Windows.pak`,内部路径 `Content/Blueprints/Widgets/MissionBuilder/...` 与 `Content/Blueprints/UI/DT_MissionBuilderActions`

打包时外面套一层 `ReadyOrNot/`,与 mods/vN 相同;改一个资产只影响自定义任务页,不动基准难度(基准在 Config\*.ini)

## 文件对照

| 文件 | 作用 |
| --- | --- |
| `MissionBuilderUIConfiguration\Basic_Mission` | 任务页基础项(炸弹计时/数量、门陷阱、随机出生) |
| `MissionBuilderUIConfiguration\Advanced_Mission` | 任务页进阶(上锁门比例、自爆概率、PVP 四项) |
| `MissionBuilderUIConfiguration\Basic_Player` | 玩家页基础(绷带、伤害上限) |
| `MissionBuilderUIConfiguration\Advanced_Player` | 玩家页进阶(血量、盾击倍率、友伤) |
| `MissionBuilderUIConfiguration\Basic_Suspects` | 嫌犯页基础(血量/精度/射速/士气/晕眩) |
| `MissionBuilderUIConfiguration\Advanced_Suspects` | 嫌犯页进阶(31项,见下) |
| `MissionBuilderUIConfiguration\Basic_Civilians` | 平民页基础(血量) |
| `MissionBuilderUIConfiguration\Advanced_Civilians` | 平民页进阶(数量/游走/炸弹背心/反应/外观) |
| `MissionBuilderUIConfiguration\Basic_SwatAI` | SWAT页基础(血量/精度/射速) |
| `MissionBuilderUIConfiguration\Advanced_SwatAI` | SWAT页进阶(视野反应/半自动距离/士气伤害) |
| `MissionBuilderUIConfiguration\Policies\DT_CMB_Policies` | 每关策略表:上下限与出生点策略 |
| `MissionBuilderUIConfiguration\Policies\CMB_Policies` | 策略容器(MinLimits/MaxLimits/Modifications) |
| `UI\DT_MissionBuilderActions` | 界面动作表(返回/保存/另存/选择任务),一般不动 |

## 参数清单(PropertyID 原样)

任务页:BM-000 BombTimer、BM-001 BombCount、BM-003 DoorTrapCount、BM-004 DoorTrapTypes、BM-004 Random Spawns;进阶 AM-001 MaxLockedDoorsPercentage、AM-002 MaxOpenDoorPercentage、AM-004 PVP Enabled/Mode、AM-005 PVP Rounds Count、AM-006 PVP Spawn Distance、AM-007 Chance of the suicide、AM-007 PVP Swat Spawn Outside、AM-008 DoorTrapsCount

玩家页:BP-000 Bandages、BP-001 DamageCap;进阶 AP-000 PlayerHealth、AP-001 Bandages Count、AP-002 ShieldedMeleeDamageMultiplier、AP-003 ROE FriendlyFire、AP-004 ROE FriendlyFirePenalty

嫌犯页基础:BSu-000 SuspectHealth、BSu-001 SuspectAccuracy、BSu-002 SuspectFireRate、BSu-003 SuspectStartMorale、BSu-004 StunResistance

嫌犯页进阶:ASu-000 SightRange、ASu-001 AccuracyLostOverRange、ASu-002 StimulusReactionTime、ASu-003 SemiAutoDistance、ASu-004 StressIncrease、ASu-005 StunDuration、ASu-006 MoraleGainByFiring、ASu-007 TimeToAimForHeadshots、ASu-008 Perception、ASu-009 SuspectHealth、ASu-010 Count Max/Min、ASu-011 RoamingSuspectCount、ASu-012 MaxMeleeSuspects、ASu-013 StartMorale、ASu-014 Archetype、ASu-015 Primary weapon、ASu-016 Secondary weapon、ASu-017 Appearance、ASu-018 HostageTakeAccuracyNerf、ASu-019 Hesitation、ASu-020 HitAnimationChance、ASu-021 HitAnimationRepeatChance、ASu-022 ExplosiveVestSuspects、ASu-023 EnableActiveShooter、ASu-024 ActiveShooterTimer、ASu-025 StartingStress、ASu-026 FakeSurrender、ASu-027 PlayDeadChance、ASu-030 AccuracyLostPerMeterSecond、ASu-031 SuspectArmorEnabled

平民页:BC-001 CivilianHealth;进阶 AC-000 CivilianHealth、AC-001 Count Max/Min、AC-002 RoamingCivilianCount、AC-003 StimulusReactionTime、AC-004 StartMorale、AC-005 Archetype、AC-006 Appearance、AC-007 ExplosiveVestCivilians

SWAT页:BSw-000 SWATHealth、BSw-001 SwatAccuracy、BSw-002 SWATFireRate;进阶 ASw-000 SWATHealth、ASw-001 SightStimulusReactionTime、ASw-002 SemiAutoDistance、ASw-003/004 MoraleDamageBySWATActivity(乘法器)

## 每关策略表字段

`DT_CMB_Policies` 行名是关卡标识(如 `RoN_Gas_Core`、`Ron_FastFood_Core`),字段:DoorsCount、TrapDoorsCount、BombCount、Min/MaxSuspectsSpawnpoints、Min/MaxCiviliansSpawnpoints、DynamicSubLevelMaxSpawnsSusp/Civ、GroupMaxSpawnsSusp/Civ、PermanentDefaultPropertyValues

## 改法

    UAssetCli.exe setfloat <a.uasset> <属性名> <值> <out.uasset> <Mappings.usmap>
    UAssetCli.exe settabledata <a.uasset> <字段> <true|false|数值> <out.uasset> <Mappings.usmap>

坑:float 改 0 会触发写入异常(`ArgumentOutOfRangeException`,负长度),要归零就选 bool 开关或改 0.0001;usmap 在 `游戏\Binaries\Win64\Mappings.usmap`

## 未验

- 改后未进游戏验证自定义任务页读数
- 这些资产只影响 UI 默认值与上下限,不改变基准难度;若游戏大更新,需重新解出对比