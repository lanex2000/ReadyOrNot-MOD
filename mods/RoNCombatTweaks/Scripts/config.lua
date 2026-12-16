-- mods/RoNCombatTweaks/Scripts/config.lua
-- 集中配置项：开关、数值常量与热键
local M = {
    TAG = "[RoNTweak]",
    TICK_INTERVAL_MS = 1000,
    TARGET_HP = 3000.0,
    TARGET_WALK = 450.0,
    BLOCK_HOSTAGE_TAKE = true,
    AUTO_COMPLETE_CIV_BOMB = true,
    PLAYER_STUN_IMMUNE = true,
    PROTECT_CIVILIANS = true,
    -- 未验原生UFunction默认停用；以下开关默认false，只有显式实验开关同时为true才执行相关原生调用
    AUTO_COLLECT_WEAPONS = false,
    AUTO_ARREST_ENABLED = false,
    SWAT_SENSE_BOOST = true,
    BAN_MELEE_SUSPECTS = true,
    AUTO_UNLOCK_DOORS = false,
    -- 显式实验开关(默认false)：未由usmap/Mappings确认签名的原生API运行期未验
    EXPERIMENTAL_NATIVE_METHODS = false, -- ConfigureSense/StopBleeding/ResetAllLimb*/SetCanBeDamaged/GetDefaultObject/隐藏碰撞等
    EXPERIMENTAL_F8_RUSH = false,
    EXPERIMENTAL_F9_ECO = false,
    EXPERIMENTAL_F10_RIFLE = false,
    EXPERIMENTAL_CIVILIAN_BEHAVIOR = false,
    EXPERIMENTAL_ARREST_REPORT = false,
    EXPERIMENTAL_EVIDENCE_COLLECT = false,
    EXPERIMENTAL_UNLOCK_DOORS = false,
    AUTO_SWEEP_INTERVAL = 15,
    AUTO_ARREST_BUDGET = 4,
    RIFLE_SPAWN_BUDGET = 2,
    HOTKEY_COOLDOWN = 0.35,
    -- pakchunk1610 CDO 已按字段静态烘焙约 0.4/0.5/0.6；这里固定 1.0 避免二次相乘
    RECOIL_RUNTIME_MULT = 1.0,
    RUSH_MIN_DIST = 600.0,
    RUSH_STOP_RADIUS = 450.0,
    CIV_BEHAVIOR_MODE = "off",
    KEYS = {
        MERGE_MAGS = Key.F5,
        SUSPECT_RUSH = Key.F8,
        SUSPECT_ECO = Key.F9,
        SUSPECT_RIFLE = Key.F10,
        CIV_MODE = Key.F11,
    },
}
function M.log(fmt, ...)
    print(M.TAG .. " " .. string.format(fmt, ...) .. "\n")
end
return M
