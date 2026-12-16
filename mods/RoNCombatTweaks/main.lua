-- RoNCombatTweaks v4.4 逻辑理顺:100% GameThread安全+警局大厅守卫+统一状态复位+收枪无主复核 2026-12-16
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
local BLOCK_HOSTAGE_TAKE = true      -- 禁止嫌犯劫持平民 + 处决人质概率归 0
local AUTO_COMPLETE_CIV_BOMB = true  -- 自动完成「解救全部平民」与「拆除炸弹」(不碰 VIP 与清光嫌犯)
local PLAYER_STUN_IMMUNE = true      -- 仅玩家自身免疫 40 米闪光/毒气/震撼/压制(SWAT 本身不吃负面)
local PROTECT_CIVILIANS = true       -- 平民免伤(防高溅射弹/流弹误杀平民导致队友反水)
local AUTO_COLLECT_WEAPONS = true    -- 每 15 秒自动收集已掉落武器(EvidenceState=Dropped)
local AUTO_ARREST_ENABLED = true     -- 每 15 秒自动捆绑(投降/晕厥嫌犯 + 活平民)并自动汇报死亡目标
local AUTO_SWEEP_INTERVAL = 15       -- 自动收枪/捆人/报死/护平民周期(秒)
local SWAT_SENSE_BOOST = true        -- 拉宽 SWAT 队友视野与听觉(治背身发呆)
local BAN_MELEE_SUSPECTS = true      -- 运行时 Ban 持刀嫌犯(缴械/清零近战刀伤害)
local AUTO_UNLOCK_DOORS = true       -- 开局自动解锁全图锁门(防止冲脸嫌犯被锁门卡死)
local RECOIL_RUNTIME_MULT = 0.5 * 0.5 -- 玩家武器运行时后坐力/散布倍率(按武器实例去重只乘一次; 1.0关闭)
local RUSH_MIN_DIST = 600.0          -- F8冲脸筛选最近距离(cm, 6米内已在贴脸的不重复调动)
local RUSH_STOP_RADIUS = 450.0       -- F8冲脸停步半径(cm, 冲到4.5米停步对枪不贴脸)
local CIV_BEHAVIOR_MODE = "surrender" -- 平民自动行为: "surrender"(自觉投降不起身) | "exit"(往出口跑) | "off"
local KEY_MERGE_MAGS    = Key.F5     -- 热键: 按弹种合并/恢复弹匣(如 AP 30x3 -> 90x1, 再按按余弹无损恢复)
local KEY_SUSPECT_RUSH  = Key.F8     -- 热键: 一键命令全图嫌犯直接冲脸(UH-60 占 F6/F7)
local KEY_SUSPECT_ECO   = Key.F9     -- 热键: 嫌犯 Eco 局(Ban 主武器只用手枪)
local KEY_SUSPECT_RIFLE = Key.F10    -- 热键: 嫌犯长枪局(步枪池随机发步枪)
local KEY_CIV_MODE      = Key.F11    -- 热键: 切换平民行为模式
local tracked = {}

