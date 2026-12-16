-- mods/RoNCombatTweaks/Scripts/ui/toast.lua
-- 原生 UMG 屏幕提示：NAME_None、worldKey/session 绑定、切图不强拆旧控件
local M = {}
local cfg, safe, lifecycle, scheduler
local widget, textWidget, widgetWorldKey = nil, nil, nil
local toastSeq = 0

function M.init(c, s, l, sch)
    cfg, safe, lifecycle, scheduler = c, s, l, sch
    lifecycle.onReset("toast", M.reset)
end

function M.reset()
    -- 不调用 RemoveFromParent；只放弃旧世界引用
    widget, textWidget, widgetWorldKey = nil, nil, nil
    toastSeq = toastSeq + 1
end

local function ensureWidget()
    local worldKey = safe.getCurrentWorldKey()
    if worldKey == "" then return false end
    if widgetWorldKey == worldKey and safe.isAlive(widget) and safe.isAlive(textWidget) then
        return true
    end
    widget, textWidget, widgetWorldKey = nil, nil, nil
    local pc = safe.getPlayerController()
    if not safe.isAlive(pc) then return false end
    local world = nil
    pcall(function() world = pc:GetWorld() end)
    if not safe.isAlive(world) then return false end
    local ok, err = pcall(function()
        local wCls = StaticFindObject("/Script/UMG.UserWidget")
        local tCls = StaticFindObject("/Script/UMG.TextBlock")
        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        if not safe.isValidObject(wCls) or not safe.isValidObject(tCls) or not safe.isValidObject(wbl) then
            error("UMG类未找到")
        end
        local w = wbl:Create(world, wCls, pc)
        if not safe.isAlive(w) then error("WidgetBlueprintLibrary:Create失败") end
        local tree = nil
        pcall(function() tree = w.WidgetTree end)
        if not safe.isAlive(tree) then error("WidgetTree无效") end
        local tb = StaticConstructObject(tCls, tree, FName(""))
        if not safe.isAlive(tb) then error("TextBlock创建失败") end
        local sample = safe.findFirstAlive("TextBlock")
        local font = nil
        pcall(function() font = tb.Font end)
        if safe.isAlive(sample) and font ~= nil then
            pcall(function()
                local sf = sample.Font
                if sf ~= nil then
                    if sf.FontObject ~= nil then font.FontObject = sf.FontObject end
                    if sf.TypefaceFontName ~= nil then font.TypefaceFontName = sf.TypefaceFontName end
                end
            end)
        end
        if font ~= nil then
            pcall(function() font.Size = 22 end)
            pcall(function() tb:SetFont(font) end)
        end
        pcall(function() tb:SetColorAndOpacity({ SpecifiedColor = { R = 0.25, G = 0.98, B = 1.0, A = 1.0 }, ColorUseRule = 0 }) end)
        pcall(function() tb:SetShadowOffset({ X = 2.0, Y = 2.0 }) end)
        pcall(function() tb:SetShadowColorAndOpacity({ R = 0.0, G = 0.0, B = 0.0, A = 0.85 }) end)
        tree.RootWidget = tb
        w:AddToViewport(999)
        widget, textWidget, widgetWorldKey = w, tb, worldKey
    end)
    if not ok then cfg.log("Toast创建失败: %s", tostring(err)); return false end
    return true
end

function M.hide(seq, gen, worldKey)
    if seq ~= toastSeq or gen ~= lifecycle.getGen() then return end
    if worldKey ~= safe.getCurrentWorldKey() then return end
    if safe.isAlive(widget) then
        pcall(function() widget:SetVisibility(1) end)
    end
end

function M.show(msg)
    if not widgetWorldKey or widgetWorldKey ~= safe.getCurrentWorldKey() then
        widget, textWidget, widgetWorldKey = nil, nil, nil
    end
    toastSeq = toastSeq + 1
    local mySeq, myGen, myWorld = toastSeq, lifecycle.getGen(), safe.getCurrentWorldKey()
    cfg.log("%s", msg)
    if ensureWidget() then
        pcall(function()
            textWidget:SetText(FText("  " .. cfg.TAG .. " " .. msg))
            widget:SetVisibility(4)
        end)
        scheduler.delayInGameThread(3500, M.hide, mySeq, myGen, myWorld)
    end
end
return M
