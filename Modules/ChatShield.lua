local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget
local format, sort, min, max = string.format, table.sort, math.min, math.max

local ChatShield = {}
ns.ChatShield = ChatShield

local REPEAT_WINDOW = 90
local MAX_THREADS = 16
local MAX_SEEN_KEYS = 200

local PUBLIC_EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_YELL", "CHAT_MSG_SAY" }
local WHISPER_EVENTS = { "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }

local RMT_PATTERNS = {
    "g2g%.com", "eldorado%.gg", "buy%s+gold", "cheap%s+gold", "gold%s*4%s*sale",
    "골드%s*판매", "골드%s*삽니다", "현금%s*거래", "무통장", "계좌%s*이체",
}
local GROUP_REQ_WORDS = {
    "inv", "invite", "lfg", "dps", "tank", "heal", "healer", "초대", "신청", "파티", "탱", "힐", "딜", "지원",
}
local LAYER_BOT_WORDS = { inv = true, invite = true, layer = true, ["위상"] = true, ["레이어"] = true }

local recentPublic, recentCount = {}, 0
local threads = {}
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
    if item.isBnet and (gameMasks("battleTagNameMasking") or gameMasks("realIDNameMasking")) then
        return maskedName(item.raw)
    end
    return item.display or item.raw or ""
end

function ChatShield.ShownMessage(item)
    local text = item.lastMsg or ""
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

    -- 3) Automated layer-hop whisper spam when auto-host is disabled
    if event == "CHAT_MSG_WHISPER" then
        local trimmed = low:gsub("^%s+", ""):gsub("%s+$", "")
        if LAYER_BOT_WORDS[trimmed] and ns.db and ns.db.layerAutoHost == false then
            return true, "layerbot"
        end
        return false, nil
    end

    -- 4) Public channel/yell/say identical-line flood deduplication (within 90s)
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

function ChatShield.UnreadCount()
    local n = 0
    for _, t in pairs(threads) do
        if t.unread then n = n + 1 end
    end
    return n
end

