-- RoNCombatTweaks v7 仅核心(无UI) 2026-12-13
local TAG = "[RoNTweak]"
local function log(fmt, ...) print(TAG .. " " .. string.format(fmt, ...) .. "\n") end
local function valid(o) return o ~= nil and o:IsValid() end

local function eachProperty(obj, fn)
    local cls = obj:GetClass()
    while valid(cls) do
        cls:ForEachProperty(fn)
        cls = cls:GetSuperStruct()
    end
end

local function getPC()
    local list
    local ok = pcall(function() list = FindAllOf("PlayerController") end)
    if not ok or not list then return nil end
    for _, pc in pairs(list) do
        if valid(pc) then
            local pawn
            pcall(function() pawn = pc.Pawn end)
            if valid(pawn) then
                local isp = false
                pcall(function() isp = pawn:IsPlayerControlled() end)
                if isp then return pc end
            end
        end
    end
    return nil
end

local function findObjProp(obj, pattern)
    local found = nil
    eachProperty(obj, function(prop)
        if prop:IsA(PropertyTypes.ObjectProperty) then
            local name = prop:GetFName():ToString()
            if name:lower():find(pattern, 1, true) then
                local v
                local ok = pcall(function() v = obj[name] end)
                if ok and valid(v) then found = { name = name, value = v }; return true end
            end
        end
    end)
    return found
end

local TARGET_HP = 3000.0
local TARGET_WALK = 450.0
local tracked = {}

local function applyHealth(pawn, label)
    local comp = findObjProp(pawn, "health")
    if not comp then log("%s 无 health 组件", label); return end
    pcall(function() comp.value.MaxResourceLimit = TARGET_HP end)
    pcall(function() comp.value.MaxResource = TARGET_HP end)
    pcall(function() comp.value.OriginalMaxResource = TARGET_HP end)
    pcall(function() comp.value.Resource = TARGET_HP end)
    local key = ""
    pcall(function() key = pawn:GetFullName() end)
    if key ~= "" then tracked[key] = { pawn = pawn, comp = comp.value, label = label } end
    local cur, mx
    pcall(function() cur = comp.value.Resource; mx = comp.value.MaxResource end)
    log("%s 血量: %s/%s", label, tostring(cur), tostring(mx))
end

local function applyMove(pawn, label)
    local cm
    pcall(function() cm = pawn.CharacterMovement end)
    if not valid(cm) then return end
    local before
    pcall(function() before = cm.MaxWalkSpeed end)
    local ok = pcall(function() cm.MaxWalkSpeed = TARGET_WALK end)
    log("%s MaxWalkSpeed: %s -> %s (ok=%s)", label, tostring(before), tostring(TARGET_WALK), tostring(ok))
end

local recoilDone = _G.__ronRecoilApplied
if not recoilDone then recoilDone = {}; _G.__ronRecoilApplied = recoilDone end
local RECOIL_FACTORS = {
    RecoilFireStrength = 0.4, RecoilFireStrengthFirst = 0.4, RecoilAngleStrength = 0.4,
    RecoilRandomness = 0.5, FirstShotRecoil = 0.5, ADSRecoilMultiplier = 0.6,
    RecoilFireADSModifier = 0.5, RecoilMultiplierPitch = 0.5, RecoilMultiplierYaw = 0.5,
    FirstShotSpread = 0.5, ADSSpreadMultiplier = 0.5, VelocitySpreadMultiplier = 0.5,
}

local function applyWeapons(inv)
    if not valid(inv) then return end
    local arr
    if not pcall(function() arr = inv.InventoryItems end) or not arr then return end
    pcall(function()
        arr:ForEach(function(i, elem)
            local w = elem:get()
            if not valid(w) then return end
            local key
            pcall(function() key = w:GetFullName() end)
            if not key or recoilDone[key] then return end
            recoilDone[key] = true
            eachProperty(w, function(prop)
                if prop:IsA(PropertyTypes.FloatProperty) then
                    local n = prop:GetFName():ToString()
                    local f = RECOIL_FACTORS[n]
                    if f then
                        local v
                        local ok = pcall(function() v = w[n] end)
                        if ok and type(v) == "number" then
                            local nv = v * f
                            pcall(function() w[n] = nv end)
                            log("后坐力 %s: %s -> %s", n, tostring(v), tostring(nv))
                        end
                    end
                end
            end)
        end)
    end)
end

local bleedCount = {}
-- 流血:PlayerCharacter.BleedComponent:IsBleeding()/StopBleeding()(StatusImmunity 同款口子)
local function stopBleed(pawn, label)
    local comp
    local ok = pcall(function() comp = pawn.BleedComponent end)
    if not ok or not comp or not valid(comp) then return end
    local bleeding
    local ok2 = pcall(function() bleeding = comp:IsBleeding() end)
    if not ok2 or bleeding ~= true then return end
    pcall(function() comp:StopBleeding() end)
    bleedCount[label] = (bleedCount[label] or 0) + 1
    local n = bleedCount[label]
    if n <= 3 or n % 120 == 0 then log("止血 %s: 已停止流血(第%d次)", label, n) end
