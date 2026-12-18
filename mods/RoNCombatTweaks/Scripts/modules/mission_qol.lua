-- mods/RoNCombatTweaks/Scripts/modules/mission_qol.lua
-- 任务体验：平民保护、目标、证物收集、自动捆绑、平民行为、门锁
local M = {}
local cfg, safe, lifecycle, toast
local qolTick, objTick = 0, 0
local objHandled, protectedCivs, collectedEvid, arrestedChars, doorsUnlocked = {}, {}, {}, {}, false
local AUTO_OBJ_CLASSES = { "RescueAllOfTheCivilians", "DefuseBombThreats" }

function M.init(c, s, l, t)
    cfg, safe, lifecycle, toast = c, s, l, t
    lifecycle.onReset("mission_qol", M.reset)
end

function M.reset()
    qolTick, objTick = 0, 0
    objHandled, protectedCivs, collectedEvid, arrestedChars = {}, {}, {}, {}
    doorsUnlocked = false
end

local function autoCompleteObjectives()
    if not cfg.AUTO_COMPLETE_CIV_BOMB then return end
    objTick = objTick + 1
    if objTick < 5 or (objTick % 5 ~= 0) then return end
    for _, clsName in ipairs(AUTO_OBJ_CLASSES) do
        for _, obj in ipairs(safe.findAllAlive(clsName)) do
            local key = safe.fullName(obj)
            if key ~= "" and not objHandled[key] then
                local st = nil
                pcall(function() st = obj.ObjectiveStatus end)
                if st == 0 then
                    -- 阶段一未确认 CompleteObjective 等函数契约；只写已确认字段，不手工广播
                    pcall(function() obj.ObjectiveStatus = 1 end)
                    local after = nil
                    pcall(function() after = obj.ObjectiveStatus end)
                    objHandled[key] = true
                    cfg.log("自动目标 %s: %s -> %s (仅字段写入)", clsName, tostring(st), tostring(after))
                elseif st == 1 then
                    objHandled[key] = true
                end
            end
        end
    end
end

local function protectCivilians()
    if not cfg.PROTECT_CIVILIANS then return end
    local n = 0
    for _, civ in ipairs(safe.findAllAlive("CivilianCharacter")) do
        local key = safe.fullName(civ)
        if key ~= "" and not protectedCivs[key] then
            local ok1 = false
            if cfg.EXPERIMENTAL_NATIVE_METHODS then ok1 = pcall(function() civ:SetCanBeDamaged(false) end) end
            local ok2 = pcall(function() civ.bCanBeDamaged = false end)
            if ok1 or ok2 then
                protectedCivs[key] = true
                n = n + 1
            end
        end
    end
    if n > 0 then cfg.log("平民免伤保护: 新增 %d 名", n) end
end

local function autoCollectWeapons(playerPawn)
    if not cfg.AUTO_COLLECT_WEAPONS or not cfg.EXPERIMENTAL_EVIDENCE_COLLECT or not safe.isAlive(playerPawn) then return end
    local cnt = 0
    for _, ec in ipairs(safe.findAllAlive("EvidenceComponent")) do
        local key = safe.fullName(ec)
        if key ~= "" and not collectedEvid[key] then
            local already, being = false, false
            pcall(function() already = (ec:IsEvidenceCollected() == true) or (ec.bEvidenceExtracted == true) end)
            pcall(function() being = (ec.bIsBeingCollected == true) end)
            if already then
                collectedEvid[key] = true
            elseif not being then
                local canCol = false
                local st = nil
                pcall(function() canCol = (ec:CanBeCollected() == true); st = ec.EvidenceState end)
                if canCol or st == 3 then
                    local ownerActor = nil
                    pcall(function() ownerActor = ec:GetOwner() end)
                    -- 只做字段迁移；不手工调 Broadcast，不调用销毁
                    pcall(function() ec.EvidenceState = 1; ec.bEvidenceExtracted = true; ec.bIsBeingCollected = false end)
                    pcall(function() ec.bMarkAsEvidenceWhenNoOwner = false end)
                    pcall(function() ec:OnRep_EvidenceState() end)
                    pcall(function()
                        local ic = ec.EvidenceInteractableComponent
                        if ic ~= nil then
                            ic.bEnabled = false
                            ic.bShowActionPromptInWorld = false
                        end
                    end)
                    if safe.isAlive(ownerActor) then
                        pcall(function() ownerActor:SetActorHiddenInGame(true) end)
                        pcall(function() ownerActor:SetActorEnableCollision(false) end)
                    end
                    collectedEvid[key] = true
                    cnt = cnt + 1
                    if cnt <= 3 then cfg.log("自动收枪(字段迁移): %s st=%s can=%s", key, tostring(st), tostring(canCol)) end
                end
            end
        end
    end
