-- RoNCombatTweaks v3 2026-12-12
-- 按现成模组写法重写: ClientRestart 钩子 + 全程 IsValid 判空 + pcall 兜底

local UEHelpers = require("UEHelpers")
local TAG = "[RoNTweaks]"
local function log(fmt, ...) print(TAG .. " " .. string.format(fmt, ...) .. "\n") end
local function valid(o) return o ~= nil and o:IsValid() end

local function eachProperty(obj, fn)
    local cls = obj:GetClass()
    while valid(cls) do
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
                local v
                local ok = pcall(function() v = obj[name] end)
                if ok and valid(v) then found = { name = name, value = v }; return true end
            end
        end
    end)
    return found
end

local function healthFields(comp)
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

local tracked = {}

local function track(pawn, label)
    if not valid(pawn) then return end
    local key
    local ok = pcall(function() key = pawn:GetFullName() end)
    if not ok or not key or tracked[key] then return end
    local comp = findObjProp(pawn, "health")
    if not comp then log("%s %s 未找到血量组件", label, pawn:GetClass():GetFullName()); return end
    local cur, max = healthFields(comp.value)
    tracked[key] = { pawn = pawn, comp = comp.value, cur = cur, max = max }
    log("%s %s 血量字段 current=%s max=%s", label, pawn:GetClass():GetFullName(), tostring(cur), tostring(max))
end

local function applyPlayer(pawn)
    if not valid(pawn) then return end
    local isPlayer = false
    local ok = pcall(function() isPlayer = pawn:IsPlayerControlled() end)
    if not ok or not isPlayer then return end
    if pawn.__ronTweaked then return end
    pawn.__ronTweaked = true
    log("玩家: %s", pawn:GetClass():GetFullName())
    eachProperty(pawn, function(prop)
        if prop:IsA(PropertyTypes.FloatProperty) then
            local n = prop:GetFName():ToString()
            local v
            local got = pcall(function() v = pawn[n] end)
            if got and type(v) == "number" then
                if n == "RunSpeed" then pcall(function() pawn[n] = v * 1.6 end); log("移速 %s: %s -> %s", n, v, v * 1.6)
                elseif n == "WalkSpeedMultiplier" then pcall(function() pawn[n] = 1.4 end); log("移速 %s -> 1.4", n)
                elseif n == "RecoilSpeed" then pcall(function() pawn[n] = v * 2.0 end); log("后坐恢复 %s: %s -> %s", n, v, v * 2.0) end
            end
        end
    end)
    local wpn = findObjProp(pawn, "weapon")
    if not wpn then log("武器属性未找到, 后坐力待补"); return end
    eachProperty(wpn.value, function(prop)
        if prop:IsA(PropertyTypes.FloatProperty) then
            local n = prop:GetFName():ToString()
            if n:lower():find("recoil", 1, true) then
                local v
                local got = pcall(function() v = wpn.value[n] end)
                if got and type(v) == "number" and v ~= 0 then pcall(function() wpn.value[n] = v * 0.35 end); log("武器 %s: %s -> %s", n, v, v * 0.35) end
            end
        end
    end)
end

local function heal()
    for key, rec in pairs(tracked) do
        if not valid(rec.pawn) or not valid(rec.comp) then
            tracked[key] = nil
        elseif rec.cur and rec.max then
            local mx, cu
            local ok = pcall(function() mx = rec.comp[rec.max]; cu = rec.comp[rec.cur] end)
            if ok and type(mx) == "number" and type(cu) == "number" then
                pcall(function() rec.comp[rec.cur] = math.min(mx, cu + mx * 0.05) end)
            end
        end
    end
end

local function trackSwat()
    local all
    local ok = pcall(function() all = FindAllOf("Character") end)
    if not ok or not all then return end
    for _, obj in pairs(all) do
        if valid(obj) then
            local cls = ""
            pcall(function() cls = obj:GetClass():GetFullName():lower() end)
            if cls:find("swat", 1, true) then track(obj, "SWAT") end
        end
    end
end

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(self, NewPawn)
    local pc = self:get()
    ExecuteWithDelay(1500, function()
        if not valid(pc) then return end
        local pawn = pc.Pawn
        if valid(pawn) then applyPlayer(pawn); track(pawn, "玩家") end
    end)
end)

local tickCount = 0
local function tick()
    ExecuteWithDelay(1000, function()
        local ok, err = pcall(function()
            local pc = UEHelpers.GetPlayerController()
            if valid(pc) then
                local pawn = pc.Pawn
                if valid(pawn) then
                    applyPlayer(pawn)
                    track(pawn, "玩家")
                end
            end
            heal()
            tickCount = tickCount + 1
            if tickCount % 3 == 0 then trackSwat() end
        end)
        if not ok then log("循环异常: %s", tostring(err)) end
        tick()
    end)
end

tick()