end

local injuryCount = {}
local INJURY_FLAGS = { "bLeftArmInjured", "bRightArmInjured", "bLeftLegInjured", "bRightLegInjured", "bHeadInjured", "bTorsoInjured", "bHasInjury" }
-- 肢体受伤:清零血量组件/角色上的受伤标记,并把腿伤减速归零
local function clearInjury(pawn, hcomp, label)
    local hit = false
    for _, target in ipairs({ pawn, hcomp }) do
        if valid(target) then
            for _, f in ipairs(INJURY_FLAGS) do
                pcall(function() if target[f] == true then target[f] = false; hit = true end end)
            end
            pcall(function() if target.InjuryCount ~= nil and target.InjuryCount > 0 then target.InjuryCount = 0; hit = true end end)
            pcall(function() if target.SpeedPercentLossPerLegInjury ~= nil and target.SpeedPercentLossPerLegInjury > 0 then target.SpeedPercentLossPerLegInjury = 0; hit = true end end)
        end
    end
    if hit then
        pcall(function() if pawn.CharacterMovement ~= nil then pawn.CharacterMovement.MaxWalkSpeed = TARGET_WALK end end)
        injuryCount[label] = (injuryCount[label] or 0) + 1
        local n = injuryCount[label]
        if n <= 3 or n % 120 == 0 then log("清伤 %s: 已恢复(第%d次)", label, n) end
    end
end

local function heal()
    for key, rec in pairs(tracked) do
        if not valid(rec.pawn) or not valid(rec.comp) then
            tracked[key] = nil
        else
            stopBleed(rec.pawn, rec.label)
            clearInjury(rec.pawn, rec.comp, rec.label)
            local cur, mx
            local ok = pcall(function() cur = rec.comp.Resource; mx = rec.comp.MaxResource end)
            if ok and type(cur) == "number" and type(mx) == "number" and cur > 0 and cur < mx then
                local nv = math.min(mx, cur + mx * 0.05)
                pcall(function() rec.comp.Resource = nv end)
                rec.n = (rec.n or 0) + 1
                if rec.n <= 3 or rec.n % 120 == 0 then log("回血 %s: %s -> %s", rec.label, tostring(cur), tostring(nv)) end
            end
        end
    end
end

local function trackSwat()
    local all
    local ok = pcall(function() all = FindAllOf("Character") end)
    if not ok or not all then return end
    for _, ch in pairs(all) do
        if valid(ch) then
            local cn = ""
            pcall(function() cn = ch:GetClass():GetFullName():lower() end)
            if cn:find("swat", 1, true) then
                local key
                pcall(function() key = ch:GetFullName() end)
                if key and not tracked[key] then applyHealth(ch, "SWAT"); applyMove(ch, "SWAT") end
            end
        end
    end
end

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(self, NewPawn)
    local pc = self:get()
    ExecuteWithDelay(2000, function()
        if not valid(pc) then return end
        local pawn
        pcall(function() pawn = pc.Pawn end)
        if valid(pawn) then applyHealth(pawn, "玩家"); applyMove(pawn, "玩家") end
    end)
end)


local shieldDone = false
local function tuneShield()
    if shieldDone then return end
    local cls
    pcall(function() cls = StaticFindObject("/Game/Blueprints/Items/WeaponsRevised/MW_Shield/BP_BallisticShield_MW3.BP_BallisticShield_MW3_C") end)
    if not valid(cls) then return end
    shieldDone = true
    local cdo
    pcall(function() cdo = cls:GetDefaultObject() end)
    if not valid(cdo) then log("盾牌: CDO 无效"); return end
    for _, n in ipairs({ "FlashCount", "FlashCD", "FlashAgainCD" }) do
        local v
        pcall(function() v = cdo[n] end)
        log("盾牌字段 %s = %s", n, tostring(v))
    end
    pcall(function() cdo.FlashCount = 6 end)
    pcall(function() cdo.FlashCD = 15.0 end)
    local v1, v2
    pcall(function() v1 = cdo.FlashCount; v2 = cdo.FlashCD end)
    log("盾牌改后 FlashCount=%s FlashCD=%s", tostring(v1), tostring(v2))
end

local function tick()
    ExecuteWithDelay(1000, function()
        local ok, err = pcall(function()
            local pc = getPC()
            if valid(pc) then
                local pawn
                pcall(function() pawn = pc.Pawn end)
                if valid(pawn) then
                    local key = ""
                    pcall(function() key = pawn:GetFullName() end)
                    if key ~= "" and not tracked[key] then applyHealth(pawn, "玩家"); applyMove(pawn, "玩家") end
                    local inv = findObjProp(pawn, "inventory")
                    if inv then applyWeapons(inv.value) end
                end
            end
            heal()
            trackSwat()
            tuneShield()
        end)
        if not ok then log("循环异常: %s", tostring(err)) end
        tick()
    end)
end

-- usmap 已导出到 Binaries\Win64\Mappings.usmap,不再每次加载/热重载重导
log("脚本已加载 v7 仅核心")
tick()
