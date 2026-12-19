-- mods/RoNCombatTweaks/Scripts/core/safe_ue.lua
-- UE 5.3 / RE-UE4SS v4.0.0 安全底座：深度判活与数组快照
local M = {}
local DESTROYED_OBJECT_FLAGS = 0x00018000
local BAD_OBJECT_FLAGS = 0x00018030

-- UClass / Default__* 单例 CDO 不是世界实例,带 RF_ClassDefaultObject/Archetype 标志属正常
-- 只查 IsValid() 与销毁态,专门给 UClass 和 Default__* 单例 CDO 用
function M.isValidObject(obj)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    if not ok or not valid then return false end
    local okFlags, bad = pcall(function() return obj:HasAnyFlags(DESTROYED_OBJECT_FLAGS) end)
    if not okFlags or bad then return false end
    return true
end

function M.isAlive(obj)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    if not ok or not valid then return false end
    -- HasAnyFlags 所有 UObject 都有，单独 pcall 且 fail-closed
    local okFlags, bad = pcall(function() return obj:HasAnyFlags(BAD_OBJECT_FLAGS) end)
    if not okFlags or bad then return false end
    -- IsActorBeingDestroyed 只存在于 AActor；非 Actor 组件不查
    local okIsA, isActor = pcall(function() return obj:IsA("/Script/Engine.Actor") end)
    if not okIsA then return false end
    if isActor then
        local okDestroyed, destroyed = pcall(function() return obj:IsActorBeingDestroyed() end)
        if not okDestroyed or destroyed then return false end
    end
    return true
end

function M.fullName(obj)
    if not M.isAlive(obj) then return "" end
    local ok, name = pcall(function() return obj:GetFullName() end)
    if ok and type(name) == "string" then return name end
    return ""
end

function M.findAllAlive(className)
    local raw = nil
    local ok = pcall(function() raw = FindAllOf(className) end)
    if not ok or not raw then return {} end
    local out = {}
    for _, obj in pairs(raw) do
        if M.isAlive(obj) then out[#out + 1] = obj end
    end
    return out
end

function M.findFirstAlive(className)
    local list = M.findAllAlive(className)
    return list[1]
end

-- 把 TArray<UObject*> 先快照到普通 Lua 数组，再遍历/增删
function M.snapshotObjectArray(arr)
    local out = {}
    if arr == nil then return out end
    if type(arr) == "table" then
        for _, v in pairs(arr) do
            if M.isAlive(v) then out[#out + 1] = v end
        end
        return out
    end
    pcall(function()
        arr:ForEach(function(_, elem)
            local ok, v = pcall(function() return elem:get() end)
            if ok and M.isAlive(v) then out[#out + 1] = v end
        end)
    end)
    return out
end

function M.getHealthComponent(obj)
    if not M.isAlive(obj) then return nil end
    local h = nil
    pcall(function() h = obj.CharacterHealth end)
    if M.isAlive(h) then return h end
    return nil
end

function M.getInventoryComponent(obj)
    if not M.isAlive(obj) then return nil end
    local inv = nil
    pcall(function() inv = obj.InventoryComp end)
    if M.isAlive(inv) then return inv end
    pcall(function() inv = obj.InventoryComponent end)
    if M.isAlive(inv) then return inv end
    return nil
end

function M.getPlayerController()
    for _, pc in ipairs(M.findAllAlive("PlayerController")) do
        local ok, pawn = pcall(function() return pc.Pawn end)
        if ok and M.isAlive(pawn) then
            local ok2, isp = pcall(function() return pawn:IsPlayerControlled() end)
            if ok2 and isp then return pc, pawn end
        end
    end
    return nil, nil
end

function M.getCurrentWorldKey()
    local pc = M.getPlayerController()
    if not M.isAlive(pc) then
        -- ClientRestart 过渡期可能尚无存活 Pawn，退化到首个存活本地 PlayerController 取 World
        for _, cand in ipairs(M.findAllAlive("PlayerController")) do
            local okLoc, isLoc = pcall(function() return cand:IsLocalController() end)
            if okLoc and isLoc then pc = cand; break end
            if not M.isAlive(pc) then pc = cand end
        end
    end
    if not M.isAlive(pc) then return "" end
    local ok, world = pcall(function() return pc:GetWorld() end)
    if not ok or not M.isAlive(world) then return "" end
    return M.fullName(world)
end

function M.isMissionMap(pawn)
    local fn = M.fullName(pawn):lower()
    if fn == "" then return false end
    if fn:find("ron_station", 1, true) or fn:find("station_dlc", 1, true)
        or fn:find("lobby", 1, true) or fn:find("mainmenu", 1, true) then
        return false
    end
    return true
end
return M
