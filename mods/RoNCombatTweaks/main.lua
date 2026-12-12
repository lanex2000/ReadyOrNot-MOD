-- RoNCombatTweaks v2 2026-12-12
-- 玩家与 SWAT AI 回血、玩家移速/后坐力; 全部读数写 UE4SS.log

local UEHelpers = require("UEHelpers")
local TAG = "[RoNTweaks]"
local function log(fmt, ...) print(TAG .. " " .. string.format(fmt, ...) .. "\n") end

local function safe(fn, ...)
    local ok, a = pcall(fn, ...)
    if not ok then return nil, tostring(a) end
    return a
end

local function eachProperty(obj, fn)
    local cls = obj:GetClass()
    while cls and cls:IsValid() do
        cls:ForEachProperty(fn)
        cls = cls:GetSuperStruct()
    end
end

local function findObjProp(obj, pattern)
    local found = nil
    eachProperty(obj, function(prop)
        if prop:IsA(PropertyTypes.ObjectProperty) then
            local name = prop:GetFName():ToString()
            if name:lower():find(pattern, 1, true) then
                local v = safe(function() return obj[name] end)
                if v and v:IsValid() then found = { name = name, value = v }; return true end
            end
        end
    end)
    return found
end

local function healthFieldNames(comp)
    local cur, max = nil, nil
    eachProperty(comp, function(prop)
        if prop:IsA(PropertyTypes.FloatProperty) then
            local n = prop:GetFName():ToString()
            local l = n:lower()
            if l == "health" or l == "currenthealth" or l == "current_health" then cur = n end
            if l == "maxhealth" or l == "max_health" or l == "maximumhealth" then max = n end
        end
    end)
    return cur, max
end

local Tracked = {}

local function className(obj)
    local s = safe(function() return obj:GetClass():GetFullName() end)
    return s or "?"
end

local function isSwatLike(pawn)
    local s = className(pawn):lower()
    return s:find("swat", 1, true) ~= nil
end

local function isPlayerPawn(pawn)
    return safe(function() return pawn:IsPlayerControlled() end) == true
end

local function discover(pawn, reason)
    if not pawn or not pawn:IsValid() then return end
    local key = safe(function() return pawn:GetFullName() end)
    if not key then return end
    if Tracked[key] then return end
    local comp = findObjProp(pawn, "health")
    if not comp then
        log("%s %s 未找到血量组件", reason, className(pawn))
        return
    end
    local cur, max = healthFieldNames(comp.value)
    Tracked[key] = { pawn = pawn, comp = comp.value, cur = cur, max = max, name = className(pawn) }
    log("%s %s 血量字段 current=%s max=%s", reason, className(pawn), tostring(cur), tostring(max))
    if cur and max then
        local mx = safe(function() return comp.value[max] end)
        if type(mx) == "number" then safe(function() comp.value[cur] = mx end) end
    end
end

local function tweakPlayer(pawn)
    if not pawn or not pawn:IsValid() or not isPlayerPawn(pawn) then return end
    if pawn.__ronTweaked then return end
    pawn.__ronTweaked = true
    log("玩家角色: %s", className(pawn))
    eachProperty(pawn, function(prop)
        if prop:IsA(PropertyTypes.FloatProperty) then
            local n = prop:GetFName():ToString()
            local v = safe(function() return pawn[n] end)
            if type(v) == "number" then
                if n == "RunSpeed" then safe(function() pawn[n] = v * 1.6 end); log("移速 %s: %s -> %s", n, v, v * 1.6)
                elseif n == "WalkSpeedMultiplier" then safe(function() pawn[n] = 1.4 end); log("移速 %s: %s -> 1.4", n, v)
                elseif n == "RecoilSpeed" then safe(function() pawn[n] = v * 2.0 end); log("后坐恢复 %s: %s -> %s", n, v, v * 2.0) end
            end
        end
    end)
    local wpn = findObjProp(pawn, "weapon")
    if wpn then
        eachProperty(wpn.value, function(prop)
            if prop:IsA(PropertyTypes.FloatProperty) then
                local n = prop:GetFName():ToString()
                if n:lower():find("recoil", 1, true) then
                    local v = safe(function() return wpn.value[n] end)
                    if type(v) == "number" and v ~= 0 then safe(function() wpn.value[n] = v * 0.35 end); log("武器 %s: %s -> %s", n, v, v * 0.35) end
                end
            end
        end)
    else
        log("玩家武器属性未找到, 后坐力待补")
    end
end

local function healAll()
    for key, rec in pairs(Tracked) do
        if rec.pawn and rec.pawn:IsValid() and rec.cur and rec.max then
            local mx = safe(function() return rec.comp[rec.max] end)
            local cu = safe(function() return rec.comp[rec.cur] end)
            if type(mx) == "number" and type(cu) == "number" then
                safe(function() rec.comp[rec.cur] = math.min(mx, cu + mx * 0.05) end)
            end
        else
            Tracked[key] = nil
        end
    end
end

local function tick()
    ExecuteWithDelay(1000, function()
        safe(function()
            local pc = UEHelpers.GetPlayerController()
            local pawn = pc and pc.Pawn
            if pawn then tweakPlayer(pawn); discover(pawn, "玩家") end
        end)
        safe(healAll)
        tick()
    end)
end

NotifyOnNewObject("/Script/Engine.Character", function(obj)
    ExecuteWithDelay(2000, function()
        if isPlayerPawn(obj) then discover(obj, "玩家(新)") elseif isSwatLike(obj) then discover(obj, "SWAT") end
    end)
end)

tick()