function ChatShield.ListThreads()
    local out = {}
    for _, t in pairs(threads) do
        out[#out + 1] = t
    end
    sort(out, function(a, b)
        if a.unread ~= b.unread then return a.unread end
        if a.at ~= b.at then return a.at > b.at end
        return a.key < b.key
    end)
    return out
end

function ChatShield.MarkAllRead()
    for _, t in pairs(threads) do t.unread = false end
    ChatShield.RefreshInboxUI()
end

function ChatShield.RecordWhisper(author, msg, isBnet)
    if not isInboxOn() then return nil end
    local sAuthor = safeStr(author)
    local sMsg = safeStr(msg)
    if not sAuthor or not sMsg or sAuthor == "" then return nil end
    if isSelfAuthor(sAuthor) then return nil end
    local key = shortSender(sAuthor):lower()
    if key == "" then return nil end
    local now = nowSec()
    local rec = threads[key]
    if not rec then
        rec = { key = key, raw = sAuthor, count = 0 }
        threads[key] = rec
    end
    rec.raw = sAuthor
    rec.display = displaySender(sAuthor)
    rec.lastMsg = #sMsg > 70 and (sMsg:sub(1, 67) .. "...") or sMsg
    rec.isRequest = ChatShield.IsGroupRequest(sMsg)
    rec.isBnet = isBnet and true or false
    rec.at = now
    rec.unread = true
    rec.count = (rec.count or 0) + 1

    -- Enforce thread cap
    local list = ChatShield.ListThreads()
    if #list > MAX_THREADS then
        for i = MAX_THREADS + 1, #list do
            threads[list[i].key] = nil
        end
    end
    ChatShield.RefreshInboxUI()
    return rec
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
        if inboxPanel and inboxPanel:IsShown() then
            inboxPanel:Hide()
        else
            ChatShield.ShowInboxPanel()
        end
    end)
    pill:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            pcall(self.SetBackdropBorderColor, self, 0.94, 0.68, 1.0, 1.0)
        end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(textL("whisperTipTitle", "Whispers & Group Requests"), 0.88, 0.64, 1.0)
        local list = ChatShield.ListThreads()
        local shown = min(4, #list)
        for i = 1, shown do
            local it = list[i]
            local prefix = it.unread and "• " or ""
            GameTooltip:AddLine(prefix .. ChatShield.ShownName(it) .. ": " .. ChatShield.ShownMessage(it),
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

local function ensureInboxPanel()
    if inboxPanel then return inboxPanel end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local ok, panel = pcall(CreateFrame, "Frame", "BayzUIWhisperInboxPanel", UIParent, "BackdropTemplate")
    if not ok or not panel then ok, panel = pcall(CreateFrame, "Frame", "BayzUIWhisperInboxPanel", UIParent) end
    if not ok or not panel then return nil end
    panel:SetSize(300, 180)
    panel:SetPoint("BOTTOMLEFT", inboxPill or UIParent, "TOPLEFT", 0, 6)
    panel:SetFrameStrata("DIALOG")
    if panel.SetBackdrop then
        pcall(panel.SetBackdrop, panel, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pcall(panel.SetBackdropColor, panel, 0.07, 0.09, 0.12, 0.96)
        pcall(panel.SetBackdropBorderColor, panel, 0.40, 0.30, 0.56, 0.95)
    end
    local hdr = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hdr:SetPoint("TOPLEFT", 10, -8)
    hdr:SetText(textL("whisperInboxTitle", "Whispers & Group Requests"))
    hdr:SetTextColor(0.84, 0.62, 1.0)
    local clearBtn = CreateFrame("Button", nil, panel)
    clearBtn:SetSize(64, 16)
    clearBtn:SetPoint("TOPRIGHT", -8, -7)
    local cf = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cf:SetPoint("RIGHT")
    cf:SetText(textL("whisperMarkRead", "Mark read"))
    clearBtn:SetScript("OnClick", function()
        ChatShield.MarkAllRead()
        panel:Hide()
    end)
    clearBtn:SetScript("OnEnter", function(self)
        cf:SetTextColor(1.0, 0.88, 0.45)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(textL("whisperMarkRead", "Mark read"), 0.88, 0.64, 1.0)
        GameTooltip:AddLine(textL("whisperMarkReadTip", "Marks all unread whispers as read and closes the inbox."), 0.92, 0.95, 0.98, true)
        GameTooltip:Show()
    end)
    clearBtn:SetScript("OnLeave", function(self)
        cf:SetTextColor(1, 1, 1)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    panel.rows = {}
    for i = 1, 6 do
        local row = CreateFrame("Button", nil, panel)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 8, -28 - (i - 1) * 24)
        row:SetPoint("TOPRIGHT", -8, -28 - (i - 1) * 24)
        local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", 2, 0)
        txt:SetPoint("RIGHT", -2, 0)
        if txt.SetJustifyH then txt:SetJustifyH("LEFT") end
        if txt.SetWordWrap then txt:SetWordWrap(false) end
        row.text = txt
        panel.rows[i] = row
    end
    panel:Hide()
    inboxPanel = panel
    return panel
end

function ChatShield.ShowInboxPanel()
    local panel = ensureInboxPanel()
    if not panel then return end
    local list = ChatShield.ListThreads()
    local shown = min(6, #list)
    panel:SetHeight(max(60, 34 + shown * 24))
    for i = 1, 6 do
        local row = panel.rows[i]
        local item = list[i]
        if item then
            local tag = item.isRequest and (textL("whisperReqTag", "[LFG] ") or "[LFG] ") or ""
            local prefix = item.unread and "• " or ""
            row.text:SetText(prefix .. tag .. ChatShield.ShownName(item) .. ": " .. ChatShield.ShownMessage(item))
            row.text:SetTextColor(item.unread and 0.96 or 0.68, item.unread and 0.88 or 0.72, item.unread and 1.0 or 0.78)
            row:SetScript("OnClick", function()
                item.unread = false
                ChatShield.RefreshInboxUI()
                if not item.isBnet then
                    local util = rawget(_G, "ChatFrameUtil")
                    local sendTell = (type(util) == "table" and type(util.SendTell) == "function" and util.SendTell)
                        or rawget(_G, "ChatFrame_SendTell")
                    if type(sendTell) == "function" then pcall(sendTell, item.raw) end
                end
            end)
            row:SetScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(ChatShield.ShownName(item), 0.88, 0.64, 1.0)
                if item.lastMsg and item.lastMsg ~= "" then
                    GameTooltip:AddLine(ChatShield.ShownMessage(item), 0.94, 0.96, 0.98, true)
                end
                GameTooltip:AddLine(textL("whisperRowTip", "Click: Reply by whisper"), 1.0, 0.84, 0.30)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            row:Show()
        else
            row:Hide()
        end
    end
    panel:Show()
end

function ChatShield.RefreshInboxUI()
    if not isInboxOn() then
        if inboxPill then inboxPill:Hide() end
        if inboxPanel then inboxPanel:Hide() end
        return
    end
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
    evFrame:SetScript("OnEvent", function(_, ev, msg, author)
        if ev == "CVAR_UPDATE" then
            if inboxPanel and inboxPanel:IsShown() then ChatShield.ShowInboxPanel() end
            return
        end
        if ChatShield.ClassifySpam(ev, msg, author) then return end
        ChatShield.RecordWhisper(author, msg, ev == "CHAT_MSG_BN_WHISPER")
    end)
end
