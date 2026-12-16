-- mods/RoNCombatTweaks/Scripts/modules/hotkeys.lua
-- 热键注册：inMission守卫、限流、异常捕获；回调全部走 ExecuteInGameThread
local M = {}
local cfg, safe, lifecycle, toast, mission, suspects, mags
local lastRun = {}

function M.init(c, s, l, t, missionMod, suspectMod, magMod)
    cfg, safe, lifecycle, toast, mission, suspects, mags = c, s, l, t, missionMod, suspectMod, magMod
end

local function bindKeySafe(label, keyCode, cb, needMission)
    local ok, err = pcall(function()
        RegisterKeyBind(keyCode, function()
            ExecuteInGameThread(function()
                local now = os.clock()
                if lastRun[label] and now - lastRun[label] < cfg.HOTKEY_COOLDOWN then return end
                lastRun[label] = now
                if needMission then
                    local _, pawn = safe.getPlayerController()
                    if not safe.isAlive(pawn) or not safe.isMissionMap(pawn) then
                        toast.show(label .. ": 当前不在任务关卡，已忽略")
                        return
                    end
                end
                local ok2, err2 = pcall(cb)
                if not ok2 then cfg.log("热键执行异常[%s]: %s", label, tostring(err2)) end
            end)
        end)
    end)
    if ok then cfg.log("热键已注册: %s", label) else cfg.log("热键注册失败[%s]: %s", label, tostring(err)) end
end

function M.register()
    bindKeySafe("F5 弹匣合并/恢复", cfg.KEYS.MERGE_MAGS, mags.toggleMergeMagazines, false)
    bindKeySafe("F8 自动拉人开关", cfg.KEYS.SUSPECT_RUSH, suspects.toggleRush, true)
    bindKeySafe("F9 嫌犯Eco局", cfg.KEYS.SUSPECT_ECO, suspects.commandEco, true)
    bindKeySafe("F10 嫌犯长枪局", cfg.KEYS.SUSPECT_RIFLE, suspects.commandRifle, true)
    bindKeySafe("F11 平民模式切换", cfg.KEYS.CIV_MODE, function() mission.toggleCivMode() end, true)
end
return M
