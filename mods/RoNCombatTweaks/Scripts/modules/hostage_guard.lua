-- mods/RoNCombatTweaks/Scripts/modules/hostage_guard.lua
-- 禁劫持:仅周期性把 TakeHostageActivity.TimeToSurrenderHostage 归零
-- 阶段一未确认任何Abort/Finish/End/Cancel活动接口；不注册半构造hook，不手工广播，不猜KillHostage字段
local M = {}
local cfg, safe, lifecycle
local blocked = 0

function M.init(c, s, l)
    cfg, safe, lifecycle = c, s, l
    lifecycle.onReset("hostage_guard", M.reset)
end

function M.reset() blocked = 0 end

function M.tick()
    if not cfg.BLOCK_HOSTAGE_TAKE then return end
    local n = 0
    for _, act in ipairs(safe.findAllAlive("TakeHostageActivity")) do
        local ok = pcall(function() act.TimeToSurrenderHostage = 0.0 end)
        if ok then n = n + 1 end
    end
    if n > 0 then
        blocked = blocked + n
        if blocked <= 10 or blocked % 30 == 0 then
            cfg.log("禁劫持: TimeToSurrenderHostage 归零累计 %d（未调用未验终止接口）", blocked)
        end
    end
end
return M