local fnProbed = {}
local function probeFunctionsOnce(tag, obj, patterns)
    if fnProbed[tag] or not valid(obj) then return end
    fnProbed[tag] = true
    local hits, seen = {}, {}
    local cls
    pcall(function() cls = obj:GetClass() end)
    while valid(cls) do
        pcall(function()
            cls:ForEachFunction(function(fn)
                local name = fn:GetFName():ToString()
                local lo = name:lower()
                if not seen[name] then
                    for _, pat in ipairs(patterns) do
                        if lo:find(pat, 1, true) then
                            seen[name] = true
                            hits[#hits + 1] = name
                            break
                        end
                    end
                end
            end)
        end)
        pcall(function() cls = cls:GetSuperStruct() end)
    end
    log("函数探针[%s](%d): %s", tag, #hits, table.concat(hits, ", "))
end

-- 原生 UMG 屏幕状态提示 Toast(复用游戏已加载的中文字体, 3.5秒自动隐藏)
local toastWidget, toastText, toastSeq = nil, nil, 0

local function ensureToastWidget()
    if valid(toastWidget) and valid(toastText) then return true end
    local pc = getPC()
    if not valid(pc) then return false end
    local world = nil
    pcall(function() world = pc:GetWorld() end)
    if not valid(world) then return false end
    local ok, err = pcall(function()
        local wCls = StaticFindObject("/Script/UMG.UserWidget")
        local tCls = StaticFindObject("/Script/UMG.TextBlock")
        local wbl  = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        if not valid(wCls) or not valid(tCls) then error("UMG类未找到") end
        local w = nil
        if valid(wbl) then
            pcall(function() w = wbl:Create(world, wCls, pc) end)
        end
        if not valid(w) then
            w = StaticConstructObject(wCls, pc, FName("RoNTweakToastWidget"))
        end
        if not valid(w) then error("UserWidget创建失败") end
        local tree = nil
        pcall(function() tree = w.WidgetTree end)
        if not valid(tree) then
            local treeCls = StaticFindObject("/Script/UMG.WidgetTree")
            if valid(treeCls) then
                tree = StaticConstructObject(treeCls, w, FName("RoNTweakToastTree"))
                pcall(function() w.WidgetTree = tree end)
            end
        end
        if not valid(tree) then error("WidgetTree无效") end
        local tb = StaticConstructObject(tCls, tree, FName("RoNTweakToastText"))
        if not valid(tb) then error("TextBlock创建失败") end
        -- 复用游戏原生已加载 TextBlock 的 Font(自带简中字体)
        local sampleTb = FindFirstOf("TextBlock")
        if valid(sampleTb) then
            pcall(function()
                local sf = sampleTb.Font
                if sf and valid(sf.FontObject) then
                    tb.Font.FontObject = sf.FontObject
                    tb.Font.TypefaceFontName = sf.TypefaceFontName
                end
            end)
        end
        pcall(function() tb.Font.Size = 22 end)
        pcall(function() tb:SetColorAndOpacity({ SpecifiedColor = { R = 0.25, G = 0.98, B = 1.0, A = 1.0 }, ColorUseRule = 0 }) end)
        pcall(function() tb:SetShadowOffset({ X = 2.0, Y = 2.0 }) end)
        pcall(function() tb:SetShadowColorAndOpacity({ R = 0.0, G = 0.0, B = 0.0, A = 0.85 }) end)
        tree.RootWidget = tb
        w:AddToViewport(999)
        toastWidget = w
        toastText = tb
        log("屏幕提示控件 Toast 已创建")
    end)
    if not ok then log("屏幕提示控件创建失败: %s", tostring(err)) end
    return ok and valid(toastWidget) and valid(toastText)
end

local function showStatus(msg)
    local full = TAG .. " " .. msg
    log("%s", msg)
    toastSeq = toastSeq + 1
    local mySeq = toastSeq
    if ensureToastWidget() then
        pcall(function()
            toastText:SetText(FText("  " .. full))
            toastWidget:SetVisibility(4) -- HitTestInvisible(可见但不挡鼠标)
        end)
        ExecuteWithDelay(3500, function()
            ExecuteInGameThread(function()
                if toastSeq == mySeq and valid(toastWidget) then
                    pcall(function() toastWidget:SetVisibility(1) end) -- Collapsed
                end
            end)
        end)
    end
end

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

local swatSenseDone = {}
local function boostSwatSense(pawn)
    if not SWAT_SENSE_BOOST or not valid(pawn) then return end
    local ctrl
    pcall(function() ctrl = pawn.Controller end)
    if not valid(ctrl) then return end
    local perc, sc, hc
    pcall(function() perc = ctrl.AIPerceptionComponent end)
    pcall(function() sc = ctrl.SightConfig end)
    pcall(function() hc = ctrl.HearingConfig end)
    if not valid(sc) and not valid(hc) then return end
    -- 按 SightConfig / HearingConfig 对象自身去重(4 名 SWAT 共享模板对象, 防止连乘!)
    local sInfo, hInfo = "skip", "skip"
    if valid(sc) then
        local sk = ""
        pcall(function() sk = sc:GetFullName() end)
        if sk ~= "" and not swatSenseDone[sk] then
            swatSenseDone[sk] = true
            local oldR, oldL, oldA = 0, 0, 0
            pcall(function() oldR = sc.SightRadius or 0; oldL = sc.LoseSightRadius or 0; oldA = sc.PeripheralVisionAngleDegrees or 0 end)
            local newR = math.min(math.max(oldR * 1.35, 4500.0), 22000.0)
            local newL = math.min(math.max(oldL * 1.35, 5500.0), 26000.0)
            local newA = math.max(oldA, 120.0)
            pcall(function() sc.SightRadius = newR; sc.LoseSightRadius = newL; sc.PeripheralVisionAngleDegrees = newA end)
            if valid(perc) then pcall(function() perc:ConfigureSense(sc) end) end
            sInfo = string.format("R:%.0f->%.0f A:%.0f->%.0f", oldR, newR, oldA, newA)
        end
    end
    if valid(hc) then
        local hk = ""
        pcall(function() hk = hc:GetFullName() end)
        if hk ~= "" and not swatSenseDone[hk] then
            swatSenseDone[hk] = true
            local oldH = 0
            pcall(function() oldH = hc.HearingRange or 0 end)
            local newH = math.min(math.max(oldH * 1.35, 4000.0), 20000.0)
            pcall(function() hc.HearingRange = newH; hc.LoSHearingRange = math.min(math.max(newH, 4500.0), 22000.0) end)
            if valid(perc) then pcall(function() perc:ConfigureSense(hc) end) end
            hInfo = string.format("H:%.0f->%.0f", oldH, newH)
        end
    end
    if sInfo ~= "skip" or hInfo ~= "skip" then
        log("SWAT感知拉宽(去重): 视野(%s) 听觉(%s)", sInfo, hInfo)
    end
end

local function applyMove(pawn, label)
    local cm
    pcall(function() cm = pawn.CharacterMovement end)
    if not valid(cm) then return end
    local before
    pcall(function() before = cm.MaxWalkSpeed end)
    local ok = pcall(function() cm.MaxWalkSpeed = TARGET_WALK end)
    if label == "玩家" and PLAYER_STUN_IMMUNE then
        pcall(function() pawn.FearSuppressionScale = 0.0 end)
        pcall(function() pawn.GasDamageDecay = 999.0 end)
        pcall(function() pawn.StunMovementSpeedMultiplier = 1.0 end)
    elseif label == "SWAT" then
        boostSwatSense(pawn)
    end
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

local stunCleared = 0
local function clearPlayerStun(pawn)
    if not PLAYER_STUN_IMMUNE or not valid(pawn) then return end
    local stunned, aimLock, gasT, gasA = false, false, 0, 0
    pcall(function() stunned = (pawn.bRepStunned == true) end)
    pcall(function() aimLock = (pawn.bStunAimLocked == true) end)
    pcall(function() gasT = pawn.GasDamageTaken or 0 end)
    pcall(function() gasA = pawn.GasDamageAccumulated or 0 end)
    if not stunned and not aimLock and gasT <= 0.001 and gasA <= 0.001 then return end
    local fnHit = "none"
    for _, fn in ipairs({ "EndStun", "StopStun", "ClearStun", "ResetStun" }) do
        local ok = pcall(function() pawn[fn](pawn) end)
        if ok then fnHit = fn; break end
    end
    pcall(function() pawn.bRepStunned = false end)
    pcall(function() pawn.bStunAimLocked = false end)
    pcall(function() pawn.StunMovementSpeedMultiplier = 1.0 end)
    pcall(function() pawn.GasDamageTaken = 0.0 end)
    pcall(function() pawn.GasDamageAccumulated = 0.0 end)
    pcall(function() pawn.FearSuppressionScale = 0.0 end)
    pcall(function() pawn.BoneSuppressionAmount = 0.0 end)
    stunCleared = stunCleared + 1
    if stunCleared <= 5 or stunCleared % 30 == 0 then
        log("玩家免控 #%d: stunned=%s aimLock=%s gas=%.2f/%.2f fn=%s", stunCleared, tostring(stunned), tostring(aimLock), gasT, gasA, fnHit)
    end
end

local function heal()
    for key, rec in pairs(tracked) do
        if not valid(rec.pawn) or not valid(rec.comp) then
            tracked[key] = nil
        else
            stopBleed(rec.pawn, rec.label)
            clearInjury(rec.pawn, rec.comp, rec.label)
            if rec.label == "玩家" then clearPlayerStun(rec.pawn) end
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
local hostageBlocked = 0
local objHandled = {}
local objTick = 0

-- 禁止嫌犯劫持平民:拦截 TakeHostageActivity,松手时间归零并尝试终止活动
local function neutralizeHostageAct(act, src)
    if not BLOCK_HOSTAGE_TAKE or not valid(act) then return end
    local key = ""
    pcall(function() key = act:GetFullName() end)
    local tOk = false
    pcall(function() act.TimeToSurrenderHostage = 0.0; tOk = true end)
    local fnHit = "none"
    for _, fn in ipairs({ "AbortActivity", "FinishActivity", "EndActivity", "CancelActivity" }) do
        local ok = pcall(function() act[fn](act) end)
        if ok then fnHit = fn; break end
    end
    hostageBlocked = hostageBlocked + 1
    if hostageBlocked <= 10 or hostageBlocked % 30 == 0 then
        log("禁劫持(%s) #%d: %s TimeToSurrender=0(%s) fn=%s", src, hostageBlocked, key, tostring(tOk), fnHit)
    end
end

-- 处决人质概率归 0:把 KillHostageChanceAnimNotify 上的浮点概率字段全部清零
local killNotifyZeroed = {}
local function zeroKillHostageNotify(obj, src)
    if not BLOCK_HOSTAGE_TAKE or not valid(obj) then return end
    local key = ""
    pcall(function() key = obj:GetFullName() end)
    if key == "" or killNotifyZeroed[key] then return end
    killNotifyZeroed[key] = true
    local hit = {}
    eachProperty(obj, function(prop)
        if prop:IsA(PropertyTypes.FloatProperty) or prop:IsA(PropertyTypes.DoubleProperty) then
            local name = prop:GetFName():ToString()
            local ok, old = pcall(function() return obj[name] end)
            if ok and type(old) == "number" and old ~= 0 then
                pcall(function() obj[name] = 0.0 end)
                hit[#hit + 1] = string.format("%s:%s->0", name, tostring(old))
            end
        end
    end)
    if #hit > 0 then
        log("禁处决(%s): %s [%s]", src, key, table.concat(hit, ","))
    end
end

if BLOCK_HOSTAGE_TAKE then
    pcall(function()
        NotifyOnNewObject("/Script/ReadyOrNot.TakeHostageActivity", function(act)
            ExecuteInGameThread(function() neutralizeHostageAct(act, "hook") end)
        end)
    end)
    pcall(function()
        NotifyOnNewObject("/Script/ReadyOrNot.KillHostageChanceAnimNotify", function(obj)
            ExecuteInGameThread(function() zeroKillHostageNotify(obj, "hook") end)
        end)
    end)
end

local function sweepHostageActs()
    if not BLOCK_HOSTAGE_TAKE then return end
    local list
    local ok = pcall(function() list = FindAllOf("TakeHostageActivity") end)
    if ok and list then
        for _, act in pairs(list) do
            if valid(act) then
                local t = nil
                pcall(function() t = act.TimeToSurrenderHostage end)
                if type(t) ~= "number" or t > 0.01 then
                    neutralizeHostageAct(act, "sweep")
                end
            end
        end
    end
    local nlist
    local ok2 = pcall(function() nlist = FindAllOf("KillHostageChanceAnimNotify") end)
    if ok2 and nlist then
        for _, nobj in pairs(nlist) do
            zeroKillHostageNotify(nobj, "sweep")
        end
    end
end

-- 自动完成「解救全部平民」与「拆除炸弹」目标(不碰 BringOrderToChaos 与 RescueCivilianByTag)
local AUTO_OBJ_CLASSES = { "RescueAllOfTheCivilians", "DefuseBombThreats" }
local function autoCompleteObjectives()
    if not AUTO_COMPLETE_CIV_BOMB then return end
    objTick = objTick + 1
    -- 开局前 4 秒等关卡目标初始化完,之后每 5 秒检查一次
    if objTick < 5 or (objTick % 5 ~= 0) then return end
    for _, clsName in ipairs(AUTO_OBJ_CLASSES) do
        local list
        local ok = pcall(function() list = FindAllOf(clsName) end)
        if ok and list then
            for _, obj in pairs(list) do
                if valid(obj) then
                    local key = ""
                    pcall(function() key = obj:GetFullName() end)
                    if key ~= "" and not objHandled[key] then
                        local st = nil
                        pcall(function() st = obj.ObjectiveStatus end)
                        if st == 0 then
                            local fnHit = "none"
                            for _, fn in ipairs({ "CompleteObjective", "MarkObjectiveComplete", "ForceComplete" }) do
                                local okf = pcall(function() obj[fn](obj) end)
                                if okf then fnHit = fn; break end
                            end
                            local setOk = pcall(function() obj.ObjectiveStatus = 1 end)
                            local bcOk = pcall(function() obj.OnObjectiveUpdated:Broadcast() end)
                            local stAfter = nil
                            pcall(function() stAfter = obj.ObjectiveStatus end)
                            objHandled[key] = true
                            log("自动完成目标 %s: %s -> %s (fn=%s set=%s bc=%s)", clsName, tostring(st), tostring(stAfter), fnHit, tostring(setOk), tostring(bcOk))
                        elseif st == 1 then
                            objHandled[key] = true
                        end
                    end
                end
            end
        end
    end
end

local qolTick = 0
local protectedCivs = {}
local collectedEvid = {}
local arrestedChars = {}
local magMerged = {}
local recoilTuned = {}
local meleeHandled = {}
local doorsUnlocked = false
local autoRushActive = false
local autoRushGen = 0
local rushedCtrls = {}
local rushKeepAliveTick = 0
local banMeleeSuspects, applyCivilianBehavior, tunePlayerRecoil, runNextRushWave, keepAliveRushTick, unlockAllDoors

local function getPlayerPawn()
    local pc = getPC()
    if not valid(pc) then return nil end
    local pawn
    pcall(function() pawn = pc.Pawn end)
    return valid(pawn) and pawn or nil
end

local function isMissionMap(pawn)
    if not valid(pawn) then return false end
    local fn = ""
    pcall(function() fn = pawn:GetFullName():lower() end)
    if fn == "" then return false end
    if fn:find("ron_station", 1, true) or fn:find("station_dlc", 1, true) or fn:find("lobby", 1, true) or fn:find("mainmenu", 1, true) then
        return false
    end
    return true
end

-- 平民免伤保护(防高溅射弹/流弹误杀平民引发队友反水)
local function protectCivilians()
    if not PROTECT_CIVILIANS then return end
    local list
    local ok = pcall(function() list = FindAllOf("CivilianCharacter") end)
    if not ok or not list then return end
    local n = 0
    for _, civ in pairs(list) do
        if valid(civ) then
            local key = ""
            pcall(function() key = civ:GetFullName() end)
            if key ~= "" and not protectedCivs[key] then
                local ok1 = pcall(function() civ:SetCanBeDamaged(false) end)
                local ok2 = pcall(function() civ.bCanBeDamaged = false end)
                if ok1 or ok2 then
                    protectedCivs[key] = true
                    n = n + 1
                end
            end
        end
    end
    if n > 0 then log("平民免伤保护: 新增 %d 名平民", n) end
end

-- 每 15 秒自动收集真正可收集的掉落武器(优先用原生 CanBeCollected() + IsEvidenceCollected() 过滤)
local function autoCollectWeapons(playerPawn)
    if not AUTO_COLLECT_WEAPONS or not valid(playerPawn) then return end
    local list
    local ok = pcall(function() list = FindAllOf("EvidenceComponent") end)
    if not ok or not list then return end
    local cnt = 0
    for _, ec in pairs(list) do
        if valid(ec) then
            local key = ""
            pcall(function() key = ec:GetFullName() end)
            if key ~= "" and not collectedEvid[key] then
                local already = false
                pcall(function() already = (ec:IsEvidenceCollected() == true) or (ec.bEvidenceExtracted == true) end)
                if already then
                    collectedEvid[key] = true
                else
                    local canCol = false
                    pcall(function() canCol = (ec:CanBeCollected() == true) end)
                    local st = nil
                    pcall(function() st = ec.EvidenceState end)
                    if canCol or st == 3 then
                        local ownerActor = nil
                        pcall(function() ownerActor = ec:GetOwner() end)
                        local fnHit = "none"
                        if valid(ownerActor) then
                            for _, fn in ipairs({ "Server_CollectEvidence", "CollectEvidence", "Server_CollectEvidenceActor", "CollectEvidenceActor" }) do
                                if pcall(function() playerPawn[fn](playerPawn, ownerActor) end) then fnHit = "player:" .. fn; break end
                            end
                            if fnHit == "none" then
                                for _, fn in ipairs({ "CollectEvidence", "Server_CollectEvidence", "OnEvidenceCollected", "PackageEvidence" }) do
                                    if pcall(function() ownerActor[fn](ownerActor, playerPawn) end) then fnHit = "owner:" .. fn; break end
                                end
                            end
                        end
                        pcall(function() ec.EvidenceState = 1 end)
                        pcall(function() ec.bEvidenceExtracted = true end)
                        pcall(function() ec.bIsBeingCollected = false end)
                        pcall(function() ec.bMarkAsEvidenceWhenNoOwner = false end)
                        pcall(function() ec:OnRep_EvidenceState() end)
                        pcall(function() ec.OnEvidenceCollected:Broadcast(ownerActor, playerPawn) end)
                        -- 禁用交互提示; 仅对无主掉落武器销毁防 SWAT 复捡(不删任务场景证物或手持武器)
                        pcall(function()
                            local ic = ec.EvidenceInteractableComponent
                            if valid(ic) then
                                ic.bEnabled = false
                                ic.bShowActionPromptInWorld = false
                            end
                        end)
                        if fnHit == "none" and valid(ownerActor) then
                            local heldBy = nil
                            pcall(function() heldBy = ownerActor:GetOwner() end)
                            local ocn = ""
                            pcall(function() ocn = ownerActor:GetClass():GetFullName():lower() end)
                            local isDroppedWeapon = (not valid(heldBy)) and (ocn:find("primary_", 1, true) or ocn:find("secondary_", 1, true) or ocn:find("bp_pis_", 1, true) or ocn:find("bp_rif_", 1, true) or ocn:find("bp_smg_", 1, true))
                            if isDroppedWeapon then
                                pcall(function() ownerActor:K2_DestroyActor() end)
                            else
                                pcall(function() ownerActor:SetActorHiddenInGame(true) end)
                                pcall(function() ownerActor:SetActorEnableCollision(false) end)
                            end
                        end
                        collectedEvid[key] = true
                        cnt = cnt + 1
                        if cnt <= 3 then log("自动收枪: %s (st=%s can=%s fn=%s)", key, tostring(st), tostring(canCol), fnHit) end
                    end
                end
            end
        end
    end
    if cnt > 3 then log("自动收枪: 本轮共收 %d 件掉落武器", cnt) end
end

-- 判断角色四态并安全自动捆绑:断肢/死亡走原生汇报不捆绑;嫌犯(仅投降/晕厥倒地),平民(正常/投降/晕厥倒地)
local function tryAutoArrestOne(ch, playerPawn, isCiv)
    local key = ""
    pcall(function() key = ch:GetFullName() end)
    if key == "" or arrestedChars[key] then return false end
    -- 已捆绑跳过
    local already = false
    pcall(function() if ch:IsArrested() then already = true end end)
    pcall(function() if valid(ch.ArrestedBy) then already = true end end)
    if already then arrestedChars[key] = true; return false end
    -- 断肢或死亡:用原生 IsArrestCapable / CanArrestRagdoll / IsDeadNotUnconscious 精准分流
    local incap, dead, unarrestable = false, false, false
    pcall(function() if ch:IsIncapacitated() then incap = true end end)
    pcall(function() if valid(ch.IncapacitatedBy) then incap = true end end)
    pcall(function() if ch:IsDeadNotUnconscious() then dead = true end end)
    pcall(function() if ch:IsArrestCapable() == false then unarrestable = true end end)
    if not dead and not incap then
        pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
    end
    -- 死亡 / 断肢 / 晕厥倒地(布娃娃): 统一走安全 TOC 汇报, 不对布娃娃裸调 ArrestComplete(nil)防物理线程崩
    if dead or unarrestable or incap then
        local rep = false
        pcall(function() rep = (ch:HasBeenReported() == true) or (ch.bHasBeenReported == true) end)
        if rep then arrestedChars[key] = true; return false end
        local rfn = "none"
        local rAttempts = {
            { "player:Server_ReportTarget", function() playerPawn:Server_ReportTarget(ch) end },
            { "player:Server_ReportToTOC", function() playerPawn:Server_ReportToTOC(ch) end },
            { "ch:Server_ReportToTOC", function() ch:Server_ReportToTOC(playerPawn) end },
            { "ch:Multicast_OnTargetReported", function() ch:Multicast_OnTargetReported() end },
        }
        for _, a in ipairs(rAttempts) do
            if pcall(a[2]) then rfn = a[1]; break end
        end
        pcall(function() ch.bHasBeenReported = true end)
        pcall(function() ch.PendingAutoReport = false end)
        pcall(function() ch:OnRep_HasBeenReported() end)
        arrestedChars[key] = true
        log("自动汇报%s(%s): %s fn=%s", incap and "晕厥" or (unarrestable and "断肢/不可捆" or "死亡"), isCiv and "平民" or "嫌犯", key, rfn)
        return true
    end
    -- 仅对站/跪姿已投降嫌犯或正常/投降平民调用捆绑; 正常交战嫌犯绝不碰
    local surrendered = false
    pcall(function() surrendered = (ch.bSurrendered == true) or (ch.bSurrenderComplete == true) end)
    pcall(function() if ch:IsSurrendered() then surrendered = true end end)
    if not isCiv and not surrendered then return false end

    local fnHit = "none"
    local attempts = {
        { "ArrestComplete", function() ch:ArrestComplete(playerPawn, nil) end },
        { "Server_ArrestComplete", function() ch:Server_ArrestComplete(playerPawn, nil) end },
        { "Arrest", function() ch:Arrest(playerPawn) end },
        { "Server_Arrest", function() ch:Server_Arrest(playerPawn) end },
    }
    for _, a in ipairs(attempts) do
        local ok = pcall(a[2])
        if ok then fnHit = a[1]; break end
    end
    if fnHit ~= "none" then
        arrestedChars[key] = true
        log("自动捆绑(%s): %s state=%s fn=%s", isCiv and "平民" or "嫌犯", key, incap and "晕厥" or (surrendered and "投降" or "正常"), fnHit)
        return true
    end
    return false
end

local function autoArrestTick(playerPawn)
    if not AUTO_ARREST_ENABLED or not valid(playerPawn) then return end
    local budget = 4 -- 每 15 秒轮次最多处理 4 人, 防止单毫秒并发过多布娃娃捆绑压崩引擎
    for _, spec in ipairs({ { "SuspectCharacter", false }, { "CivilianCharacter", true } }) do
        if budget <= 0 then break end
        local list
        local ok = pcall(function() list = FindAllOf(spec[1]) end)
        if ok and list then
            for _, ch in pairs(list) do
                if budget <= 0 then break end
                if valid(ch) and tryAutoArrestOne(ch, playerPawn, spec[2]) then
                    budget = budget - 1
                end
            end
        end
    end
end

local function resetMissionState()
    shieldDone = false
    tracked = {}
    probed = {}
    bleedCount = {}
    injuryCount = {}
    stunCleared = 0
    hostageBlocked = 0
    swatScanTick = 0
    objHandled = {}
    objTick = 0
    killNotifyZeroed = {}
    qolTick = 0
    protectedCivs = {}
    collectedEvid = {}
    arrestedChars = {}
    swatSenseDone = {}
    magMerged = {}
    recoilTuned = {}
    meleeHandled = {}
    doorsUnlocked = false
    if valid(toastWidget) then pcall(function() toastWidget:RemoveFromParent() end) end
    toastWidget = nil
    toastText = nil
    autoRushActive = false
    autoRushGen = autoRushGen + 1
    rushedCtrls = {}
    rushKeepAliveTick = 0
end

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(self, NewPawn)
    resetMissionState()
    local pc = self:get()
    ExecuteWithDelay(2000, function()
        ExecuteInGameThread(function()
            if not valid(pc) then return end
            local pawn
            pcall(function() pawn = pc.Pawn end)
            if valid(pawn) then applyHealth(pawn, "玩家"); applyMove(pawn, "玩家") end
        end)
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
        ExecuteInGameThread(function()
            local ok, err = pcall(function()
                local pc = getPC()
                local playerPawn = nil
                if valid(pc) then
                    pcall(function() playerPawn = pc.Pawn end)
                    if valid(playerPawn) then
                        local key = ""
                        pcall(function() key = playerPawn:GetFullName() end)
                        if key ~= "" and not tracked[key] then applyHealth(playerPawn, "玩家"); applyMove(playerPawn, "玩家") end
                    end
                end
                heal()
                tuneShield()
                local inMission = isMissionMap(playerPawn)
                if swatScanTick % 2 == 0 then
                    if RECOIL_RUNTIME_MULT > 0 and RECOIL_RUNTIME_MULT < 1.0 then tunePlayerRecoil() end
                    if inMission then
                        sweepHostageActs()
                        if AUTO_UNLOCK_DOORS and not doorsUnlocked and swatScanTick >= 4 then unlockAllDoors() end
                    end
                end
                if inMission then
                    trackSwat()
                    if autoRushActive then
                        rushKeepAliveTick = rushKeepAliveTick + 1
                        if rushKeepAliveTick % 2 == 0 then keepAliveRushTick() end
                    end
                    autoCompleteObjectives()
                    qolTick = qolTick + 1
                    if qolTick % AUTO_SWEEP_INTERVAL == 0 then
                        protectCivilians()
                        if BAN_MELEE_SUSPECTS then banMeleeSuspects() end
                        if CIV_BEHAVIOR_MODE ~= "off" then applyCivilianBehavior() end
                        if valid(playerPawn) then
                            autoCollectWeapons(playerPawn)
                            autoArrestTick(playerPawn)
                        end
                    end
                else
                    swatScanTick = swatScanTick + 1
                end
            end)
            if not ok then log("循环异常: %s", tostring(err)) end
        end)
        tick()
    end)
end

local function eachArray(arr, fn)
    if arr == nil then return end
    if type(arr) == "table" then
        for i, v in pairs(arr) do fn(v, i) end
    else
        pcall(function()
            arr:ForEach(function(idx, elem)
                local v = nil
                pcall(function() v = elem:get() end)
                fn(v, idx)
            end)
        end)
    end
end

local function getInvComp(ch)
    if not valid(ch) then return nil end
    local inv
    pcall(function() inv = ch.InventoryComp end)
    if valid(inv) then return inv end
    local found = findObjProp(ch, "inventory")
    if found then return found.value end
    return nil
end

unlockAllDoors = function()
    local list
    local ok = pcall(function() list = FindAllOf("Door") end)
    if not ok or not list then return end
    local cnt = 0
    for _, d in pairs(list) do
        if valid(d) then
            local lk, al = false, false
            pcall(function() lk = (d.bLocked == true); al = (d.bAlwaysLocked == true) end)
            if lk or al then
                pcall(function() d:UnlockDoor() end)
                pcall(function() d:Unlock() end)
                pcall(function() d.bLocked = false; d.bAlwaysLocked = false; d.LockedChance = 0.0 end)
                cnt = cnt + 1
            end
        end
    end
    doorsUnlocked = true
    if cnt > 0 then log("自动解锁门: 已解锁 %d 扇锁门", cnt) end
end

local RECOIL_FIELDS = {
    "RecoilFireStrength", "RecoilFireStrengthFirst", "RecoilAngleStrength",
    "RecoilRandomness", "FirstShotRecoil", "ADSRecoilMultiplier",
    "RecoilFireADSModifier", "RecoilMultiplierPitch",
    "FirstShotSpread", "ADSSpreadMultiplier", "VelocitySpreadMultiplier",
}

tunePlayerRecoil = function()
    local pp = getPlayerPawn()
    if not valid(pp) then return end
    local inv = getInvComp(pp)
    if not valid(inv) then return end
    local items
    pcall(function() items = inv.InventoryItems end)
    if not items then return end
    eachArray(items, function(item)
        if valid(item) then
            local wKey = ""
            pcall(function() wKey = item:GetFullName() end)
            if wKey ~= "" and not recoilTuned[wKey] then
                local hit = 0
                for _, f in ipairs(RECOIL_FIELDS) do
                    local ok, val = pcall(function() return item[f] end)
                    if ok and type(val) == "number" and val ~= 0 then
                        if pcall(function() item[f] = val * RECOIL_RUNTIME_MULT end) then hit = hit + 1 end
                    end
                end
                recoilTuned[wKey] = true
                if hit > 0 then
                    log("后坐力压制(x%.2f): %s 命中 %d 项", RECOIL_RUNTIME_MULT, wKey, hit)
                end
            end
        end
    end)
end

-- 运行时 Ban 持刀嫌犯:清零近战刀伤害并移除/丢弃嫌犯身上的 MeleeWeapon
banMeleeSuspects = function()
    local list
    local ok = pcall(function() list = FindAllOf("SuspectCharacter") end)
    if not ok or not list then return end
    local cnt = 0
    for _, ch in pairs(list) do
        if valid(ch) then
            local inv = getInvComp(ch)
            if valid(inv) then
                local items
                pcall(function() items = inv.InventoryItems end)
                if items then
                    eachArray(items, function(item)
                        if valid(item) then
                            local cn = ""
                            pcall(function() cn = item:GetClass():GetFullName():lower() end)
                            if cn:find("melee", 1, true) or cn:find("knife", 1, true) or cn:find("machete", 1, true) then
                                local ik = ""
                                pcall(function() ik = item:GetFullName() end)
                                if ik ~= "" and not meleeHandled[ik] then
                                    meleeHandled[ik] = true
                                    pcall(function() item.MeleeDamage = 0.0; item.bApplyBleed = false end)
                                    local rmOk = pcall(function() inv:RemoveItemFromInventory(item) end)
                                    if not rmOk then pcall(function() item:K2_DestroyActor() end) end
                                    cnt = cnt + 1
                                end
                            end
                        end
                    end)
                end
            end
        end
    end
    if cnt > 0 then log("禁持刀嫌犯: 已缴械/销毁 %d 件近战武器", cnt) end
end

-- 平民行为维持: "surrender"(自觉投降且持续锁住不起身) | "exit"(往出口/玩家出生点跑)
applyCivilianBehavior = function()
    if CIV_BEHAVIOR_MODE == "off" then return end
    local list
    local ok = pcall(function() list = FindAllOf("CivilianCharacter") end)
    if not ok or not list then return end
    local n = 0
    for _, civ in pairs(list) do
        if valid(civ) then
            local dead, arr = false, false
            pcall(function() if civ:IsDeadOrUnconscious() then dead = true end end)
            pcall(function() if civ:IsArrested() or valid(civ.ArrestedBy) then arr = true end end)
            if not dead and not arr then
                if CIV_BEHAVIOR_MODE == "surrender" then
                    pcall(function()
                        local c = civ.Controller
                        if valid(c) and valid(c.MoraleComponent) then c.MoraleComponent.Resource = 0.0 end
                    end)
                    local sur = false
                    pcall(function() sur = (civ.bSurrendered == true) end)
                    if not sur then
                        for _, fn in ipairs({ "Surrender", "ForceSurrender", "Server_Surrender" }) do
                            if pcall(function() civ[fn](civ) end) then break end
                        end
                        pcall(function() civ.bSurrendered = true end)
                        n = n + 1
                    end
                elseif CIV_BEHAVIOR_MODE == "exit" then
                    pcall(function()
                        local c = civ.Controller
                        if valid(c) then
                            for _, fn in ipairs({ "MoveToExit", "RunToExit", "StartMoveToExit" }) do
                                if pcall(function() c[fn](c) end) then n = n + 1; break end
                            end
                        end
                    end)
                end
            end
        end
    end
    if n > 0 then log("平民行为(%s): 生效 %d 名平民", CIV_BEHAVIOR_MODE, n) end
end

local function safeMoveToPlayer(c, pp)
    if not valid(c) or not valid(pp) then return false end
    local pawn, pfc = nil, nil
    pcall(function() pawn = c.Pawn; pfc = c.PathFollowingComponent end)
    if not valid(pawn) or not valid(pfc) then return false end
    local dead = false
    pcall(function() if pawn:IsDeadOrUnconscious() then dead = true end end)
    if dead then return false end
    local navFilter = nil
    pcall(function() navFilter = StaticFindObject("/Script/NavigationSystem.NavigationQueryFilter") end)
    pcall(function() c.LastSensedActor = pp; c.LastSensedCharacter = pp end)
    pcall(function() c:SetFocus(pp) end)
    local okM = pcall(function() c:MoveToActor(pp, RUSH_STOP_RADIUS, true, true, true, navFilter, true) end)
    return okM
end

-- F8: 按动态冷却(人数/2秒)连续自动拉 1-5 人, 全图存活嫌犯拉完后持续续推
runNextRushWave = function(gen)
    if not autoRushActive or gen ~= autoRushGen then return end
    local pp = getPlayerPawn()
    if not valid(pp) then autoRushActive = false; showStatus("F8 自动拉人停止: 未找到玩家"); return end
    local ploc = nil
    pcall(function() ploc = pp:K2_GetActorLocation() end)
    if not ploc then autoRushActive = false; return end
    local list
    local ok = pcall(function() list = FindAllOf("SuspectCharacter") end)
    if not ok or not list then autoRushActive = false; showStatus("F8 自动拉人结束: 未找到嫌犯"); return end
    local cands = {}
    for _, ch in pairs(list) do
        if valid(ch) then
            local dead, arr, sur = false, false, false
            pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
            pcall(function() if ch:IsArrested() or valid(ch.ArrestedBy) then arr = true end end)
            pcall(function() sur = (ch.bSurrendered == true) end)
            if not dead and not arr and not sur then
                local ctrl, sloc = nil, nil
                pcall(function() ctrl = ch.Controller; sloc = ch:K2_GetActorLocation() end)
                if valid(ctrl) and sloc then
                    local ck = ""
                    pcall(function() ck = ctrl:GetFullName() end)
                    if ck ~= "" and not rushedCtrls[ck] then
                        local dx, dy, dz = sloc.X - ploc.X, sloc.Y - ploc.Y, sloc.Z - ploc.Z
                        local d2 = dx*dx + dy*dy + dz*dz
                        if d2 >= (RUSH_MIN_DIST * RUSH_MIN_DIST) then
                            cands[#cands + 1] = { ctrl = ctrl, key = ck, dist2 = d2 }
                        end
                    end
                end
            end
        end
    end
    if #cands == 0 then
        autoRushActive = false
        showStatus("F8 自动拉人完成: 全部嫌犯已调动完毕")
        return
    end
    table.sort(cands, function(a, b) return a.dist2 < b.dist2 end)
    local total = math.min(#cands, math.random(1, 5))
    local cd = (total * 1.0) / 2.0
    -- 发射原生声学刺激, 把附近嫌犯的 GOAP 状态拉进警觉/接敌
    pcall(function()
        local hear = StaticFindObject("/Script/AIModule.Default__AISense_Hearing")
        local w = pp:GetWorld()
        if valid(hear) and valid(w) then
            hear:ReportNoiseEvent(w, ploc, 1.0, pp, 8000.0, FName("Gunshot"))
        end
    end)
    for i = 1, total do
        local c = cands[i].ctrl
        rushedCtrls[cands[i].key] = true
        safeMoveToPlayer(c, pp)
    end
    local left = #cands - total
    if left <= 0 then
        showStatus(string.format("F8 自动拉人: 全图已纳入推进(最后%d人), 持续续推中(再按F8停止)", total))
    else
        showStatus(string.format("F8 自动拉人: 调动 %d 人, 剩余 %d 人 (%.1fs后下一波)", total, left, cd))
        ExecuteWithDelay(math.floor(cd * 1000), function()
            ExecuteInGameThread(function() runNextRushWave(gen) end)
        end)
    end
end

-- 每 3 秒对已入队但半路停在 4.5m 外的最近最多 5 名存活嫌犯补发 MoveToActor, 直到全清或按 F8 关闭
keepAliveRushTick = function()
    if not autoRushActive then return end
    local pp = getPlayerPawn()
    if not valid(pp) then return end
    local ploc = nil
    pcall(function() ploc = pp:K2_GetActorLocation() end)
    if not ploc then return end
    local list
    local ok = pcall(function() list = FindAllOf("SuspectCharacter") end)
    if not ok or not list then return end
    local alive = {}
    for _, ch in pairs(list) do
        if valid(ch) then
            local dead, arr, sur = false, false, false
            pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
            pcall(function() if ch:IsArrested() or valid(ch.ArrestedBy) then arr = true end end)
            pcall(function() sur = (ch.bSurrendered == true) end)
            if not dead and not arr and not sur then
                local ctrl, sloc = nil, nil
                pcall(function() ctrl = ch.Controller; sloc = ch:K2_GetActorLocation() end)
                if valid(ctrl) and sloc then
                    local ck = ""
                    pcall(function() ck = ctrl:GetFullName() end)
                    if ck ~= "" and rushedCtrls[ck] then
                        local dx, dy, dz = sloc.X - ploc.X, sloc.Y - ploc.Y, sloc.Z - ploc.Z
                        local d2 = dx*dx + dy*dy + dz*dz
                        if d2 > (RUSH_STOP_RADIUS * RUSH_STOP_RADIUS) then
                            alive[#alive + 1] = { ctrl = ctrl, dist2 = d2 }
                        end
                    end
                end
            end
        end
    end
    if #alive == 0 then
        autoRushActive = false
        showStatus("F8 自动拉人完成: 场上已无存活嫌犯")
        return
    end
    table.sort(alive, function(a, b) return a.dist2 < b.dist2 end)
    local n = math.min(#alive, 6)
    for i = 1, n do
        safeMoveToPlayer(alive[i].ctrl, pp)
    end
end

-- F9: 嫌犯 Eco 局(Ban 主武器,逼切手枪)
local function commandSuspectsEco()
    local list
    local ok = pcall(function() list = FindAllOf("SuspectCharacter") end)
    if not ok or not list then showStatus("F9 Eco 局: 未找到嫌犯"); return end
    local disarmed, switched = 0, 0
    for _, ch in pairs(list) do
        if valid(ch) then
            local dead, arr = false, false
            pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
            pcall(function() if ch:IsArrested() or valid(ch.ArrestedBy) then arr = true end end)
            if not dead and not arr then
                local inv = getInvComp(ch)
                if valid(inv) then
                    local items
                    pcall(function() items = inv.InventoryItems end)
                    local pistol = nil
                    local primaries = {}
                    if items then
                        eachArray(items, function(item)
                            if valid(item) then
                                local cn = ""
                                pcall(function() cn = item:GetClass():GetFullName():lower() end)
                                if cn:find("secondary", 1, true) or cn:find("pistol", 1, true) or cn:find("revolver", 1, true) or cn:find("bp_pis_", 1, true) then
                                    pistol = item
                                elseif cn:find("primary", 1, true) or cn:find("rifle", 1, true) or cn:find("shotgun", 1, true) or cn:find("smg", 1, true) or cn:find("lmg", 1, true) or cn:find("ak", 1, true) or cn:find("m4", 1, true) then
                                    primaries[#primaries + 1] = item
                                end
                            end
                        end)
                    end
                    for _, pri in ipairs(primaries) do
                        local okDrop = pcall(function() inv:RemoveItemFromInventory(pri) end)
                        if not okDrop then pcall(function() pri:K2_DestroyActor() end) end
                        disarmed = disarmed + 1
                    end
                    if valid(pistol) then
                        local okEq = pcall(function() inv:EquipItem(pistol) end)
                        if not okEq then pcall(function() ch:EquipItem(pistol) end) end
                        switched = switched + 1
                    end
                end
            end
        end
    end
    showStatus(string.format("F9 嫌犯 Eco 局: 缴主武器 %d 把, 切手枪 %d 人", disarmed, switched))
end

-- F10: 嫌犯长枪局(从步枪池随机给全体存活嫌犯发步枪)
local RIFLE_POOL_PATHS = {
    "/Game/Blueprints/Items/WeaponsRevised/Primary_AK102.Primary_AK102_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_AK103.Primary_AK103_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_M4A1.Primary_M4A1_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_MK18.Primary_MK18_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_HK416.Primary_HK416_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_G36C.Primary_G36C_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_FAL.Primary_FAL_C",
    "/Game/Blueprints/Items/WeaponsRevised/Primary_SCARL_v2.Primary_SCARL_v2_C",
}

local function resolveLoadedRifleClasses()
    local classes = {}
    for _, p in ipairs(RIFLE_POOL_PATHS) do
        local cls = nil
        pcall(function() cls = StaticFindObject(p) end)
        if not valid(cls) then
            pcall(function() cls = LoadAsset(p:gsub("%.[^%.]+$", "")) end)
            if not valid(cls) then pcall(function() cls = StaticFindObject(p) end) end
        end
        if valid(cls) then classes[#classes + 1] = cls end
    end
    -- 兜底: 若静态路径未预加载, 收集场上已存在的步枪蓝图类
    if #classes == 0 then
        local seen = {}
        local wlist = nil
        pcall(function() wlist = FindAllOf("BaseWeapon") end)
        if wlist then
            for _, w in pairs(wlist) do
                if valid(w) then
                    local cls
                    pcall(function() cls = w:GetClass() end)
                    if valid(cls) then
                        local fn = ""
                        pcall(function() fn = cls:GetFullName():lower() end)
                        if not seen[fn] and (fn:find("primary_", 1, true) or fn:find("rifle", 1, true) or fn:find("ak", 1, true) or fn:find("m4", 1, true)) and not fn:find("shotgun", 1, true) and not fn:find("beanbag", 1, true) then
                            seen[fn] = true
                            classes[#classes + 1] = cls
                        end
                    end
                end
            end
        end
    end
    return classes
end

local function commandSuspectsRifleRound()
    local list
    local ok = pcall(function() list = FindAllOf("SuspectCharacter") end)
    if not ok or not list then showStatus("F10 长枪局: 未找到嫌犯"); return end
    local pool = resolveLoadedRifleClasses()
    if #pool == 0 then showStatus("F10 长枪局: 未找到可用步枪类"); return end
    local pp = getPlayerPawn()
    local world = valid(pp) and pp:GetWorld() or nil
    local given = 0
    for _, ch in pairs(list) do
        if valid(ch) then
            local dead, arr, sur = false, false, false
            pcall(function() if ch:IsDeadOrUnconscious() then dead = true end end)
            pcall(function() if ch:IsArrested() or valid(ch.ArrestedBy) then arr = true end end)
            pcall(function() sur = (ch.bSurrendered == true) end)
            if not dead and not arr and not sur then
                local inv = getInvComp(ch)
                if valid(inv) then
                    local cls = pool[math.random(1, #pool)]
                    local spawned = nil
                    -- 优先尝试 InventoryComponent 自带生成接口, 否则 World:SpawnActor + Add/Equip
                    pcall(function() spawned = inv:SpawnItemFromClass(cls) end)
                    if not valid(spawned) and valid(world) then
                        local loc = { X = 0, Y = 0, Z = 0 }
                        local rot = { Pitch = 0, Yaw = 0, Roll = 0 }
                        pcall(function() loc = ch:K2_GetActorLocation() end)
                        pcall(function() spawned = world:SpawnActor(cls, loc, rot) end)
                    end
                    if valid(spawned) then
                        pcall(function() inv:AddItemToInventory(spawned) end)
                        local eqOk = pcall(function() inv:EquipItem(spawned) end)
                        if not eqOk then pcall(function() ch:EquipItem(spawned) end) end
                        given = given + 1
                    end
                end
            end
        end
    end
    showStatus(string.format("F10 嫌犯长枪局: 已发步枪 %d 人 (步枪池 %d 款)", given, #pool))
end

-- 通吃读取 Magazine.AmmoType(兼容 uint8/int 枚举、FName、FDataTableRowHandle、AmmoTypeData)
local function readAmmoTypeKey(m)
    local ok, v = pcall(function() return m.AmmoType end)
    if not ok or v == nil then return "Default" end
    if type(v) == "number" or type(v) == "string" then return tostring(v) end
    local s = nil
    pcall(function() s = v:ToString() end)
    if type(s) == "string" and s ~= "" then return s end
    pcall(function() s = v.RowName:ToString() end)
    if type(s) == "string" and s ~= "" then return s end
    for _, f in ipairs({ "AmmoVariety", "AmmoCaliber", "Name" }) do
        pcall(function()
            local fv = v[f]
            if type(fv) == "string" or type(fv) == "number" then s = tostring(fv)
            elseif fv ~= nil then s = fv:ToString() end
        end)
        if type(s) == "string" and s ~= "" then return s end
    end
    return tostring(v)
end

-- F5: 按弹种合并/恢复玩家主副武器弹匣(如 AP 30x3, JHP 30x3 -> AP 90x1, JHP 90x1; 再按按余弹无损恢复)
local function toggleMergeMagazines()
    local pp = getPlayerPawn()
    if not valid(pp) then showStatus("F5 弹匣合并: 未找到玩家"); return end
    local inv = getInvComp(pp)
    if not valid(inv) then showStatus("F5 弹匣合并: 未找到背包组件"); return end
    local items
    pcall(function() items = inv.InventoryItems end)
    if not items then showStatus("F5 弹匣合并: 武器列表为空"); return end

    local mergedCnt, restoredCnt = 0, 0
    local summary = {}
    eachArray(items, function(item)
        if valid(item) then
            local mags, ammoMax = nil, nil
            pcall(function() mags = item.Magazines; ammoMax = item.AmmoMax end)
            if mags and type(ammoMax) == "number" and ammoMax > 0 then
                local wKey = ""
                pcall(function() wKey = item:GetFullName() end)
                if wKey ~= "" then
                    local state = magMerged[wKey]
                    local slots = {}
                    pcall(function()
                        mags:ForEach(function(idx, elem)
                            local m = elem:get()
                            local a, t = 0, "Default"
                            pcall(function() a = m.Ammo or 0 end)
                            t = readAmmoTypeKey(m)
                            slots[#slots + 1] = { mag = m, ammo = a, atype = t }
                        end)
                    end)
                    if #slots > 1 then
                        if not state then
                            local totals, firstIdx, order = {}, {}, {}
                            local maxTotal = ammoMax
                            for i, s in ipairs(slots) do
                                if not totals[s.atype] then
                                    totals[s.atype] = 0
                                    firstIdx[s.atype] = i
                                    order[#order + 1] = s.atype
                                end
                                totals[s.atype] = totals[s.atype] + s.ammo
                                if totals[s.atype] > maxTotal then maxTotal = totals[s.atype] end
                            end
                            pcall(function() item.AmmoMax = maxTotal end)
                            for i, s in ipairs(slots) do
                                if firstIdx[s.atype] == i then
                                    pcall(function() s.mag.Ammo = totals[s.atype] end)
                                else
                                    pcall(function() s.mag.Ammo = 0 end)
                                end
                            end
                            magMerged[wKey] = { origAmmoMax = ammoMax }
                            mergedCnt = mergedCnt + 1
                            local parts = {}
                            for _, at in ipairs(order) do parts[#parts + 1] = string.format("%s=%d", at, totals[at]) end
                            summary[#summary + 1] = table.concat(parts, "/")
                        else
                            local origMax = state.origAmmoMax
                            local totals = {}
                            for _, s in ipairs(slots) do
                                totals[s.atype] = (totals[s.atype] or 0) + s.ammo
                            end
                            pcall(function() item.AmmoMax = origMax end)
                            for _, s in ipairs(slots) do
                                local rem = totals[s.atype] or 0
                                local put = math.min(origMax, rem)
                                pcall(function() s.mag.Ammo = put end)
                                totals[s.atype] = rem - put
                            end
                            magMerged[wKey] = nil
                            restoredCnt = restoredCnt + 1
                            summary[#summary + 1] = string.format("恢复容量%d", origMax)
                        end
                    end
                end
            end
        end
    end)
    if mergedCnt > 0 then
        showStatus(string.format("F5 弹匣已合并(%d把枪): %s", mergedCnt, table.concat(summary, " | ")))
    elseif restoredCnt > 0 then
        showStatus(string.format("F5 弹匣已恢复(%d把枪): %s", restoredCnt, table.concat(summary, " | ")))
    else
        showStatus("F5 弹匣合并: 未找到可合并的多弹匣武器")
    end
end

local function bindKeySafe(label, keyCode, cb)
    local ok, err = pcall(function()
        RegisterKeyBind(keyCode, function()
            ExecuteInGameThread(function()
                local ok2, err2 = pcall(cb)
                if not ok2 then log("热键执行异常[%s]: %s", label, tostring(err2)) end
            end)
        end)
    end)
    if ok then log("热键已注册: %s", label)
    else log("热键注册失败[%s]: %s", label, tostring(err)) end
end

bindKeySafe("F5 弹匣合并/恢复", KEY_MERGE_MAGS, toggleMergeMagazines)
bindKeySafe("F8 自动拉人开关", KEY_SUSPECT_RUSH, function()
    autoRushActive = not autoRushActive
    autoRushGen = autoRushGen + 1
    if autoRushActive then
        rushedCtrls = {}
        showStatus("F8 自动拉人 -> 启动 (按 人数/2 秒波次拉完全图)")
        runNextRushWave(autoRushGen)
    else
        showStatus("F8 自动拉人 -> 已手动停止")
    end
end)
bindKeySafe("F9 嫌犯Eco局", KEY_SUSPECT_ECO, commandSuspectsEco)
bindKeySafe("F10 嫌犯长枪局", KEY_SUSPECT_RIFLE, commandSuspectsRifleRound)
bindKeySafe("F11 平民模式切换", KEY_CIV_MODE, function()
    if CIV_BEHAVIOR_MODE == "surrender" then CIV_BEHAVIOR_MODE = "exit"
    else CIV_BEHAVIOR_MODE = "surrender" end
    showStatus("F11 平民模式切换 -> " .. (CIV_BEHAVIOR_MODE == "surrender" and "自觉投降不起身" or "往出口跑"))
    applyCivilianBehavior()
end)

-- 拦截 SWAT 对已由脚本自动汇报/捆绑过的目标发起重复 ReportTargetActivity / ArrestTargetActivity
local function cancelRedundantSwatAct(act, targetField)
    if not AUTO_ARREST_ENABLED or not valid(act) then return end
    local tgt = nil
    pcall(function() tgt = act[targetField] end)
    if not valid(tgt) then return end
    local tk = ""
    pcall(function() tk = tgt:GetFullName() end)
    local done = (tk ~= "" and arrestedChars[tk] == true)
    if not done then
        pcall(function() if tgt:HasBeenReported() or tgt:IsArrested() then done = true end end)
    end
    if done then
        for _, fn in ipairs({ "AbortActivity", "FinishActivity", "EndActivity", "CancelActivity" }) do
            if pcall(function() act[fn](act) end) then break end
        end
    end
end

pcall(function()
    NotifyOnNewObject("/Script/ReadyOrNot.ReportTargetActivity", function(act)
        ExecuteInGameThread(function() cancelRedundantSwatAct(act, "ReportTarget") end)
    end)
    NotifyOnNewObject("/Script/ReadyOrNot.ArrestTargetActivity", function(act)
        ExecuteInGameThread(function() cancelRedundantSwatAct(act, "ArrestTarget") end)
    end)
end)

-- usmap 已导出到 Binaries\Win64\Mappings.usmap,不再每次加载/热重载重导
log("脚本已加载 v4.4 全GameThread安全+大厅守卫+统一复位+防SWAT复捡/复报")
tick()