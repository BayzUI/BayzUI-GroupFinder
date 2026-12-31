local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall = type, pairs, ipairs, tonumber, tostring, pcall
local format = string.format

local PlayerNotes = {}
ns.PlayerNotes = PlayerNotes

local function tr(ko, en)
    local lang = (type(ns.GetActiveLang) == "function" and ns:GetActiveLang())
        or (type(GetLocale) == "function" and GetLocale()) or "enUS"
    return (lang == "koKR") and ko or en
end

local function fullUnitName(unit)
    if type(UnitName) ~= "function" then return nil end
    local ok, first, second = pcall(UnitName, unit)
    if not ok then return nil end
    first, second = ns.SafeString(first), ns.SafeString(second)
    if not first or first == "" then return nil end
    local realm = ns.SafeString(type(GetRealmName) == "function" and GetRealmName() or nil)
    if second and second ~= "" and second ~= realm then
        return first .. " " .. second
    end
    return first
end

local function normalizeKey(name)
    name = ns.SafeString(name)
    if not name then return nil end

    local base = name:gsub("%-[^%-]+$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if base == "" then return nil end
    return base:lower(), base
end

local function notesStore()
    if not ns.db then return nil end
    if type(ns.db.playerNotes) ~= "table" then ns.db.playerNotes = {} end
    return ns.db.playerNotes
end

function ns.SetPlayerNote(rawName, kind, classFile, reason, displayName)
    local store = notesStore()
    local key, clean = normalizeKey(displayName or rawName)
    if not (store and key) then return nil end
    kind = (kind == "ignore") and "ignore" or "watch"
    local rec = {
        key = key,
        name = clean,
        raw = ns.SafeString(rawName) or clean,
        kind = kind,
        class = ns.SafeString(classFile) or nil,
        reason = ns.SafeString(reason) or "",
        at = (type(time) == "function" and time()) or 0,
        stamp = (type(date) == "function" and date("%m-%d")) or "",
    }
    store[key] = rec
    if kind == "ignore" and type(ns.db.blocked) == "table" then
        ns.db.blocked[rec.raw] = true
        ns.db.blocked[clean] = true
    end
    return rec
end

function ns.RemovePlayerNote(rawName)
    local store = notesStore()
    local key = normalizeKey(rawName)
    if not (store and key) then return false end
    local prev = store[key]
    store[key] = nil
    if prev and type(ns.db.blocked) == "table" then
        if prev.raw then ns.db.blocked[prev.raw] = nil end
        if prev.name then ns.db.blocked[prev.name] = nil end
    end
    return prev ~= nil
end

function ns.GetPlayerNote(rawName)
    local store = notesStore()
    if not store then return nil end
    local key = normalizeKey(rawName)
    if not key then return nil end
    return store[key]
end

function ns.ListPlayerNotes(query)
    local store = notesStore()
    if not store then return {} end
    local q = type(query) == "string" and query:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    local out = {}
    for _, rec in pairs(store) do
        if type(rec) == "table" then
            if q == "" or tostring(rec.name or ""):lower():find(q, 1, true)
                or tostring(rec.reason or ""):lower():find(q, 1, true) then
                out[#out + 1] = rec
            end
        end
    end
    table.sort(out, function(a, b) return (a.at or 0) > (b.at or 0) end)
    return out
end

local alertedInGroup = {}
function PlayerNotes.CheckGroupRoster()
    local store = notesStore()
    if not store or not next(store) then return 0 end
    local inRaid = type(IsInRaid) == "function" and IsInRaid()
    local inGroup = type(IsInGroup) == "function" and IsInGroup()
    if not inRaid and not inGroup then
        for k in pairs(alertedInGroup) do alertedInGroup[k] = nil end
        return 0
    end
    local count = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 0
    local prefix = inRaid and "raid" or "party"
    local present, warnings = {}, 0
    for i = 1, count do
        local unit = prefix .. i
        local name = fullUnitName(unit)
        if name then
            local key = normalizeKey(name)
            if key then
                present[key] = true
                local note = store[key]
                if note and not alertedInGroup[key] then
                    alertedInGroup[key] = true
                    warnings = warnings + 1
                    local tag = note.kind == "ignore"
                        and (tr("|cffff5555[차단 대상 합류]|r", "|cffff5555[Ignored Player Joined]|r"))
                        or (tr("|cffffc244[주의 메모 대상 합류]|r", "|cffffc244[Watched Player Joined]|r"))
                    local msg = tag .. " " .. note.name .. (note.reason ~= "" and (" — " .. note.reason) or "")
                    if ns.Print then ns.Print(msg) end
                    if _G.UIErrorsFrame and type(_G.UIErrorsFrame.AddMessage) == "function" then
                        pcall(_G.UIErrorsFrame.AddMessage, _G.UIErrorsFrame, msg, 1, 0.45, 0.30)
                    end
                    if ns.db and ns.db.alertSound ~= false and type(PlaySound) == "function" then
                        pcall(PlaySound, 8959)
                    end
                end
            end
        end
    end
    for k in pairs(alertedInGroup) do
        if not present[k] then alertedInGroup[k] = nil end
    end
    return warnings
end

local chatAlertTimes = {}
local CHAT_ALERT_COOLDOWN = 120
local cachedRawKeywords, cachedKeywords = nil, nil

function PlayerNotes.CheckChatKeywords(message, sender)
    if not (ns.db and ns.db.alertAllChat ~= false) then return nil end
    local rawKeywords = ns.SafeString(ns.db.alertKeywords)
    if not rawKeywords or rawKeywords == "" then return nil end
    local msg = ns.SafeString(message)
    local author = ns.SafeString(sender)
    if not msg or msg == "" or not author then return nil end

    local selfName = fullUnitName("player")
    if selfName and normalizeKey(author) == normalizeKey(selfName) then return nil end
    if ns.GetPlayerNote(author) and ns.GetPlayerNote(author).kind == "ignore" then return nil end

    if rawKeywords ~= cachedRawKeywords then
        cachedRawKeywords = rawKeywords
        cachedKeywords = {}
        for entry in rawKeywords:gsub("，", ","):gmatch("[^,\r\n]+") do
            local kw = entry:gsub("^%s+", ""):gsub("%s+$", "")
            if kw ~= "" then
                cachedKeywords[#cachedKeywords + 1] = { raw = kw, low = kw:lower() }
            end
        end
    end
    if #cachedKeywords == 0 then return nil end

    local lower = msg:lower()
    local hits = {}
    for i = 1, #cachedKeywords do
        local entry = cachedKeywords[i]
        if lower:find(entry.low, 1, true) then
            hits[#hits + 1] = entry.raw
        end
    end
    if #hits == 0 then return nil end
    local now = (type(GetTime) == "function" and GetTime()) or 0
    local dedupeKey = tostring(normalizeKey(author) or author) .. "|" .. hits[1]:lower()
    if chatAlertTimes[dedupeKey] and (now - chatAlertTimes[dedupeKey]) < CHAT_ALERT_COOLDOWN then
        return nil
    end
    chatAlertTimes[dedupeKey] = now
    local hitLabel = table.concat(hits, ", ")
    local shortAuthor = author:gsub("%-[^%-]+$", "")
    if ns.Print then
        ns.Print(format("|cff7FD8B0[%s]|r |cffffd24d%s|r: %s", hitLabel, shortAuthor, msg:sub(1, 140)))
    end
    if ns.db.alertSound ~= false and type(PlaySound) == "function" then
        pcall(PlaySound, 8959)
    end
    return hitLabel
end

local evFrame = CreateFrame("Frame")
for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "CHAT_MSG_CHANNEL", "CHAT_MSG_YELL" }) do
    pcall(evFrame.RegisterEvent, evFrame, ev)
end
evFrame:SetScript("OnEvent", function(_, event, message, sender)
    if event == "GROUP_ROSTER_UPDATE" then
        PlayerNotes.CheckGroupRoster()
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    else
        -- The collector alerts for group posts itself, in the same frame: one message, one alert.
        local function check()
            if type(ns.KeywordAlerted) == "function" and ns.KeywordAlerted(sender) then return end
            PlayerNotes.CheckChatKeywords(message, sender)
        end
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then timer.After(0, check) else check() end
    end
end)
