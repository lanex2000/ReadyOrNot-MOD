-- mods/RoNCombatTweaks/Scripts/modules/suspect_combat.lua
-- F8自动拉人、F9 Eco、F10长枪(停用未验Spawn接口)、禁持刀
local M = {}
local cfg, safe, lifecycle, scheduler, toast
local autoRushActive, autoRushGen = false, 0
local rushedCtrls, rushWavesDone, rushKeepAliveCounter = {}, false, 0
local meleeHandled = {}

function M.init(c, s, l, sch, t)
    cfg, safe, lifecycle, scheduler, toast = c, s, l, sch, t
    lifecycle.onReset("suspect_combat", M.reset)
end

function M.reset()
    autoRushActive, autoRushGen = false, 0
    rushedCtrls, rushWavesDone, rushKeepAliveCounter = {}, false, 0
    meleeHandled = {}
end

local function isActiveSuspect(ch)
    local dead, arr, sur = false, false, false
    pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
    pcall(function() if ch:IsArrested() or safe.isAlive(ch.ArrestedBy) then arr = true end end)
    pcall(function() sur = (ch.bSurrendered == true) end)
    return not dead and not arr and not sur
end

local function safeMoveToPlayer(c, pp)
    if not safe.isAlive(c) or not safe.isAlive(pp) then return false end
    local navFilter = nil
    pcall(function() navFilter = StaticFindObject("/Script/NavigationSystem.NavigationQueryFilter") end)
    if not safe.isValidObject(navFilter) then navFilter = nil end
    pcall(function() c.LastSensedActor = pp; c.LastSensedCharacter = pp end)
    pcall(function() c:SetFocus(pp) end)
    local ok = pcall(function() c:MoveToActor(pp, cfg.RUSH_STOP_RADIUS, true, true, true, navFilter, true) end)
    return ok
end

