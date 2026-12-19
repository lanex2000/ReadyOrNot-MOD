-- mods/RoNCombatTweaks/Scripts/core/lifecycle.lua
-- sessionGen、World 变更检测、ClientRestart 钩子与复位注册表
local safe = require("core.safe_ue")
local M = {}
local sessionGen = 0
local currentWorldKey = ""
local resetHandlers = {}
local hookInstalled = false

function M.getGen() return sessionGen end
function M.isGenCurrent(gen) return gen == sessionGen end
function M.getWorldKey() return currentWorldKey end

function M.onReset(name, fn)
    for _, h in ipairs(resetHandlers) do
        if h.name == name then h.fn = fn; return end
    end
    resetHandlers[#resetHandlers + 1] = { name = name, fn = fn }
end

function M.triggerReset(reason)
    sessionGen = sessionGen + 1
    for _, h in ipairs(resetHandlers) do
        local ok, err = pcall(h.fn, reason, sessionGen)
        if not ok then
            print(string.format("[RoNTweak] reset[%s] 异常: %s\n", h.name, tostring(err)))
        end
    end
end

function M.checkWorldChange()
    local wk = safe.getCurrentWorldKey()
    if wk ~= "" and wk ~= currentWorldKey then
        currentWorldKey = wk
        M.triggerReset("world_changed")
        return true
    end
    return false
end

-- 延迟回调只捕获整数 gen；醒来后在 GameThread 重查 pc/pawn
function M.installHooks(onPlayerReady)
    if hookInstalled then return end
    local okHook, errHook = pcall(function()
        RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(selfPc)
            if safe.isAlive(selfPc) then
                local okLoc, isLoc = pcall(function() return selfPc:IsLocalController() end)
                if okLoc and isLoc == false then return end
            end
            local wk = safe.getCurrentWorldKey()
            if wk ~= "" then currentWorldKey = wk end
            M.triggerReset("client_restart")
            local myGen = M.getGen()
            if wk == "" then
                ExecuteInGameThread(function()
                    if not M.isGenCurrent(myGen) then return end
                    local wk2 = safe.getCurrentWorldKey()
                    if wk2 ~= "" then currentWorldKey = wk2 end
                end)
            end
            if type(onPlayerReady) == "function" then
                ExecuteWithDelay(2000, function()
                    ExecuteInGameThread(function()
                        if not M.isGenCurrent(myGen) then return end
                        local pc, pawn = safe.getPlayerController()
                        if safe.isAlive(pc) and safe.isAlive(pawn) then
                            pcall(onPlayerReady, pc, pawn, myGen)
                        end
                    end)
                end)
            end
        end)
    end)
    if okHook then
        hookInstalled = true
    else
        print(string.format("[RoNTweak] ClientRestart 钩子注册失败: %s\n", tostring(errHook)))
    end
end
return M
