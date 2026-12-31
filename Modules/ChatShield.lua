local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget
local select = select
local format, min, max = string.format, math.min, math.max

local ChatShield = {}
ns.ChatShield = ChatShield

local REPEAT_WINDOW = 90
local MIN_REPEAT_LETTERS = 8
local MAX_SAVED = 200
local MAX_PER_SENDER = 50
local KEEP_SECONDS = 30 * 86400
local CLEAR_CONFIRM_SECONDS = 4
local MAX_SEEN_KEYS = 200

local PUBLIC_EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_YELL", "CHAT_MSG_SAY" }
local WHISPER_EVENTS = { "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }
local REPLY_EVENTS = { "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_INFORM" }

local RMT_PATTERNS = {
    "g2g%.com", "eldorado%.gg", "buy%s+gold", "cheap%s+gold", "gold%s*4%s*sale",
    "골드%s*판매", "골드%s*삽니다", "현금%s*거래", "무통장", "계좌%s*이체",
}
local GROUP_REQ_WORDS = {
    "inv", "invite", "lfg", "dps", "tank", "heal", "healer", "초대", "신청", "파티", "탱", "힐", "딜", "지원",
}

local recentPublic, recentCount = {}, 0
local blockedCount = 0
local hooksInstalled = false
local inboxPill, inboxPanel = nil, nil

local function safeStr(v)
    if ns.SafeString then return ns.SafeString(v) end
    if type(v) ~= "string" or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function nowSec()
    if type(GetTime) == "function" then
        local ok, t = pcall(GetTime)
        if ok and type(t) == "number" and not (issecretvalue and issecretvalue(t)) then return t end
    end
    return (type(time) == "function" and time()) or 0
end

local function textL(key, fallback)
    if type(ns.L) == "function" then
        local v = ns:L(key)
        if v and v ~= key then return v end
    end
    return fallback
end

local function isAdFilterOn()
    return not ns.db or ns.db.chatAdFilter ~= false
end

local function isInboxOn()
    return not ns.db or ns.db.whisperInbox ~= false
end

local function shortSender(author)
    local s = safeStr(author)
    if not s or s == "" then return "" end
    return s:gsub("%s*%-[^%-]*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function displaySender(author)
    local base = shortSender(author)
    local priv = rawget(_G, "BayzUI_Privacy")
    if type(priv) == "table" and type(priv.TransformChatSender) == "function" then
        local ok, out, changed = pcall(priv.TransformChatSender, base)
        if ok and changed and type(out) == "string" and out ~= "" then return out end
    end
    return base
end

local function gameFlag(name)
    local api = rawget(_G, "C_CVar")
    local get = type(api) == "table" and api.GetCVarBool
    if type(get) ~= "function" then return false end
    local ok, on = pcall(get, name)
    if not ok or (issecretvalue and issecretvalue(on)) then return false end
    return on == true
end

local function gameMasks(name)
    return gameFlag("streamerMode") and gameFlag("streamerNameMasking") and gameFlag(name)
end

local function maskedName(raw)
    local api = rawget(_G, "C_NameUtil")
    local fn = type(api) == "table" and api.GetMaskedNameNumber
    if type(fn) == "function" then
        local ok, number = pcall(fn, raw)
        if ok and not (issecretvalue and issecretvalue(number)) and type(number) == "number" then
            return format("%d", number)
        end
    end
    return "*****"
end

function ChatShield.ShownName(item)
    if item.isBnet then
        if gameMasks("battleTagNameMasking") or gameMasks("realIDNameMasking") then return maskedName(item.raw) end
        return item.raw or ""
    end
    return displaySender(item.raw)
end

function ChatShield.ShownMessage(item)
    if item.gone then return textL("whisperGone", "(This message can no longer be shown.)") end
    local text = item.text or ""
    if gameMasks("whisperMessageMasking") then
        return (text:gsub("[%z\1-\127\194-\244][\128-\191]*", "*"))
    end
    return text
end

local function isSelfAuthor(author)
    local clean = shortSender(author)
    if clean == "" then return false end
    if type(ns.IsSelf) == "function" then
        local ok, yes = pcall(ns.IsSelf, author)
        if ok and yes then return true end
    end
    if type(UnitName) == "function" then
        local ok, me = pcall(UnitName, "player")
        me = ok and safeStr(me) or nil
        if me and clean:lower() == me:lower() then return true end
    end
    return false
end

local function customKeywords()
    local raw = ns.db and safeStr(ns.db.chatFilterKeywords) or nil
    if not raw or raw == "" then return nil end
    local out = {}
    for token in raw:gmatch("[^,\n;]+") do
        local t = token:gsub("^%s+", ""):gsub("%s+$", ""):lower()
        if #t >= 2 then out[#out + 1] = t end
    end
    return #out > 0 and out or nil
end

function ChatShield.IsGroupRequest(msg)
    local s = safeStr(msg)
    if not s or s == "" then return false end
    local low = s:lower()
    for i = 1, #GROUP_REQ_WORDS do
        if low:find(GROUP_REQ_WORDS[i], 1, true) then return true end
    end
    return false
end

function ChatShield.ClassifySpam(event, msg, author)
    if not isAdFilterOn() then return false, nil end
    local text = safeStr(msg)
    local sender = safeStr(author)
    if not text or text == "" or not sender or sender == "" then return false, nil end
    if isSelfAuthor(sender) then return false, nil end

    local low = text:lower()
    -- 1) Explicit RMT / gold-seller spam
    for i = 1, #RMT_PATTERNS do
        if low:find(RMT_PATTERNS[i]) then
            return true, "rmt"
        end
    end

    -- 2) User-defined mute keywords
    local kws = customKeywords()
    if kws then
        for i = 1, #kws do
            if low:find(kws[i], 1, true) then
                return true, "keyword"
            end
        end
    end

    -- 3) Identical lines within 90s in a channel or a yell. Talk nearby, whispers and short words ("ㅋㅋ", "thanks") are
    -- no advertising however often they are said.
    if event ~= "CHAT_MSG_CHANNEL" and event ~= "CHAT_MSG_YELL" then return false, nil end
    local _, letters = low:gsub("[%z\1-\127\194-\244][\128-\191]*", "")
    if letters < MIN_REPEAT_LETTERS then return false, nil end
    local norm = low:gsub("%s+", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local key = shortSender(sender):lower() .. "\31" .. norm
    local now = nowSec()
    local prev = recentPublic[key]
    if prev and (now - prev) < REPEAT_WINDOW then
        return true, "flood"
    end
    if recentCount >= MAX_SEEN_KEYS then
        recentPublic, recentCount = {}, 0
    end
    if recentPublic[key] == nil then recentCount = recentCount + 1 end
    recentPublic[key] = now
    return false, nil
end

function ChatShield.GetBlockedCount()
    return blockedCount
end

-- Kept in its own saved variable so that settings backups never carry other people's messages.
local function savedLog()
    local log = rawget(_G, "BayzUI_GroupFinderWhispers")
    if type(log) ~= "table" then
        log = {}
        _G.BayzUI_GroupFinderWhispers = log
    end
    return log
end

local function wallTime()
    return (type(time) == "function" and time()) or 0
end

local function currentCharacter()
    if type(ns.PlayerName) ~= "function" then return nil end
    local ok, name = pcall(ns.PlayerName)
    name = ok and safeStr(name) or nil
    return name ~= "" and name or nil
end

local function senderKey(name, isBnet)
    return (isBnet and name or shortSender(name)):lower()
end

-- Battle.net names arrive as a code that only works until logout, so the BattleTag is stored instead.
local function bnetName(author, accountID)
    local api = rawget(_G, "C_BattleNet")
    local fn = type(api) == "table" and api.GetAccountInfoByID
    if type(fn) == "function" and accountID ~= nil and not (issecretvalue and issecretvalue(accountID)) then
        local ok, info = pcall(fn, accountID)
        local tag = ok and type(info) == "table" and safeStr(info.battleTag) or nil
        if tag and tag ~= "" then return tag end
    end
    return author
end

local function oldestIndex(log, matches)
    local fallback
    for i = 1, #log do
        if not matches or matches(log[i]) then
            if not log[i].unread then return i end
            fallback = fallback or i
        end
    end
    return fallback
end

-- Read messages go first; an unread one is dropped only when nothing read is left.
local function trimLog(log, key)
    if key then
        local function same(item) return item.key == key end
        local n = 0
        for i = 1, #log do if same(log[i]) then n = n + 1 end end
        while n > MAX_PER_SENDER do
            table.remove(log, oldestIndex(log, same))
            n = n - 1
        end
    end
    while #log > MAX_SAVED do table.remove(log, oldestIndex(log)) end
end

function ChatShield.LoadLog()
    local old, now = savedLog(), wallTime()
    local log = {}
    for i = 1, #old do
        local item = old[i]
        if type(item) == "table" and type(item.key) == "string" and type(item.raw) == "string"
            and type(item.text) == "string" and type(item.t) == "number" and now - item.t < KEEP_SECONDS then
            if item.text:find("|K", 1, true) then item.text, item.gone = "", true end
            if item.raw:find("|K", 1, true) then item.raw = "Battle.net" end
            log[#log + 1] = item
        end
    end
    _G.BayzUI_GroupFinderWhispers = log
    trimLog(log)
    ChatShield.RefreshInboxUI()
end

function ChatShield.UnreadCount()
    local n = 0
    for _, item in ipairs(savedLog()) do
        if item.unread then n = n + 1 end
    end
    return n
end

function ChatShield.SavedCount()
    return #savedLog()
end

-- Unread first, then newest first.
function ChatShield.ListMessages()
    local log, out = savedLog(), {}
    for pass = 1, 2 do
        for i = #log, 1, -1 do
            if (log[i].unread and true or false) == (pass == 1) then out[#out + 1] = log[i] end
        end
    end
    return out
end

function ChatShield.MarkAllRead()
    for _, item in ipairs(savedLog()) do item.unread = false end
    ChatShield.RefreshInboxUI()
end

function ChatShield.MarkSenderRead(author, isBnet)
    local name = safeStr(author)
    if not name or name == "" then return end
    local key, changed = senderKey(name, isBnet), false
    for _, item in ipairs(savedLog()) do
        if item.unread and item.key == key then item.unread, changed = false, true end
    end
    if changed then ChatShield.RefreshInboxUI() end
end

function ChatShield.ClearLog()
    _G.BayzUI_GroupFinderWhispers = {}
    ChatShield.RefreshInboxUI()
end

function ChatShield.RecordWhisper(author, msg, isBnet)
    if not isInboxOn() then return nil end
    local sAuthor = safeStr(author)
    local sMsg = safeStr(msg)
    if not sAuthor or not sMsg or sAuthor == "" then return nil end
    if not isBnet and isSelfAuthor(sAuthor) then return nil end
    local key = senderKey(sAuthor, isBnet)
    if key == "" then return nil end
    local log = savedLog()
    local item = {
        t = wallTime(), key = key, raw = sAuthor, text = sMsg, to = currentCharacter(),
        isRequest = ChatShield.IsGroupRequest(sMsg), isBnet = isBnet and true or false, unread = true,
    }
    log[#log + 1] = item
    trimLog(log, key)
    ChatShield.RefreshInboxUI()
    return item
end

function ChatShield.ShownTime(item)
    if type(date) ~= "function" then return "" end
    if date("%Y%m%d", item.t) == date("%Y%m%d", wallTime()) then return date("%H:%M", item.t) end
    return date("%m-%d %H:%M", item.t)
end

local function ensureInboxUI()
    if inboxPill then return inboxPill end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local ok, pill = pcall(CreateFrame, "Button", "BayzUIWhisperInboxPill", UIParent, "BackdropTemplate")
    if not ok or not pill then ok, pill = pcall(CreateFrame, "Button", "BayzUIWhisperInboxPill", UIParent) end
    if not ok or not pill then return nil end
    pill:SetSize(116, 22)
    pill:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 18, 175)
    pill:SetFrameStrata("HIGH")
    if pill.SetMovable then pill:SetMovable(true) end
    if pill.RegisterForDrag then
        pill:RegisterForDrag("LeftButton")
        if pill.StartMoving then pill:SetScript("OnDragStart", pill.StartMoving) end
        if pill.StopMovingOrSizing then pill:SetScript("OnDragStop", pill.StopMovingOrSizing) end
    end
    if pill.SetBackdrop then
        pcall(pill.SetBackdrop, pill, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pcall(pill.SetBackdropColor, pill, 0.14, 0.08, 0.22, 0.94)
        pcall(pill.SetBackdropBorderColor, pill, 0.78, 0.45, 0.96, 0.95)
    end
    local lbl = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("CENTER")
    pill.label = lbl
    pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pill:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            ChatShield.MarkAllRead()
            if inboxPanel then inboxPanel:Hide() end
            return
        end
        ChatShield.ToggleInboxPanel()
    end)
    pill:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            pcall(self.SetBackdropBorderColor, self, 0.94, 0.68, 1.0, 1.0)
        end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(textL("whisperTipTitle", "Whispers & Group Requests"), 0.88, 0.64, 1.0)
        local list = ChatShield.ListMessages()
        local shown = min(4, #list)
        for i = 1, shown do
            local it = list[i]
            local prefix = it.unread and "• " or ""
            GameTooltip:AddLine(prefix .. ChatShield.ShownTime(it) .. " " .. ChatShield.ShownName(it) .. ": " .. ChatShield.ShownMessage(it),
                it.unread and 0.96 or 0.70, it.unread and 0.90 or 0.74, it.unread and 1.0 or 0.80, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(textL("whisperTipHint", "Left-click: Toggle inbox · Right-click: Mark all read · Drag: Move"), 1.0, 0.84, 0.30, true)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then
            pcall(self.SetBackdropBorderColor, self, 0.78, 0.45, 0.96, 0.95)
        end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    pill:Hide()
    inboxPill = pill
    return pill
end

local PANEL_WIDTH, PANEL_HEIGHT = 420, 360
local LIST_TOP, LIST_BOTTOM = 52, 44

local function placePanel(panel)
    panel:ClearAllPoints()
    local pos = ns.db and ns.db.frames and ns.db.frames.whispers
    if type(pos) == "table" and pos[1] then
        panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 18, 203)
    end
end

function ChatShield.ResetPanelPosition()
    if ns.db and ns.db.frames then ns.db.frames.whispers = nil end
    if inboxPanel then placePanel(inboxPanel) end
end

local function openReply(item)
    item.unread = false
    ChatShield.RefreshInboxUI()
    if item.isBnet then return end
    local util = rawget(_G, "ChatFrameUtil")
    local sendTell = (type(util) == "table" and type(util.SendTell) == "function" and util.SendTell)
        or rawget(_G, "ChatFrame_SendTell")
    if type(sendTell) == "function" then pcall(sendTell, item.raw) end
end

local function createRow(panel)
    local row = CreateFrame("Button", nil, panel)
    row.head = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.head:SetPoint("TOPLEFT", 4, -4)
    row.head:SetPoint("TOPRIGHT", -4, -4)
    row.head:SetJustifyH("LEFT")
    row.head:SetWordWrap(false)
    row.body = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.body:SetPoint("TOPLEFT", 4, -20)
    row.body:SetWidth(PANEL_WIDTH - 24)
    row.body:SetJustifyH("LEFT")
    row.body:SetWordWrap(true)
    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.06)
    hover:Hide()
    row:SetScript("OnClick", function(self) if self.item then openReply(self.item) end end)
    row:SetScript("OnEnter", function(self)
        hover:Show()
        if not GameTooltip or not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ChatShield.ShownName(self.item), 0.88, 0.64, 1.0)
        GameTooltip:AddLine(self.item.isBnet and textL("whisperMarkOne", "Click: Mark as read")
            or textL("whisperRowTip", "Click: Reply by whisper"), 1.0, 0.84, 0.30)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        hover:Hide()
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    return row
end

local function drawRow(row, item)
    row.item = item
    local head = ChatShield.ShownTime(item) .. "  " .. ChatShield.ShownName(item)
    if item.to and item.to ~= currentCharacter() then head = head .. "  > " .. item.to end
    if item.isRequest then head = textL("whisperReqTag", "[LFG] ") .. head end
    row.head:SetText((item.unread and "• " or "") .. head)
    row.body:SetText(ChatShield.ShownMessage(item))
    if item.unread then
        row.head:SetTextColor(0.88, 0.64, 1.0)
        row.body:SetTextColor(0.96, 0.92, 1.0)
    else
        row.head:SetTextColor(0.66, 0.72, 0.78)
        row.body:SetTextColor(0.72, 0.76, 0.80)
    end
    local height = 20 + max(12, row.body:GetStringHeight() or 12) + 6
    row:SetHeight(height)
    return height
end

local function drawPanel()
    local panel = inboxPanel
    if not panel then return end
    local list = ChatShield.ListMessages()
    panel.offset = max(0, min(panel.offset or 0, #list - 1))
    local room, used, count = PANEL_HEIGHT - LIST_TOP - LIST_BOTTOM, 0, 0
    for i = panel.offset + 1, #list do
        local row = panel.rows[count + 1]
        if not row then
            row = createRow(panel)
            panel.rows[count + 1] = row
        end
        local height = drawRow(row, list[i])
        if count > 0 and used + height > room then
            row:Hide()
            break
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 8, -LIST_TOP - used)
        row:SetPoint("TOPRIGHT", -8, -LIST_TOP - used)
        row:Show()
        used, count = used + height, count + 1
    end
    for i = count + 1, #panel.rows do
        panel.rows[i].item = nil
        panel.rows[i]:Hide()
    end
    panel.more = panel.offset + count < #list
    panel.title:SetText(textL("whisperInboxTitle", "Whispers & Group Requests"))
    panel.note:SetText(#list == 0 and "" or format("%d-%d / %d", panel.offset + 1, panel.offset + count, #list))
    panel.empty:SetText(#list == 0 and textL("whisperEmpty", "No saved whispers.") or "")
    panel.markRead:SetLabel(textL("whisperMarkRead", "Mark read"))
    panel.markRead:SetEnabledState(ChatShield.UnreadCount() > 0)
    panel.clear:SetLabel(panel.clearArmed and textL("whisperClearSure", "Click again to delete")
        or textL("whisperClear", "Delete all"))
    panel.clear:SetEnabledState(#list > 0)
end

local function ensureInboxPanel()
    if inboxPanel then return inboxPanel end
    local kit = ns.UIKit
    if type(CreateFrame) ~= "function" or not UIParent or not (kit and kit.CreateButton) then return nil end
    local S = ns.Style
    local panel = CreateFrame("Frame", "BayzUIWhisperInboxPanel", UIParent, "BackdropTemplate")
    panel:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
    panel:SetFrameStrata("DIALOG")
    kit:ApplySurface(panel, S.bgPrimary, S.border)
    if ns.Skin then ns.Skin.Window(panel) end
    if UISpecialFrames then table.insert(UISpecialFrames, "BayzUIWhisperInboxPanel") end
    panel:SetMovable(true)
    panel:SetClampedToScreen(false)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint(1)
        if ns.db and ns.db.frames then
            ns.db.frames.whispers = { point, relPoint, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
        end
    end)
    placePanel(panel)

    local close = kit:CreateCloseButton(panel, function() panel:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", 12, -10)
    panel.title:SetPoint("TOPRIGHT", close, "TOPLEFT", -8, -2)
    panel.title:SetJustifyH("LEFT")
    panel.title:SetWordWrap(false)
    panel.title:SetTextColor(0.84, 0.62, 1.0)
    panel.note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.note:SetPoint("TOPLEFT", 12, -30)
    panel.note:SetTextColor(S.textMuted[1], S.textMuted[2], S.textMuted[3])
    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.empty:SetPoint("CENTER", 0, 8)
    panel.empty:SetWidth(PANEL_WIDTH - 60)
    panel.empty:SetTextColor(S.textMuted[1], S.textMuted[2], S.textMuted[3])

    panel.markRead = kit:CreateButton(panel, 150, 26, "", false, "GameFontHighlightSmall")
    panel.markRead:SetPoint("BOTTOMLEFT", 10, 10)
    panel.markRead:SetMotionScriptsWhileDisabled(true)
    panel.markRead.tooltip = function()
        return textL("whisperMarkReadTip", "Marks all unread whispers as read and closes the inbox.")
    end
    panel.markRead:SetScript("OnClick", function()
        ChatShield.MarkAllRead()
        panel:Hide()
    end)
    panel.clear = kit:CreateButton(panel, 200, 26, "", false, "GameFontHighlightSmall")
    panel.clear:SetPoint("BOTTOMRIGHT", -10, 10)
    if ns.Skin then ns.Skin.Button(panel.clear, "red") end
    panel.clear:SetMotionScriptsWhileDisabled(true)
    panel.clear.tooltip = function()
        return format(textL("whisperClearTip", "Deletes every saved whisper. Up to %d are kept on this PC for %d days."),
            MAX_SAVED, KEEP_SECONDS / 86400)
    end
    panel.clear:SetScript("OnClick", function()
        if panel.clearArmed and nowSec() - panel.clearArmed <= CLEAR_CONFIRM_SECONDS then
            panel.clearArmed = nil
            ChatShield.ClearLog()
            return
        end
        local armed = nowSec()
        panel.clearArmed = armed
        drawPanel()
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(CLEAR_CONFIRM_SECONDS, function()
                if panel.clearArmed == armed then
                    panel.clearArmed = nil
                    if panel:IsShown() then drawPanel() end
                end
            end)
        end
    end)

    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then
            self.offset = max(0, (self.offset or 0) - 1)
        elseif self.more then
            self.offset = (self.offset or 0) + 1
        end
        drawPanel()
    end)
    panel:SetScript("OnHide", function(self) self.clearArmed = nil end)
    panel.rows = {}
    panel:Hide()
    inboxPanel = panel
    return panel
end

function ChatShield.ShowInboxPanel()
    local panel = ensureInboxPanel()
    if not panel then return end
    panel.offset = 0
    drawPanel()
    panel:Show()
end

function ChatShield.ToggleInboxPanel()
    if inboxPanel and inboxPanel:IsShown() then
        inboxPanel:Hide()
    else
        ChatShield.ShowInboxPanel()
    end
end

function ChatShield.RefreshInboxUI()
    if not isInboxOn() then
        if inboxPill then inboxPill:Hide() end
        if inboxPanel then inboxPanel:Hide() end
        return
    end
    if inboxPanel and inboxPanel:IsShown() then drawPanel() end
    local unread = ChatShield.UnreadCount()
    if unread <= 0 then
        if inboxPill then inboxPill:Hide() end
        return
    end
    local pill = ensureInboxUI()
    if not pill then return end
    pill.label:SetText(format(textL("whisperUnreadFmt", "Whispers (%d)"), unread))
    pill.label:SetTextColor(0.95, 0.82, 1.0)
    pill:Show()
end

local lineCache = {}
local lineCacheOrder = {}
local lineCacheHead = 0
local LINE_CACHE_MAX = 24

local function chatEventFilter(_, event, msg, author, _, _, _, _, _, _, _, lineID)
    if type(lineID) == "number" and not (issecretvalue and issecretvalue(lineID)) and lineID > 0 then
        local key = tostring(event) .. ":" .. tostring(lineID)
        local cached = lineCache[key]
        if cached ~= nil then return cached end
        local isSpam = ChatShield.ClassifySpam(event, msg, author) == true
        lineCacheHead = (lineCacheHead % LINE_CACHE_MAX) + 1
        local oldKey = lineCacheOrder[lineCacheHead]
        if oldKey then lineCache[oldKey] = nil end
        lineCacheOrder[lineCacheHead] = key
        lineCache[key] = isSpam
        if isSpam then blockedCount = blockedCount + 1 end
        return isSpam
    end
    local isSpam = ChatShield.ClassifySpam(event, msg, author)
    if isSpam then
        blockedCount = blockedCount + 1
        return true
    end
    return false
end

function ChatShield.InstallHooks()
    if hooksInstalled then return end
    local util = rawget(_G, "ChatFrameUtil")
    local addFilter = (type(util) == "table" and type(util.AddMessageEventFilter) == "function" and util.AddMessageEventFilter)
        or rawget(_G, "ChatFrame_AddMessageEventFilter")
    if type(addFilter) ~= "function" then return end
    hooksInstalled = true
    for _, ev in ipairs(PUBLIC_EVENTS) do pcall(addFilter, ev, chatEventFilter) end
    pcall(addFilter, "CHAT_MSG_WHISPER", chatEventFilter)
end

ChatShield.InstallHooks()

local evFrame = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
if evFrame then
    for _, ev in ipairs(WHISPER_EVENTS) do pcall(evFrame.RegisterEvent, evFrame, ev) end
    pcall(evFrame.RegisterEvent, evFrame, "CVAR_UPDATE")
    for _, ev in ipairs(REPLY_EVENTS) do pcall(evFrame.RegisterEvent, evFrame, ev) end
    evFrame:SetScript("OnEvent", function(_, ev, msg, author, ...)
        if ev == "CVAR_UPDATE" then
            if inboxPanel and inboxPanel:IsShown() then drawPanel() end
            return
        end
        local isBnet = ev == "CHAT_MSG_BN_WHISPER" or ev == "CHAT_MSG_BN_WHISPER_INFORM"
        if isBnet then author = bnetName(author, (select(11, ...))) end
        if ev == "CHAT_MSG_WHISPER_INFORM" or ev == "CHAT_MSG_BN_WHISPER_INFORM" then
            ChatShield.MarkSenderRead(author, isBnet)
            return
        end
        if ChatShield.ClassifySpam(ev, msg, author) then return end
        ChatShield.RecordWhisper(author, msg, isBnet)
    end)
end
