-- mods/RoNCombatTweaks/Scripts/core/lifecycle.lua
-- sessionGen、World 变更检测、ClientRestart 钩子与复位注册表
local safe = require("core.safe_ue")
local M = {}
local sessionGen = 0
local currentWorldKey = ""
local resetHandlers = {}

function M.getGen() return sessionGen end
function M.isGenCurrent(gen) return gen == sessionGen end
function M.getWorldKey() return currentWorldKey end

function M.onReset(name, fn)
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
    RegisterHook("/Script/Engine.PlayerController:ClientRestart", function()
        local wk = safe.getCurrentWorldKey()
        if wk ~= "" then currentWorldKey = wk end
        M.triggerReset("client_restart")
        local myGen = M.getGen()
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
end
return M