function M.runNextRushWave(gen)
    if not cfg.EXPERIMENTAL_F8_RUSH then return end
    if not autoRushActive or gen ~= autoRushGen then return end
    local _, pp = safe.getPlayerController()
    if not safe.isAlive(pp) then
        autoRushActive = false
        toast.show("F8 自动拉人停止: 未找到玩家")
        return
    end
    local ploc = nil
    pcall(function() ploc = pp:K2_GetActorLocation() end)
    if ploc == nil then autoRushActive = false; return end
    local cands = {}
    for _, ch in ipairs(safe.findAllAlive("SuspectCharacter")) do
        if safe.isAlive(ch) and isActiveSuspect(ch) then
            local ctrl, sloc = nil, nil
            pcall(function() ctrl = ch.Controller; sloc = ch:K2_GetActorLocation() end)
            if safe.isAlive(ctrl) and sloc ~= nil then
                local ck = safe.fullName(ctrl)
                if ck ~= "" and not rushedCtrls[ck] then
                    local dx, dy, dz = sloc.X - ploc.X, sloc.Y - ploc.Y, sloc.Z - ploc.Z
                    local d2 = dx*dx + dy*dy + dz*dz
                    if d2 >= (cfg.RUSH_MIN_DIST * cfg.RUSH_MIN_DIST) then
                        cands[#cands + 1] = { ctrl = ctrl, key = ck, dist2 = d2 }
                    end
                end
            end
        end
    end
    if #cands == 0 then
        rushWavesDone = true
        toast.show("F8 自动拉人: 全图已纳入推进或剩余在近距，持续观察")
        return
    end
    table.sort(cands, function(a, b) return a.dist2 < b.dist2 end)
    local total = math.min(#cands, math.random(1, 5))
    local cd = (total * 1.0) / 2.0
    pcall(function()
        local hear = StaticFindObject("/Script/AIModule.Default__AISense_Hearing")
        local w = pp:GetWorld()
        if safe.isValidObject(hear) and safe.isAlive(w) then
            hear:ReportNoiseEvent(w, ploc, 1.0, pp, 8000.0, FName("Gunshot"))
        end
    end)
    for i = 1, total do
        rushedCtrls[cands[i].key] = true
        safeMoveToPlayer(cands[i].ctrl, pp)
    end
    local left = #cands - total
    if left <= 0 then
        rushWavesDone = true
        toast.show(string.format("F8 自动拉人: 全图已纳入推进会推(最后%d人)，再按F8停止", total))
    else
        toast.show(string.format("F8 自动拉人: 调动 %d 人, 剩余 %d 人 (%.1fs后下一波)", total, left, cd))
        scheduler.delayInGameThread(math.floor(cd * 1000), M.runNextRushWave, gen)
    end
end

function M.toggleRush()
    if not cfg.EXPERIMENTAL_F8_RUSH then
        toast.show("F8 已停用: 未验原生API默认关闭")
        return
    end
    autoRushActive = not autoRushActive
    autoRushGen = autoRushGen + 1
    if autoRushActive then
        rushedCtrls, rushWavesDone, rushKeepAliveCounter = {}, false, 0
        toast.show("F8 自动拉人 -> 启动")
        M.runNextRushWave(autoRushGen)
    else
        toast.show("F8 自动拉人 -> 已手动停止")
    end
end

local function keepAliveRushTick()
    if not autoRushActive then return end
    local _, pp = safe.getPlayerController()
    if not safe.isAlive(pp) then return end
    local ploc = nil
    pcall(function() ploc = pp:K2_GetActorLocation() end)
    if ploc == nil then return end
    local totalAlive, outside = 0, {}
    for _, ch in ipairs(safe.findAllAlive("SuspectCharacter")) do
        if safe.isAlive(ch) and isActiveSuspect(ch) then
            totalAlive = totalAlive + 1
            local ctrl, sloc = nil, nil
            pcall(function() ctrl = ch.Controller; sloc = ch:K2_GetActorLocation() end)
            if safe.isAlive(ctrl) and sloc ~= nil then
                local ck = safe.fullName(ctrl)
                if ck ~= "" and rushedCtrls[ck] then
                    local dx, dy, dz = sloc.X - ploc.X, sloc.Y - ploc.Y, sloc.Z - ploc.Z
                    local d2 = dx*dx + dy*dy + dz*dz
                    if d2 > (cfg.RUSH_STOP_RADIUS * cfg.RUSH_STOP_RADIUS) then
                        outside[#outside + 1] = { ctrl = ctrl, dist2 = d2 }
                    end
                end
            end
        end
    end
    if totalAlive == 0 then
        if rushWavesDone then
            autoRushActive = false
            toast.show("F8 自动拉人完成: 场上确无存活嫌犯")
        end
        return
    end
    table.sort(outside, function(a, b) return a.dist2 < b.dist2 end)
    local n = math.min(#outside, 6)
    for i = 1, n do safeMoveToPlayer(outside[i].ctrl, pp) end
end

function M.tickRush()
    if not cfg.EXPERIMENTAL_F8_RUSH or not autoRushActive then return end
    rushKeepAliveCounter = rushKeepAliveCounter + 1
    if rushKeepAliveCounter % 2 == 0 then keepAliveRushTick() end
end

local function banMeleeSuspects()
    for _, ch in ipairs(safe.findAllAlive("SuspectCharacter")) do
        local inv = safe.getInventoryComponent(ch)
        if inv ~= nil then
            local items = nil
            pcall(function() items = inv.InventoryItems end)
            for _, item in ipairs(safe.snapshotObjectArray(items)) do
                local cn = ""
                pcall(function() cn = item:GetClass():GetFullName():lower() end)
                if cn:find("melee", 1, true) or cn:find("knife", 1, true) or cn:find("machete", 1, true) then
                    local ik = safe.fullName(item)
                    if ik ~= "" and not meleeHandled[ik] then
                        meleeHandled[ik] = true
                        pcall(function() item.MeleeDamage = 0.0; item.bApplyBleed = false end)
                        if cfg.EXPERIMENTAL_NATIVE_METHODS then
                            pcall(function() item:SetActorHiddenInGame(true) end)
                            pcall(function() item:SetActorEnableCollision(false) end)
                        end
                        pcall(function()
                            local ic = item.InteractableComponent
                            if ic ~= nil then ic.bEnabled = false; ic.bShowActionPromptInWorld = false end
                        end)
                    end
                end
            end
        end
    end
end

function M.commandEco()
    if not cfg.EXPERIMENTAL_F9_ECO then
        cfg.log("F9 已停用: 未验原生API默认关闭(RemoveInventoryItem/EquipItem)")
        toast.show("F9 已停用: 未验原生API默认关闭")
        return
    end
    local disarmed, switched = 0, 0
    for _, ch in ipairs(safe.findAllAlive("SuspectCharacter")) do
        local inv = safe.getInventoryComponent(ch)
        if inv ~= nil and isActiveSuspect(ch) then
            local items = nil
            pcall(function() items = inv.InventoryItems end)
            local pistol, primaries = nil, {}
            for _, item in ipairs(safe.snapshotObjectArray(items)) do
                local cn = ""
                pcall(function() cn = item:GetClass():GetFullName():lower() end)
                if cn:find("secondary", 1, true) or cn:find("pistol", 1, true) or cn:find("revolver", 1, true) or cn:find("bp_pis_", 1, true) then
                    pistol = item
                elseif cn:find("primary", 1, true) or cn:find("rifle", 1, true) or cn:find("shotgun", 1, true) or cn:find("smg", 1, true) or cn:find("lmg", 1, true) then
                    primaries[#primaries + 1] = item
                end
            end
            -- 无手枪者不缴主武器（避免被缴成空手）
            if safe.isAlive(pistol) then
                for _, pri in ipairs(primaries) do
                    -- 阶段一仅由exe字符串确认 RemoveInventoryItem 名称存在；参数契约未反射，默认停用，实验开启失败才做隐藏兜底
                    local ok = pcall(function() inv:RemoveInventoryItem(pri) end)
                    if not ok and cfg.EXPERIMENTAL_NATIVE_METHODS then
                        pcall(function() pri:SetActorHiddenInGame(true) end)
                        pcall(function() pri:SetActorEnableCollision(false) end)
                    end
                    disarmed = disarmed + 1
                end
                local eq = pcall(function() inv:EquipItem(pistol) end)
                if eq then switched = switched + 1 end
            end
        end
    end
    toast.show(string.format("F9 嫌犯 Eco: 缴主武器 %d 把, 切手枪 %d 人", disarmed, switched))
end

function M.commandRifle()
    -- 阶段一找不到已确认的物品生成/入包签名；旧的主线程加载与裸生成回退已删除，F10保持停用
    cfg.log("F10 已停用: 无已确认的物品生成/入包函数签名(实验开关EXPERIMENTAL_F10_RIFLE不改变此状态)")
    toast.show("F10 已停用: 缺少已确认的物品生成接口")
end

function M.tick(tickCount, inMission)
    if not inMission then return end
    if cfg.BAN_MELEE_SUSPECTS and tickCount % cfg.AUTO_SWEEP_INTERVAL == 0 then banMeleeSuspects() end
    M.tickRush()
end
return M
