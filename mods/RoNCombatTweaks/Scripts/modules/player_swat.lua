-- mods/RoNCombatTweaks/Scripts/modules/player_swat.lua
-- 玩家/SWAT：血量、移速、止血、清伤、免控、SWAT感知、盾牌
local M = {}
local cfg, safe, lifecycle
local tracked, probed, bleedCount, injuryCount, swatSenseDone = {}, {}, {}, {}, {}
local swatScanTick, stunLogCount = 0, 0
local shieldDone = false
local LIMBS = { "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local INJURY_FLAGS = { "bHeadInjured", "bTorsoInjured", "bLeftArmInjured", "bRightArmInjured", "bLeftLegInjured", "bRightLegInjured" }

function M.init(c, s, l)
    cfg, safe, lifecycle = c, s, l
    lifecycle.onReset("player_swat", M.reset)
end

function M.reset()
    tracked, probed, bleedCount, injuryCount, swatSenseDone = {}, {}, {}, {}, {}
    swatScanTick, stunLogCount, shieldDone = 0, 0, false
end

function M.applyHealth(pawn, label)
    local hc = safe.getHealthComponent(pawn)
    if not hc then cfg.log("%s 无 CharacterHealth 组件", label); return end
    pcall(function() hc.MaxResourceLimit = cfg.TARGET_HP end)
    pcall(function() hc.MaxResource = cfg.TARGET_HP end)
    pcall(function() hc.OriginalMaxResource = cfg.TARGET_HP end)
    pcall(function() hc.Resource = cfg.TARGET_HP end)
    local key = safe.fullName(pawn)
    if key ~= "" then tracked[key] = { pawn = pawn, comp = hc, label = label } end
    local cur, mx
    pcall(function() cur = hc.Resource; mx = hc.MaxResource end)
    cfg.log("%s 血量: %s/%s", label, tostring(cur), tostring(mx))
end

local function boostSwatSense(pawn)
    if not cfg.SWAT_SENSE_BOOST or not safe.isAlive(pawn) then return end
    local ctrl = nil
    pcall(function() ctrl = pawn.Controller end)
    if not safe.isAlive(ctrl) then return end
    local perc, sc, hc
    pcall(function() perc = ctrl.AIPerceptionComponent; sc = ctrl.SightConfig; hc = ctrl.HearingConfig end)
    if not safe.isAlive(sc) and not safe.isAlive(hc) then return end
    if safe.isAlive(sc) then
        local sk = safe.fullName(sc)
        if sk ~= "" and not swatSenseDone[sk] then
            swatSenseDone[sk] = true
            local oldR, oldL, oldA = 0, 0, 0
            pcall(function() oldR = sc.SightRadius or 0; oldL = sc.LoseSightRadius or 0; oldA = sc.PeripheralVisionAngleDegrees or 0 end)
            local newR = math.min(math.max(oldR * 1.35, 4500.0), 22000.0)
            local newL = math.min(math.max(oldL * 1.35, 5500.0), 26000.0)
            local newA = math.max(oldA, 120.0)
            pcall(function() sc.SightRadius = newR; sc.LoseSightRadius = newL; sc.PeripheralVisionAngleDegrees = newA end)
            if cfg.EXPERIMENTAL_NATIVE_METHODS and safe.isAlive(perc) then pcall(function() perc:ConfigureSense(sc) end) end
            cfg.log("SWAT视野: R %.0f->%.0f L %.0f->%.0f A %.0f->%.0f", oldR, newR, oldL, newL, oldA, newA)
        end
    end
    if safe.isAlive(hc) then
        local hk = safe.fullName(hc)
        if hk ~= "" and not swatSenseDone[hk] then
            swatSenseDone[hk] = true
            local oldH = 0
            pcall(function() oldH = hc.HearingRange or 0 end)
            local newH = math.min(math.max(oldH * 1.35, 4000.0), 20000.0)
            pcall(function() hc.HearingRange = newH; hc.LoSHearingRange = math.min(math.max(newH, 4500.0), 22000.0) end)
            if cfg.EXPERIMENTAL_NATIVE_METHODS and safe.isAlive(perc) then pcall(function() perc:ConfigureSense(hc) end) end
            cfg.log("SWAT听觉: %.0f->%.0f", oldH, newH)
        end
    end
end

function M.applyMove(pawn, label)
    local cm = nil
    pcall(function() cm = pawn.CharacterMovement end)
    if not safe.isAlive(cm) then return end
    local before = nil
    pcall(function() before = cm.MaxWalkSpeed end)
    local ok = pcall(function() cm.MaxWalkSpeed = cfg.TARGET_WALK end)
    if label == "玩家" and cfg.PLAYER_STUN_IMMUNE then
        pcall(function() pawn.FearSuppressionScale = 0.0 end)
        pcall(function() pawn.GasDamageDecay = 999.0 end)
        pcall(function() pawn.StunMovementSpeedMultiplier = 1.0 end)
    elseif label == "SWAT" then
        boostSwatSense(pawn)
    end
    cfg.log("%s MaxWalkSpeed: %s -> %s (ok=%s)", label, tostring(before), tostring(cfg.TARGET_WALK), tostring(ok))
end

local function stopBleed(pawn, label)
    if not cfg.EXPERIMENTAL_NATIVE_METHODS then return end
    local comp = nil
    pcall(function() comp = pawn.BleedComponent end)
    if not safe.isAlive(comp) then return end
    local bleeding = nil
    pcall(function() bleeding = comp:IsBleeding() end)
    if bleeding ~= true then return end
    pcall(function() comp:StopBleeding() end)
    bleedCount[label] = (bleedCount[label] or 0) + 1
end

local function clearInjury(pawn, hcomp, label)
    local isPlayer = (label == "玩家")
    local ch = safe.isAlive(hcomp) and hcomp or safe.getHealthComponent(pawn)
    local ps = nil
    if isPlayer then pcall(function() ps = pawn.PlayerState end) end
    if not safe.isAlive(ch) and not safe.isAlive(ps) then return end
    local probe = not probed[label]
    if probe then
        probed[label] = true
        if cfg.EXPERIMENTAL_NATIVE_METHODS and safe.isAlive(ch) then
            local ok1, ok2 = pcall(function() ch:ResetAllLimbHealth() end), pcall(function() ch:ResetAllLimbTickets() end)
            cfg.log("能力自测 %s: ResetAllLimbHealth=%s ResetAllLimbTickets=%s", label, tostring(ok1), tostring(ok2))
        end
    end
    local marks = {}
    if isPlayer and safe.isAlive(ps) then
        for _, f in ipairs(INJURY_FLAGS) do
            local v = nil
            pcall(function() v = ps[f] end)
            if v == true then marks[#marks + 1] = f end
        end
    end
    local wounded = 0
    if cfg.EXPERIMENTAL_NATIVE_METHODS and safe.isAlive(ch) then
        for _, ln in ipairs(LIMBS) do
            pcall(function()
                local limb = ch[ln]
                if limb ~= nil then
                    local mx = limb.MaxHealth
                    if type(mx) ~= "number" or mx <= 0 then mx = limb.OriginalMaxHealth end
                    if type(mx) == "number" and mx > 0 then
                        local cur = limb.Health
                        local tk, mtk = limb.Tickets, limb.MaxTickets
                        local lowHealth = type(cur) ~= "number" or cur < mx - 0.001
                        local lowTickets = type(tk) == "number" and type(mtk) == "number" and tk < mtk
                        if lowHealth or lowTickets then wounded = wounded + 1 end
                    end
                end
            end)
        end
    end
    if #marks == 0 and wounded == 0 then return end
    if safe.isAlive(ps) then
        for _, f in ipairs(marks) do pcall(function() ps[f] = false end) end
    end
    pcall(function() pawn.SpeedPercentLossPerLegInjury = 0 end)
    if cfg.EXPERIMENTAL_NATIVE_METHODS and safe.isAlive(ch) then
        pcall(function() ch:ResetAllLimbHealth() end)
        pcall(function() ch:ResetAllLimbTickets() end)
        pcall(function() ch:SetHealthStatus(0) end)
        if isPlayer then
            local widgets = safe.findAllAlive("W_DamagePaperdoll_C")
            for _, w in ipairs(widgets) do
                local res = nil
                pcall(function() res = ch.Resource end)
                pcall(function() w:UpdateHealthBP(res) end)
            end
        end
    end
    pcall(function() if pawn.CharacterMovement ~= nil then pawn.CharacterMovement.MaxWalkSpeed = cfg.TARGET_WALK end end)
    injuryCount[label] = (injuryCount[label] or 0) + 1
end

local function clearPlayerStun(pawn)
    if not cfg.PLAYER_STUN_IMMUNE or not safe.isAlive(pawn) then return end
    local stunned, aimLock, gasT, gasA = false, false, 0, 0
    pcall(function() stunned = (pawn.bRepStunned == true) end)
    pcall(function() aimLock = (pawn.bStunAimLocked == true) end)
    pcall(function() gasT = pawn.GasDamageTaken or 0 end)
    pcall(function() gasA = pawn.GasDamageAccumulated or 0 end)
    if not stunned and not aimLock and gasT <= 0.001 and gasA <= 0.001 then return end
    -- 阶段一结论：EndStun 精确参数未确认，这里只清已知实例字段，不盲调候选函数
    pcall(function() pawn.bRepStunned = false end)
    pcall(function() pawn.bStunAimLocked = false end)
    pcall(function() pawn.StunMovementSpeedMultiplier = 1.0 end)
    pcall(function() pawn.GasDamageTaken = 0.0 end)
    pcall(function() pawn.GasDamageAccumulated = 0.0 end)
    pcall(function() pawn.FearSuppressionScale = 0.0 end)
    pcall(function() pawn.BoneSuppressionAmount = 0.0 end)
    stunLogCount = stunLogCount + 1
    if stunLogCount <= 5 or stunLogCount % 30 == 0 then
        cfg.log("玩家免控: 字段复位 stunned=%s aimLock=%s gas=%.2f/%.2f", tostring(stunned), tostring(aimLock), gasT, gasA)
    end
end

local function heal()
    for key, rec in pairs(tracked) do
        if not safe.isAlive(rec.pawn) or not safe.isAlive(rec.comp) then
            tracked[key] = nil
        else
            stopBleed(rec.pawn, rec.label)
            clearInjury(rec.pawn, nil, rec.label)
            if rec.label == "玩家" then clearPlayerStun(rec.pawn) end
            local cur, mx
            local ok = pcall(function() cur = rec.comp.Resource; mx = rec.comp.MaxResource end)
            if ok and type(cur) == "number" and type(mx) == "number" and cur > 0 and cur < mx then
                pcall(function() rec.comp.Resource = math.min(mx, cur + mx * 0.05) end)
            end
        end
    end
end

local function countTrackedSwat()
    local n = 0
    for _, rec in pairs(tracked) do
        if rec.label == "SWAT" and safe.isAlive(rec.pawn) then n = n + 1 end
    end
    return n
end

local function trackSwat()
    swatScanTick = swatScanTick + 1
    if countTrackedSwat() >= 4 and (swatScanTick % 15 ~= 0) then return end
    for _, ch in ipairs(safe.findAllAlive("Character")) do
        local cn = ""
        pcall(function() cn = ch:GetClass():GetFullName():lower() end)
        if cn:find("swat", 1, true) then
            local key = safe.fullName(ch)
            if key ~= "" and not tracked[key] then
                M.applyHealth(ch, "SWAT")
                M.applyMove(ch, "SWAT")
            end
        end
    end
end

local function tuneShield()
    if not cfg.EXPERIMENTAL_NATIVE_METHODS then return end
    if shieldDone then return end
    local cls = nil
    pcall(function() cls = StaticFindObject("/Game/Blueprints/Items/WeaponsRevised/MW_Shield/BP_BallisticShield_MW3.BP_BallisticShield_MW3_C") end)
    if not safe.isValidObject(cls) then return end
    local cdo = nil
    pcall(function() cdo = cls:GetDefaultObject() end)
    if not safe.isValidObject(cdo) then return end
    if not pcall(function() cdo.FlashCount = 6; cdo.FlashCD = 15.0 end) then return end
    shieldDone = true
    local v1, v2
    pcall(function() v1 = cdo.FlashCount; v2 = cdo.FlashCD end)
    cfg.log("盾牌改后 FlashCount=%s FlashCD=%s", tostring(v1), tostring(v2))
end

function M.onPlayerReady(pawn, label)
    if safe.isAlive(pawn) then M.applyHealth(pawn, label or "玩家"); M.applyMove(pawn, label or "玩家") end
end

function M.tick(pawn, tickCount, inMission)
    if safe.isAlive(pawn) then
        local key = safe.fullName(pawn)
        if key ~= "" and not tracked[key] then
            M.applyHealth(pawn, "玩家")
            M.applyMove(pawn, "玩家")
        end
    end
    heal()
    tuneShield()
    if inMission and tickCount % 2 == 0 then trackSwat() end
end
return M
