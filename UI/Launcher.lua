local _, ns = ...

local button

local function showTooltip(self)
    if self.dragging then return end
    local S = ns.Style
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(ns.TITLE, S.accent[1], S.accent[2], S.accent[3])
    local counts = ns.CountByCategory()
    GameTooltip:AddLine(string.format(ns:L("iconCount"), counts.all, counts.mylevel), S.textBody[1], S.textBody[2], S.textBody[3])
    GameTooltip:AddLine(ns:L("iconLeft"), S.textMuted[1], S.textMuted[2], S.textMuted[3])
    GameTooltip:AddLine(ns:L("iconRight"), S.textMuted[1], S.textMuted[2], S.textMuted[3])
    GameTooltip:AddLine(ns:L("iconDrag"), S.textMuted[1], S.textMuted[2], S.textMuted[3])
    GameTooltip:Show()
end

function ns.PlaceLauncherDefault(btn)
    local gp = _G.BayzUI_GamePad or ns.GamePad
    if gp and gp.PlaceLauncherDefault then
        gp.PlaceLauncherDefault(btn, ns.db and ns.db.firstLayout)
        return
    end
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -215, -95)
end

function ns.CreateLauncher()
    if button then return button end
    button = CreateFrame("Button", "BayzUI_GroupFinderIcon", UIParent)
    button:SetSize(36, 36)
    button:SetFrameStrata("HIGH")
    button:SetClampedToScreen(true)
    button:SetMovable(true)
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.MEDIA_PATH .. "Icon")
    icon:SetAllPoints()
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture(ns.MEDIA_PATH .. "Icon")
    highlight:SetAllPoints()
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.35)
    button.icon, button.hl = icon, highlight
    local gpInit = _G.BayzUI_GamePad or ns.GamePad
    if gpInit and gpInit.RegisterLauncher then
        gpInit.RegisterLauncher(button, 2, {
            save = function(x, y)
                if ns.db and ns.db.frames then
                    ns.db.frames.icon = { "CENTER", "BOTTOMLEFT", x, y }
                end
            end,
            reset = function()
                if ns.db and ns.db.frames then ns.db.frames.icon = nil end
            end,
        })
    end

    local badge = CreateFrame("Frame", nil, button, "BackdropTemplate")
    badge:SetSize(18, 16)
    badge:SetPoint("TOPRIGHT", button, "TOPRIGHT", 6, 4)
    ns.UIKit:ApplyBackdrop(badge)
    badge:SetBackdropColor(0.071, 0.094, 0.122, 0.95)
    badge:SetBackdropBorderColor(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3], 1)
    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge.text:SetPoint("CENTER", 0, 0)
    badge.text:SetTextColor(ns.Style.accent[1], ns.Style.accent[2], ns.Style.accent[3])
    badge:Hide()
    button.badge = badge

    local pos = ns.db.frames.icon
    if type(pos) == "table" and pos[1] then
        if gpInit and gpInit.MarkLauncherCustom then gpInit.MarkLauncherCustom(button) end
        button:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        ns.PlaceLauncherDefault(button)
    end

    button:SetScript("OnDragStart", function(self)
        local gp = _G.BayzUI_GamePad or ns.GamePad
        if gp and gp.BeginLauncherDrag then
            gp.BeginLauncherDrag(self)
        end
    end)
    button:SetScript("OnDragStop", function(self)
        local gp = _G.BayzUI_GamePad or ns.GamePad
        if gp and gp.EndLauncherDrag then
            gp.EndLauncherDrag(self)
        end
    end)
    button:HookScript("OnHide", function(self)
        if self.dragging or self.moving then
            local gp = _G.BayzUI_GamePad or ns.GamePad
            if gp and gp.EndLauncherDrag then
                gp.EndLauncherDrag(self)
            end
        end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", function(self, mouse)
        if self.dragging then return end
        if mouse == "RightButton" then
            ns:ToggleOptions()
        else
            ns.ToggleMainWindow()
        end
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetShown(ns.db.showIcon)
    ns.RefreshLauncher()
    return button
end

function ns.RefreshLauncher()
    if not button or not ns.db then return end
    local count = ns.CountByCategory().mylevel
    if count > 0 then
        button.badge.text:SetText(count > 99 and "99+" or tostring(count))
        button.badge:SetWidth(math.max(18, button.badge.text:GetStringWidth() + 8))
        button.badge:Show()
    else
        button.badge:Hide()
    end
end

function ns.SetLauncherShown(show)
    ns.db.showIcon = show and true or false
    ns.CreateLauncher():SetShown(ns.db.showIcon)
end
