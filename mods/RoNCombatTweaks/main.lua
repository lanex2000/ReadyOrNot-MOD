-- RoNCombatTweaks v7 稳定版 2026-12-13
-- 只保留已验证核心: 血量3000+回血 / MaxWalkSpeed 450 / 后坐力削减 / SWAT 同步 / F8 全量探针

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

local function dumpAll(obj, label)
    if not valid(obj) then log("DUMP %s: 无效", label); return end
    log("DUMP %s = %s", label, obj:GetClass():GetFullName())
    eachProperty(obj, function(prop)
        local n = prop:GetFName():ToString()
        local v
        pcall(function() v = obj[n] end)
        local s = tostring(v)
        if #s > 100 then s = s:sub(1, 100) .. "..." end
        log("  %s <%s> = %s", n, prop:GetClass():GetFName():ToString(), s)
    end)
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

local recoilDone = {}
local RECOIL_FACTORS = {
    RecoilFireStrength = 0.4, RecoilFireStrengthFirst = 0.4, RecoilAngleStrength = 0.4,
    RecoilRandomness = 0.5, FirstShotRecoil = 0.5, ADSRecoilMultiplier = 0.6,
    RecoilFireADSModifier = 0.5, RecoilMultiplierPitch = 0.5, RecoilMultiplierYaw = 0.5,
    FirstShotSpread = 0.5, ADSSpreadMultiplier = 0.5, VelocitySpreadMultiplier = 0.5,
    RecoilBuildupDampStrength = 1.5, RecoilDampStrength = 1.5,
    RecoilReturnRate = 1.5, RecoilReturnPercentage = 1.2,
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

local function heal()
    for key, rec in pairs(tracked) do
        if not valid(rec.pawn) or not valid(rec.comp) then
            tracked[key] = nil
        else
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

local dumped = false
local function fullDump()
    local pc = getPC()
    if not valid(pc) then log("dump: 无控制器"); return end
    dumpAll(pc, "PlayerController")
    local pawn
    pcall(function() pawn = pc.Pawn end)
    if valid(pawn) then
        dumpAll(pawn, "pawn")
        local inv = findObjProp(pawn, "inventory")
        if inv then dumpAll(inv.value, "inventory") end
        local hud = FindFirstOf("HUD")
        if valid(hud) then dumpAll(hud, "HUD") end
    end
end

RegisterKeyBind(Key.F8, {}, function() fullDump() end)

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(self, NewPawn)
    local pc = self:get()
    ExecuteWithDelay(2000, function()
        if not valid(pc) then return end
        local pawn
        pcall(function() pawn = pc.Pawn end)
        if valid(pawn) then
            applyHealth(pawn, "玩家")
            applyMove(pawn, "玩家")
            if not dumped then dumped = true; ExecuteWithDelay(3000, function() fullDump() end) end
        end
    end)
end)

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
        end)
        if not ok then log("循环异常: %s", tostring(err)) end
        tick()
    end)
end

log("脚本已加载 v7 稳定版")
tick()
