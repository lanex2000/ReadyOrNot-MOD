-- mods/RoNCombatTweaks/Scripts/modules/mag_merge.lua
-- F5 按弹种合并/恢复弹匣：两趟 ForEach、同回调内写、优先当前 MagIndex 槽
local M = {}
local cfg, safe, lifecycle, toast
local magMerged = {}

function M.init(c, s, l, t)
    cfg, safe, lifecycle, toast = c, s, l, t
    lifecycle.onReset("mag_merge", M.reset)
end

function M.reset() magMerged = {} end

local function readAmmoTypeKey(m)
    local ok, v = pcall(function() return m.AmmoType end)
    if not ok or v == nil then return "Default" end
    if type(v) == "number" or type(v) == "string" then return tostring(v) end
    local s = nil
    pcall(function() s = v:ToString() end)
    if type(s) == "string" and s ~= "" then return s end
    pcall(function() s = v.RowName:ToString() end)
    if type(s) == "string" and s ~= "" then return s end
    return tostring(v)
end

local function currentMagSlot(item, slotCount)
    local cur = nil
    pcall(function() cur = item.MagIndex end)
    -- UE 的 MagIndex 为 0 起始, Lua 槽位为 1 起始
    if type(cur) == "number" and cur >= 0 and cur < slotCount then return math.floor(cur) + 1 end
    return nil
end

function M.toggleMergeMagazines()
    local _, pp = safe.getPlayerController()
    if not safe.isAlive(pp) then toast.show("F5 弹匣合并: 未找到玩家"); return end
    local inv = safe.getInventoryComponent(pp)
    if inv == nil then toast.show("F5 弹匣合并: 未找到背包组件"); return end
    local items = nil
    pcall(function() items = inv.InventoryItems end)
    if items == nil then toast.show("F5 弹匣合并: 武器列表为空"); return end
    local mergedCnt, restoredCnt = 0, 0
    local summary = {}
    for _, item in ipairs(safe.snapshotObjectArray(items)) do
        local mags, ammoMax = nil, nil
        pcall(function() mags = item.Magazines; ammoMax = item.AmmoMax end)
        if mags ~= nil and type(ammoMax) == "number" and ammoMax > 0 then
            local wKey = safe.fullName(item)
            if wKey ~= "" then
                local state = magMerged[wKey]
                local slots = {}
                -- 第一趟：只读纯值，绝不保存 elem:get() 指针
                pcall(function()
                    mags:ForEach(function(idx, elem)
                        local m = elem:get()
                        local ammo = 0
                        pcall(function() ammo = m.Ammo or 0 end)
                        slots[#slots + 1] = { ammo = ammo, atype = readAmmoTypeKey(m) }
                    end)
                end)
                if #slots > 1 then
                    local curIdx = currentMagSlot(item, #slots)
                    if not state then
                        local totals, firstIdx, order = {}, {}, {}
                        local maxTotal = ammoMax
                        for i, s in ipairs(slots) do
                            if not totals[s.atype] then
                                totals[s.atype] = 0
                                firstIdx[s.atype] = i
                                order[#order + 1] = s.atype
                            end
                            totals[s.atype] = totals[s.atype] + s.ammo
                            if totals[s.atype] > maxTotal then maxTotal = totals[s.atype] end
                        end
                        -- 目标槽：当前槽弹种优先；其余走firstIdx；每槽只写纯数值计划
                        local plan = {}
                        for _, at in ipairs(order) do
                            local target = firstIdx[at]
                            if curIdx ~= nil and slots[curIdx].atype == at then target = curIdx end
                            plan[target] = totals[at]
                        end
                        pcall(function() item.AmmoMax = maxTotal end)
                        -- 第二趟：在ForEach回调内原地写结构体
                        pcall(function()
                            mags:ForEach(function(idx, elem)
                                local m = elem:get()
                                local val = plan[idx] or 0
                                pcall(function() m.Ammo = val end)
                            end)
                        end)
                        magMerged[wKey] = { origAmmoMax = ammoMax }
                        mergedCnt = mergedCnt + 1
                        local parts = {}
                        for _, at in ipairs(order) do parts[#parts + 1] = string.format("%s=%d", at, totals[at]) end
                        summary[#summary + 1] = table.concat(parts, "/")
                    else
                        local origMax = state.origAmmoMax
                        local totals = {}
                        for _, s in ipairs(slots) do
                            totals[s.atype] = (totals[s.atype] or 0) + s.ammo
                        end
                        local plan = {}
                        local order, seen = {}, {}
                        for _, s in ipairs(slots) do
                            if not seen[s.atype] then
                                seen[s.atype] = true
                                order[#order + 1] = s.atype
                            end
                        end
                        for _, at in ipairs(order) do
                            local rem = totals[at] or 0
                            if curIdx ~= nil and slots[curIdx] ~= nil and slots[curIdx].atype == at then
                                local put = math.min(origMax, rem)
                                plan[curIdx] = put
                                rem = rem - put
                            end
                            for i, s in ipairs(slots) do
                                if s.atype == at and i ~= curIdx then
                                    local put = math.min(origMax, rem)
                                    plan[i] = put
                                    rem = rem - put
                                end
                            end
                        end
                        pcall(function() item.AmmoMax = origMax end)
                        pcall(function()
                            mags:ForEach(function(idx, elem)
                                local m = elem:get()
                                local val = plan[idx] or 0
                                pcall(function() m.Ammo = val end)
                            end)
                        end)
                        magMerged[wKey] = nil
                        restoredCnt = restoredCnt + 1
                        summary[#summary + 1] = string.format("恢复容量%d", origMax)
                    end
                end
            end
        end
    end
    if mergedCnt > 0 then
        toast.show(string.format("F5 弹匣已合并(%d把): %s", mergedCnt, table.concat(summary, " | ")))
    elseif restoredCnt > 0 then
        toast.show(string.format("F5 弹匣已恢复(%d把): %s", restoredCnt, table.concat(summary, " | ")))
    else
        toast.show("F5 弹匣合并: 未找到可合并的多弹匣武器")
    end
end
return M