end

local function tryAutoArrestOne(ch, playerPawn, isCiv)
    local key = safe.fullName(ch)
    if key == "" then return false end
    if arrestedChars[key] then return false end
    local dead, incap, unarrestable, surrendered = false, false, false, false
    pcall(function() if ch:IsDeadNotUnconscious() then dead = true end end)
    pcall(function() if ch:IsDeadOrUnconscious() then dead = true; incap = true end end)
    pcall(function() if ch.IncapacitatedBy ~= nil then incap = true end end)
    pcall(function() if ch:IsArrestCapable() == false then unarrestable = true end end)
    pcall(function() surrendered = (ch.bSurrendered == true) or (ch.bSurrenderComplete == true) end)
    if not dead and not incap and not unarrestable then
        pcall(function() if ch:IsDeadOrUnconscious() then dead = true; incap = true end end)
    end

    if dead or unarrestable or incap then
        local rep = false
        pcall(function() rep = (ch:HasBeenReported() == true) or (ch.bHasBeenReported == true) end)
        if rep then arrestedChars[key] = true; return false end
        -- 阶段一：Server_ReportTarget 无正式签名读数，仅在显式实验开关开启时尝试；不保留候选数组
        local ok = pcall(function() playerPawn:Server_ReportTarget(ch) end)
        if ok then
            pcall(function() ch.bHasBeenReported = true; ch.PendingAutoReport = false end)
            arrestedChars[key] = true
            cfg.log("自动汇报(%s): %s", isCiv and "平民" or "嫌犯", key)
            return true
        end
        return false
    end

    if not isCiv and not surrendered then return false end
    -- 阶段一：ArrestComplete 签名未确认，仅在显式实验开关开启时尝试；不保留其余候选
    local ok = pcall(function() ch:ArrestComplete(playerPawn, nil) end)
    if ok then
        arrestedChars[key] = true
        cfg.log("自动捆绑(%s): %s", isCiv and "平民" or "嫌犯", key)
        return true
    end
    return false
end

local function autoArrestTick(playerPawn)
    if not cfg.AUTO_ARREST_ENABLED or not cfg.EXPERIMENTAL_ARREST_REPORT or not safe.isAlive(playerPawn) then return end
    local budget = cfg.AUTO_ARREST_BUDGET or 4
    for _, spec in ipairs({ { "SuspectCharacter", false }, { "CivilianCharacter", true } }) do
        if budget <= 0 then break end
        for _, ch in ipairs(safe.findAllAlive(spec[1])) do
            if budget <= 0 then break end
            if safe.isAlive(ch) and tryAutoArrestOne(ch, playerPawn, spec[2]) then
                budget = budget - 1
            end
        end
    end
end

local function safeMoveCivilianToPlayer(c, pp)
    if not safe.isAlive(c) or not safe.isAlive(pp) then return end
    local navFilter = nil
    pcall(function() navFilter = StaticFindObject("/Script/NavigationSystem.NavigationQueryFilter") end)
    if not safe.isValidObject(navFilter) then navFilter = nil end
    pcall(function() c:SetFocus(pp) end)
    pcall(function() c:MoveToActor(pp, cfg.RUSH_STOP_RADIUS, true, true, true, navFilter, true) end)
