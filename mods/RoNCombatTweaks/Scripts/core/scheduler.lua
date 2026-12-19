-- mods/RoNCombatTweaks/Scripts/core/scheduler.lua
-- 串行自驱动主循环 + 仅传原始值的延迟回调（禁止闭包捕获 UObject）
local lifecycle = require("core.lifecycle")
local M = {}
local running = false
local tickCount = 0

function M.delayInGameThread(ms, fn, ...)
    local gen = lifecycle.getGen()
    local args = { ... }
    ExecuteWithDelay(ms, function()
        ExecuteInGameThread(function()
            if not lifecycle.isGenCurrent(gen) then return end
            local ok, err = pcall(fn, table.unpack(args))
            if not ok then
                print(string.format("[RoNTweak] 延迟任务异常: %s\n", tostring(err)))
            end
        end)
    end)
end

function M.startTick(intervalMs, onTick)
    if running then return end
    running = true
    local function step()
        if not running then return end
        ExecuteWithDelay(intervalMs, function()
            ExecuteInGameThread(function()
                if not running then return end
                local okW, errW = pcall(lifecycle.checkWorldChange)
                if not okW then
                    print(string.format("[RoNTweak] 切图检测异常: %s\n", tostring(errW)))
                end
                tickCount = tickCount + 1
                local ok, err = pcall(onTick, tickCount, lifecycle.getGen())
                if not ok then
                    print(string.format("[RoNTweak] 主循环异常: %s\n", tostring(err)))
                end
                step()
            end)
        end)
    end
    step()
end

function M.stop() running = false end
return M
