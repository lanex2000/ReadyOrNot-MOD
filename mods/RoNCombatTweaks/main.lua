-- RoNCombatTweaks v4 2026-12-12
-- 全量探针版: 打印玩家/PC/血量组件/移动组件/武器 的全部属性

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

local function dumpAll(obj, label)
    if not valid(obj) then log("全量探针 %s: 无效对象", label); return end
    log("全量探针 %s: %s", label, obj:GetClass():GetFullName())
    eachProperty(obj, function(prop)
        local n = prop:GetFName():ToString()
        local ty = prop:GetClass():GetFName():ToString()
        local v
        pcall(function() v = obj[n] end)
        local s = tostring(v)
        if #s > 90 then s = s:sub(1, 90) .. "..." end
        log("  %s (%s) = %s", n, ty, s)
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

local probedPawn, probedPC = {}, false

local function probePawn(pawn)
    local key
    pcall(function() key = pawn:GetFullName() end)
    if not key or probedPawn[key] then return end
    probedPawn[key] = true
    dumpAll(pawn, "pawn")
    local cm
    pcall(function() cm = pawn.CharacterMovement end)
    dumpAll(cm, "CharacterMovement")
    local comp = findObjProp(pawn, "health")
    if comp then dumpAll(comp.value, "health(" .. comp.name .. ")") else log("没有 health 组件属性") end
    local inv = findObjProp(pawn, "inventory")
    if inv then dumpAll(inv.value, "inventory(" .. inv.name .. ")") else log("没有 inventory 组件属性") end
    local wpn = findObjProp(pawn, "weapon")
    if wpn then dumpAll(wpn.value, "weapon(" .. wpn.name .. ")") else log("没有 weapon 组件属性") end
    local hud = FindFirstOf("HUD")
    if valid(hud) then dumpAll(hud, "HUD") else log("没有 HUD 对象") end
end

local function probePC(pc)
    if probedPC then return end
    probedPC = true
    dumpAll(pc, "PlayerController")
end

local TARGET_HP = 3000.0
local TARGET_WALK = 450.0

local function raiseMove(pawn)
    local cm
    pcall(function() cm = pawn.CharacterMovement end)
    if not valid(cm) then return end
    local before
    pcall(function() before = cm.MaxWalkSpeed end)
    pcall(function() cm.MaxWalkSpeed = TARGET_WALK end)
    if not pawn.__walkDone then
        pawn.__walkDone = true
        log("移速 MaxWalkSpeed: %s -> %s", tostring(before), tostring(TARGET_WALK))
    end
end
local tracked = {}

local function raiseCap(comp)
    pcall(function() comp.MaxResourceLimit = TARGET_HP end)
    pcall(function() comp.MaxResource = TARGET_HP end)
    pcall(function() comp.OriginalMaxResource = TARGET_HP end)
    pcall(function() comp.Resource = TARGET_HP end)
end

local function track(pawn, label)
    if not valid(pawn) then return end
    local key
    local ok = pcall(function() key = pawn:GetFullName() end)
    if not ok or not key or tracked[key] then return end
    local comp = findObjProp(pawn, "health")
    if not comp then log("%s 无 health 组件", label); return end
    raiseCap(comp.value)
    tracked[key] = { pawn = pawn, comp = comp.value }
    pcall(function()
        log("%s 血量应用后: Resource=%s MaxResource=%s MaxResourceLimit=%s", label,
            tostring(comp.value.Resource), tostring(comp.value.MaxResource), tostring(comp.value.MaxResourceLimit))
    end)
end

local function heal()
    for key, rec in pairs(tracked) do
        if not valid(rec.pawn) or not valid(rec.comp) then
            tracked[key] = nil
        else
            local cur, mx
            local ok = pcall(function() cur = rec.comp.Resource; mx = rec.comp.MaxResource end)
            if ok and type(cur) == "number" and type(mx) == "number" and cur < mx then
                local nv = math.min(mx, cur + mx * 0.05)
                pcall(function() rec.comp.Resource = nv end)
                rec.healCount = (rec.healCount or 0) + 1
                if rec.healCount <= 10 or rec.healCount % 20 == 0 then
                    log("回血日志 %s: %s -> %s", tostring(key):sub(-40), tostring(cur), tostring(nv))
                end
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
        if valid(pawn) then probePawn(pawn); track(pawn, "玩家") end
    end)
end)

local function tick()
    ExecuteWithDelay(1000, function()
        local ok, err = pcall(function()
            local pc = getPC()
            if valid(pc) then
                probePC(pc)
                local pawn = pc.Pawn
                if valid(pawn) then
                    probePawn(pawn)
                    raiseMove(pawn)
                    track(pawn, "玩家")
                end
            end
            heal()
            trackSwat()
        end)
        if not ok then log("循环异常: %s", tostring(err)) end
        tick()
    end)
end

log("脚本已加载 v4(全量探针)")
tick()