end

local function applyCivilianBehavior(pp)
    if not cfg.EXPERIMENTAL_CIVILIAN_BEHAVIOR or cfg.CIV_BEHAVIOR_MODE == "off" then return end
    local n = 0
    for _, civ in ipairs(safe.findAllAlive("CivilianCharacter")) do
        local dead, arr = false, false
        pcall(function() if civ:IsDeadOrUnconscious() then dead = true end end)
        pcall(function() if civ:IsArrested() or safe.isAlive(civ.ArrestedBy) then arr = true end end)
        if not dead and not arr then
            if cfg.CIV_BEHAVIOR_MODE == "surrender" then
                pcall(function()
                    local c = civ.Controller
                    if safe.isAlive(c) and safe.isAlive(c.MoraleComponent) then c.MoraleComponent.Resource = 0.0 end
                end)
                local sur = false
                pcall(function() sur = (civ.bSurrendered == true) end)
                if not sur then
                    -- 只调用单一原生 Surrender；成功与否不裸写 bSurrendered
                    local ok = pcall(function() civ:Surrender() end)
                    if ok then n = n + 1 end
                end
            elseif cfg.CIV_BEHAVIOR_MODE == "exit" then
                local c = nil
                pcall(function() c = civ.Controller end)
                safeMoveCivilianToPlayer(c, pp)
                n = n + 1
            end
        end
    end
    if n > 0 then cfg.log("平民行为(%s): 生效 %d 名", cfg.CIV_BEHAVIOR_MODE, n) end
end

local function unlockAllDoors()
    if not cfg.AUTO_UNLOCK_DOORS or not cfg.EXPERIMENTAL_UNLOCK_DOORS then return end
    local cnt = 0
    for _, d in ipairs(safe.findAllAlive("Door")) do
        local locked, always = false, false
        pcall(function() locked = (d.bLocked == true); always = (d.bAlwaysLocked == true) end)
        if locked and not always then
            local ok = pcall(function() d:UnlockDoor() end)
            if not ok then pcall(function() d:Unlock() end) end
            cnt = cnt + 1
        end
    end
    doorsUnlocked = true
    if cnt > 0 then cfg.log("自动解锁门: 普通锁门 %d 扇（跳过 bAlwaysLocked）", cnt) end
end

function M.toggleCivMode(pp)
    if not cfg.EXPERIMENTAL_CIVILIAN_BEHAVIOR then
        toast.show("F11 已停用: 未验原生API默认关闭")
        return
    end
    if not safe.isAlive(pp) then local _, p = safe.getPlayerController(); pp = p end
    cfg.CIV_BEHAVIOR_MODE = (cfg.CIV_BEHAVIOR_MODE == "surrender") and "exit" or "surrender"
    toast.show(string.format("F11 平民模式 -> %s", cfg.CIV_BEHAVIOR_MODE))
    if safe.isAlive(pp) then applyCivilianBehavior(pp) end
end

function M.tick(tickCount, playerPawn)
    autoCompleteObjectives()
    qolTick = qolTick + 1
    if qolTick % cfg.AUTO_SWEEP_INTERVAL == 0 then
        protectCivilians()
        if safe.isAlive(playerPawn) then
            if cfg.AUTO_COLLECT_WEAPONS and cfg.EXPERIMENTAL_EVIDENCE_COLLECT then autoCollectWeapons(playerPawn) end
            if cfg.AUTO_ARREST_ENABLED and cfg.EXPERIMENTAL_ARREST_REPORT then autoArrestTick(playerPawn) end
        end
        if cfg.EXPERIMENTAL_CIVILIAN_BEHAVIOR and cfg.CIV_BEHAVIOR_MODE ~= "off" then applyCivilianBehavior(playerPawn) end
    end
    if cfg.AUTO_UNLOCK_DOORS and cfg.EXPERIMENTAL_UNLOCK_DOORS and not doorsUnlocked and tickCount >= 4 then
        unlockAllDoors()
    end
end
return M
