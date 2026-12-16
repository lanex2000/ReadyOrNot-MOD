-- mods/RoNCombatTweaks/Scripts/main.lua
-- 入口：显式拼 Scripts 到 package.path，加载模块并启动串行主循环
local src = debug.getinfo(1, "S").source or ""
if src:sub(1, 1) == "@" then src = src:sub(2) end
local dir = src:match("^(.*[\\/])") or ""
if dir ~= "" then
    local function addPath(pat)
        if not package.path:find(pat, 1, true) then
            package.path = pat .. ";" .. package.path
        end
    end
    addPath(dir .. "?.lua")
    addPath(dir .. "?/init.lua")
end

local config = require("config")
local safe = require("core.safe_ue")
local lifecycle = require("core.lifecycle")
local scheduler = require("core.scheduler")
local toast = require("ui.toast")
local player = require("modules.player_swat")
local mission = require("modules.mission_qol")
local hostage = require("modules.hostage_guard")
local suspects = require("modules.suspect_combat")
local mags = require("modules.mag_merge")
local hotkeys = require("modules.hotkeys")

toast.init(config, safe, lifecycle, scheduler)
player.init(config, safe, lifecycle)
mission.init(config, safe, lifecycle, toast)
hostage.init(config, safe, lifecycle)
suspects.init(config, safe, lifecycle, scheduler, toast)
mags.init(config, safe, lifecycle, toast)
hotkeys.init(config, safe, lifecycle, toast, mission, suspects, mags)

lifecycle.installHooks(function(pc, pawn)
    player.onPlayerReady(pawn, "玩家")
end)

scheduler.startTick(config.TICK_INTERVAL_MS, function(tickCount, gen)
    local _, pawn = safe.getPlayerController()
    local inMission = safe.isAlive(pawn) and safe.isMissionMap(pawn) or false
    player.tick(pawn, tickCount, inMission)
    if inMission then
        mission.tick(tickCount, pawn)
        suspects.tick(tickCount, inMission)
        if tickCount % 2 == 0 then hostage.tick() end
    end
end)
hotkeys.register()
config.log("安全默认: 未验原生API停用 F8=%s F9=%s F10=%s 平民=%s 自动收枪=%s 自动捆绑/汇报=%s 自动解锁=%s 原生方法实验=%s; 默认仅字段级被动动作与F5可用",
    tostring(config.EXPERIMENTAL_F8_RUSH), tostring(config.EXPERIMENTAL_F9_ECO), tostring(config.EXPERIMENTAL_F10_RIFLE), tostring(config.EXPERIMENTAL_CIVILIAN_BEHAVIOR),
    tostring(config.AUTO_COLLECT_WEAPONS and config.EXPERIMENTAL_EVIDENCE_COLLECT), tostring(config.AUTO_ARREST_ENABLED and config.EXPERIMENTAL_ARREST_REPORT),
    tostring(config.AUTO_UNLOCK_DOORS and config.EXPERIMENTAL_UNLOCK_DOORS), tostring(config.EXPERIMENTAL_NATIVE_METHODS))
toast.show("未验原生API默认停用: F8/F9/F10/F11与自动收枪/捆绑/汇报/解锁; 详见UE4SS.log")
config.log("脚本已加载: 模块化安全底座, RECOIL_RUNTIME_MULT=%.1f (PAK CDO已静态烘焙)", config.RECOIL_RUNTIME_MULT)
