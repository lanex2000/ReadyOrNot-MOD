-- RoNCombatTweaks v14 仅核心+纸娃娃同步 2026-12-15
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

-- 后坐力不再运行时乘系数:同一条 RECOIL_FACTORS 已静态烤进玩家武器 CDO
-- (pakchunk1610,字段名取自武器蓝图 CDO,无效名 RecoilMultiplierYaw 已弃用)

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
local probed = {}
local LIMBS = { "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
-- 生命组件:优先 pawn.CharacterHealth,取不到再按名字模糊找(历史上 findObjProp(pawn,"health") 能命中)
local function getHealthComp(pawn, hcomp)
    if valid(hcomp) then return hcomp end
    local ch
    pcall(function() ch = pawn.CharacterHealth end)
    if valid(ch) then return ch end
    local found = findObjProp(pawn, "health")
    if found then return found.value end
    return nil
end
-- 受伤标记在 ReadyOrNotPlayerState 上(usmap 实证):bHeadInjured/bTorsoInjured/b{Left,Right}{Arm,Leg}Injured
local INJURY_FLAGS = { "bHeadInjured", "bTorsoInjured", "bLeftArmInjured", "bRightArmInjured", "bLeftLegInjured", "bRightLegInjured" }
local function clearInjury(pawn, hcomp, label)
    local isPlayer = (label == "玩家")
    local ch = getHealthComp(pawn, hcomp)
    local ps = nil
    if isPlayer then
        pcall(function() ps = pawn.PlayerState end)
    end
    if not valid(ch) and not valid(ps) then
        local n0 = (injuryCount[label] or 0) + 1
        injuryCount[label] = n0
        if n0 == 1 or n0 % 120 == 0 then log("清伤 %s: 生命组件与 PlayerState 都取不到(第%d次)", label, n0) end
        return
    end
    local probe = not probed[label]
    if probe then
        probed[label] = true
        local ok1, ok2 = false, false
        if valid(ch) then
            pcall(function() ch:ResetAllLimbHealth(); ok1 = true end)
            pcall(function() ch:ResetAllLimbTickets(); ok2 = true end)
        end
        log("能力自测 %s: ResetAllLimbHealth=%s ResetAllLimbTickets=%s PlayerState=%s", label, tostring(ok1), tostring(ok2), tostring(valid(ps)))
    end
    local marks = {}
    if isPlayer and valid(ps) then
        for _, f in ipairs(INJURY_FLAGS) do
            local v = nil
            pcall(function() v = ps[f] end)
            if v == true then marks[#marks + 1] = f end
        end
    end
    local wounded, before = 0, {}
    if valid(ch) then
        for _, ln in ipairs(LIMBS) do
            pcall(function()
                local limb = ch[ln]
                if limb == nil then return end
                local mx = limb.MaxHealth
                if type(mx) ~= "number" or mx <= 0 then mx = limb.OriginalMaxHealth end
                if type(mx) ~= "number" or mx <= 0 then return end
                local cur = limb.Health
                if probe then log("探针 %s: %s Health=%s MaxHealth=%s Tickets=%s/%s", label, ln, tostring(cur), tostring(mx), tostring(limb.Tickets), tostring(limb.MaxTickets)) end
                local tk, mtk = limb.Tickets, limb.MaxTickets
                local lowHealth = type(cur) ~= "number" or cur < mx - 0.001
                local lowTickets = type(tk) == "number" and type(mtk) == "number" and tk < mtk
                if lowHealth or lowTickets then
                    wounded = wounded + 1
                    before[#before + 1] = string.format("%s %s/%.0f T%s/%s", ln, tostring(cur), mx, tostring(tk), tostring(mtk))
                end
            end)
        end
    end
    local speedLoss = 0
    pcall(function()
        local v = pawn.SpeedPercentLossPerLegInjury
        if type(v) == "number" and v > 0 then speedLoss = v; pawn.SpeedPercentLossPerLegInjury = 0 end
    end)
    if #marks == 0 and wounded == 0 and speedLoss == 0 then return end
    local cleared = {}
    if isPlayer and valid(ps) then
        for _, f in ipairs(marks) do
            pcall(function() ps[f] = false; cleared[#cleared + 1] = f end)
        end
    end
    if valid(ch) then
        pcall(function() ch:ResetAllLimbHealth(); cleared[#cleared + 1] = "limbHealth" end)
        pcall(function() ch:ResetAllLimbTickets(); cleared[#cleared + 1] = "limbTickets" end)
    end
    -- HealthStatus 枚举(纸娃娃颜色很可能读它):非 0 就复位成 0
    if valid(ch) then
        local st = nil
        pcall(function() st = ch.HealthStatus end)
        if type(st) == "number" and st ~= 0 then
            pcall(function() ch:SetHealthStatus(0); cleared[#cleared + 1] = "status0" end)
        end
        cleared[#cleared + 1] = "status=" .. tostring(st)
    end
    -- 控件侧刷新:仅玩家清伤时刷新 W_DamagePaperdoll,避免 SWAT 挨打串刷玩家纸娃娃
    if valid(ch) then
        if isPlayer then
            local all = nil
            pcall(function() all = FindAllOf("W_DamagePaperdoll_C") end)
            local nW = all and #all or 0
            cleared[#cleared + 1] = "widgets=" .. tostring(nW)
            if nW > 0 then
                for i = 1, nW do
                    local ok = false
                    pcall(function() all[i]:UpdateHealthBP(ch.Resource); ok = true end)
                    if ok then cleared[#cleared + 1] = "ui" .. i end
                end
            end
        end
        local okD = false
        pcall(function() ch.OnLimbFullHealth:Broadcast(0); okD = true end)
        cleared[#cleared + 1] = "delegate=" .. tostring(okD)
    end
    local after = {}
    if valid(ch) then
        for _, ln in ipairs(LIMBS) do
            pcall(function()
                local limb = ch[ln]
                if limb == nil then return end
                after[#after + 1] = string.format("%s=%s", ln, tostring(limb.Health))
            end)
        end
    end
    pcall(function() if pawn.CharacterMovement ~= nil then pawn.CharacterMovement.MaxWalkSpeed = TARGET_WALK end end)
    local n = (injuryCount[label] or 0) + 1
    injuryCount[label] = n
    if n <= 5 or n % 60 == 0 then
        log("清伤 %s: 标记%d(%s) 肢体%d(%s) 减速=%s 调用=%s 之后 %s", label, #marks, table.concat(marks, ","), wounded, table.concat(before, ","), tostring(speedLoss), table.concat(cleared, "+"), table.concat(after, ","))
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

local swatScanTick = 0
local function countTrackedSwat()
    local n = 0
    for _, rec in pairs(tracked) do
        if rec.label == "SWAT" and valid(rec.pawn) then n = n + 1 end
    end
    return n
end

local function trackSwat()
    swatScanTick = swatScanTick + 1
    -- 凑齐 4 名 SWAT 队友后降频为每 15 秒兜底补扫(兼容 SpawnSWAT 中途加人),避免每秒全图扫 99 嫌犯
    if countTrackedSwat() >= 4 and (swatScanTick % 15 ~= 0) then return end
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

local shieldDone = false

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(self, NewPawn)
    shieldDone = false
    tracked = {}
    probed = {}
    swatScanTick = 0
    local pc = self:get()
    ExecuteWithDelay(2000, function()
        if not valid(pc) then return end
        local pawn
        pcall(function() pawn = pc.Pawn end)
        if valid(pawn) then applyHealth(pawn, "玩家"); applyMove(pawn, "玩家") end
    end)
end)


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
log("脚本已加载 v14 控件版")
tick()