local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall = type, pairs, ipairs, tonumber, tostring, pcall
local format, floor = string.format, math.floor

local LayerAndNotes = {}
ns.LayerAndNotes = LayerAndNotes

local LAYER_PREFIX = "BZGF_LYR"
local SHARE_CHANNEL_NAME = "bayzdata26"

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
function LayerAndNotes.CheckGroupRoster()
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

function LayerAndNotes.CheckChatKeywords(message, sender)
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

local CFG = {
    ZONE_CAP_MAX = 10,
    ZONE_CAP_WINDOW = 3600,
    LAYER_STALE_SEC = 600,
    STALE_GUID_SEC = 3.5,
    VOTE_WINDOW_SEC = 15,
    SWAP_TIMEOUT = 12,
    JOIN_CHECK_DELAY = 3.2,
    AUTO_LEAVE_DELAY = 3.5,
    SHIFT_FALLBACK_LEAVE = 6.0,
    BOUNCE_WINDOW = 10,
    SAME_SHARD_HOLD = 300,
    LATE_INVITE_GUARD = 30,
    HOST_INVITE_LOCK = 10,
    HOST_POST_LEAVE_CD = 3,
    HOST_POST_COMBAT_CD = 2,
    HOST_POST_SWAP_CD = 20,
    HOST_GUEST_TIMEOUT = 14,
    HOST_RATE_CAP = 6,
    HOST_RATE_WINDOW = 600,
    FFA_RESTORE_WINDOW = 60,
    PONG_COOLDOWN = 60,
    PONG_JITTER_MIN = 0.2,
    PONG_JITTER_MAX = 1.5,
    PONG_SOFT_PEER_CAP = 8,
    WHISPER_FALLBACK_MAX = 8,
    CAMP_AURAS = {
        [1229739] = true,
        [429959] = true,
        [429960] = true,
        [1331671] = true,
    },
}

local ST = {
    layerID = nil,
    serverID = nil,
    instanceID = nil,
    zoneID = 0,
    observedAt = 0,
    shardTransferredAt = 0,
    seenGuids = {},
    seenGuidCount = 0,
    staleGuids = {},
    candLayer = nil,
    candGuid = nil,
    candAt = 0,
    evictAt = 0,
    visitedLayers = {},
    sameShardHosts = {},
    peerLayers = {},
    claimedRequesters = {},
    lastPongTo = {},
    pendingSwap = nil,
    recentSwapDoneAt = 0,
    recentSwapHosts = {},
    recentLeaveAt = 0,
    recentLeaveZone = 0,
    lastPingAt = 0,
    prefixRegistered = false,
    channelAddonRefused = false,
    zoneCapRefused = {},
    lastRecordedMoveAt = 0,
}

local HOST = {
    lockUntil = 0,
    postCombatUntil = 0,
    postSwapUntil = 0,
    activeSession = nil,
    wasGrouped = false,
    inviteTimes = {},
    ffaActive = false,
    ffaSetAt = 0,
    lootBlocked = false,
}

local function getShare()
    local s = _G.BayzUI_Share
    return type(s) == "table" and s or nil
end

local function isShareBusy()
    local s = getShare()
    if s and type(s.ShareBusy) == "function" then
        local ok, busy = pcall(s.ShareBusy)
        if ok and not ns.IsSecret(busy) and busy == true then return true end
    end
    return false
end

local function canUseShareChannel()
    local s = getShare()
    if not s then return true end
    if type(s.IsEnabled) == "function" then
        local ok, enabled = pcall(s.IsEnabled)
        if ok and not ns.IsSecret(enabled) and enabled == false then return false end
    end
    if type(s.UsesChannel) == "function" then
        local ok, uses = pcall(s.UsesChannel)
        if ok and not ns.IsSecret(uses) and uses == false then return false end
    end
    if isShareBusy() then return false end
    return true
end

local function nowSec()
    return (type(GetTime) == "function" and GetTime()) or 0
end

local function epochNow()
    if type(time) == "function" then
        local ok, t = pcall(time)
        if ok and type(t) == "number" and not ns.IsSecret(t) and t > 0 then return t end
    end
    return floor(nowSec())
end

local function ensureAddonPrefix()
    if ST.prefixRegistered then return true end
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        local ok = pcall(C_ChatInfo.RegisterAddonMessagePrefix, LAYER_PREFIX)
        if ok then ST.prefixRegistered = true end
    end
    return ST.prefixRegistered
end

local function resolveZoneMapID(unit)
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function") then return 0 end
    local ok, m = pcall(C_Map.GetBestMapForUnit, unit or "player")
    if not (ok and type(m) == "number" and not ns.IsSecret(m) and m > 0) then return 0 end
    if type(C_Map.GetMapInfo) ~= "function" then return m end
    local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
    local cur = m
    for _ = 1, 8 do
        local okI, info = pcall(C_Map.GetMapInfo, cur)
        if not (okI and type(info) == "table") then break end
        if info.mapType == zoneType then return cur end
        if not info.parentMapID or info.parentMapID == 0 or info.parentMapID == cur then break end
        if type(info.mapType) == "number" and info.mapType < zoneType then break end
        cur = info.parentMapID
    end
    return m
end

local function preferredLanguageKey()
    if C_AccountServices and type(C_AccountServices.GetPreferredPlaySettings) == "function" then
        local ok, prefs = pcall(C_AccountServices.GetPreferredPlaySettings)
        if ok and type(prefs) == "table" and not ns.IsSecret(prefs) then
            local loc = ns.SafeString(prefs.language) or ns.SafeString(prefs.locale)
            if loc and loc ~= "" then return loc end
        end
    end
    return ""
end

local function shareChannelId()
    if type(GetChannelName) ~= "function" then return nil end
    local ok, id = pcall(GetChannelName, SHARE_CHANNEL_NAME)
    if ok and type(id) == "number" and not ns.IsSecret(id) and id > 0 then
        return id
    end
    return nil
end

local function isAddonSendOk(res)
    return res == nil or res == true or res == 0
end

local function isOutgoingAddonRestricted()
    if C_ChatInfo and type(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted) == "function" then
        local ok, restricted = pcall(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
        if ok and not ns.IsSecret(restricted) and restricted == true then return true end
    end
    return false
end

local function sendAddon(payload, dist, target)
    ensureAddonPrefix()
    if isOutgoingAddonRestricted() then return false end
    local s = getShare()
    if s and type(s.SendAddonThrottled) == "function" then
        local ok, res = pcall(s.SendAddonThrottled, LAYER_PREFIX, payload, dist, target)
        if ok then
            if dist == "CHANNEL" and type(res) == "number" and (res == 4 or res == 7) then
                ST.channelAddonRefused = true
            elseif dist == "CHANNEL" and isAddonSendOk(res) then
                ST.channelAddonRefused = false
            end
            return isAddonSendOk(res)
        end
    end
    if not (C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function") then return false end
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, LAYER_PREFIX, payload, dist, target)
    if not ok then return false end
    if dist == "CHANNEL" then
        if type(res) == "number" and (res == 4 or res == 7) then
            ST.channelAddonRefused = true
        elseif isAddonSendOk(res) then
            ST.channelAddonRefused = false
        end
    end
    return isAddonSendOk(res)
end

local function prunePeers()
    local now = nowSec()
    for k, rec in pairs(ST.peerLayers) do
        if (now - (rec.seenAt or 0)) > 180 then ST.peerLayers[k] = nil end
    end
    for k, exp in pairs(ST.sameShardHosts) do
        if exp <= now then ST.sameShardHosts[k] = nil end
    end
    for k, exp in pairs(ST.recentSwapHosts) do
        if exp <= now then ST.recentSwapHosts[k] = nil end
    end
end

local function sendWhisperFallback(payload)
    if isShareBusy() then return false end
    prunePeers()
    local myZone = resolveZoneMapID("player")
    local myInst = ST.instanceID
    local candidates = {}
    for k, rec in pairs(ST.peerLayers) do
        if rec.name and not ST.sameShardHosts[k] then
            local note = ns.GetPlayerNote and ns.GetPlayerNote(rec.name)
            if not (note and note.kind == "ignore") then
                if not (myInst and rec.instID and rec.instID ~= myInst) then
                    local diffLayer = (rec.layer and rec.layer > 0 and rec.layer ~= ST.layerID) and 1 or 0
                    local sameZone = (myZone > 0 and rec.zoneID and rec.zoneID == myZone) and 1 or 0
                    candidates[#candidates + 1] = {
                        name = rec.name,
                        score = diffLayer * 4 + sameZone * 2,
                        seenAt = rec.seenAt or 0,
                    }
                end
            end
        end
    end
    if #candidates == 0 then return false end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.seenAt ~= b.seenAt then return a.seenAt > b.seenAt end
        return a.name < b.name
    end)
    local sentAny = false
    local limit = math.min(#candidates, CFG.WHISPER_FALLBACK_MAX)
    for i = 1, limit do
        if sendAddon(payload, "WHISPER", candidates[i].name) then
            sentAny = true
        end
    end
    return sentAny
end

local function sendSilent(payload, targetWhisper, allowPeerFallback)
    if targetWhisper then
        if isShareBusy() then return false end
        return sendAddon(payload, "WHISPER", targetWhisper)
    end
    local chanSent, guildSent = false, false
    if canUseShareChannel() then
        local chanId = shareChannelId()
        if chanId and sendAddon(payload, "CHANNEL", chanId) then
            chanSent = true
        end
    end
    if type(IsInGuild) == "function" and IsInGuild() then
        if sendAddon(payload, "GUILD") then
            guildSent = true
        end
    end
    local whisperSent = false
    if allowPeerFallback and (not chanSent or ST.channelAddonRefused) then
        whisperSent = sendWhisperFallback(payload)
    end
    return chanSent or guildSent or whisperSent
end

function LayerAndNotes.ParseLayerFromGUID(guid)
    guid = ns.SafeString(guid)
    if not guid then return nil end
    local kind, _, serverID, instanceID, zoneUID = guid:match("^(%a+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-")
    if (kind == "Creature" or kind == "Vehicle" or kind == "GameObject") and zoneUID then
        local z = tonumber(zoneUID)
        if z and z > 0 then
            return z, tonumber(instanceID), tonumber(serverID)
        end
    end
    return nil
end

local function charMovesKey()
    local name = fullUnitName("player")
    return (name and normalizeKey(name)) or "default"
end

local function getZoneMovesList(zoneID, create)
    if not ns.db then return nil end
    if type(ns.db.layerZoneMoves) ~= "table" then
        if not create then return nil end
        ns.db.layerZoneMoves = {}
    end
    local ck = charMovesKey()
    local byZone = ns.db.layerZoneMoves[ck]
    if type(byZone) ~= "table" then
        if not create then return nil end
        byZone = {}
        ns.db.layerZoneMoves[ck] = byZone
    end
    local zk = tostring(zoneID or 0)
    local list = byZone[zk]
    if type(list) ~= "table" then
        if not create then return nil end
        list = {}
        byZone[zk] = list
    end
    local cutoff = epochNow() - CFG.ZONE_CAP_WINDOW
    local w = 1
    for r = 1, #list do
        local ts = tonumber(list[r])
        if ts and ts > cutoff then
            list[w] = ts
            w = w + 1
        end
    end
    for i = w, #list do list[i] = nil end
    if #list == 0 and not create then
        byZone[zk] = nil
        return nil
    end
    return list
end

local function pruneAllZoneMoves()
    if not (ns.db and type(ns.db.layerZoneMoves) == "table") then return end
    local cutoff = epochNow() - CFG.ZONE_CAP_WINDOW
    for ck, byZone in pairs(ns.db.layerZoneMoves) do
        if type(byZone) == "table" then
            local keepChar = false
            for zk, list in pairs(byZone) do
                if type(list) == "table" then
                    local w = 1
                    for r = 1, #list do
                        local ts = tonumber(list[r])
                        if ts and ts > cutoff then
                            list[w] = ts
                            w = w + 1
                        end
                    end
                    for i = w, #list do list[i] = nil end
                    if #list == 0 then byZone[zk] = nil else keepChar = true end
                else
                    byZone[zk] = nil
                end
            end
            if not keepChar then ns.db.layerZoneMoves[ck] = nil end
        else
            ns.db.layerZoneMoves[ck] = nil
        end
    end
end

local function recordZoneSwapMove(zoneID)
    local now = nowSec()
    if ST.lastRecordedMoveAt > 0 and now >= ST.lastRecordedMoveAt and (now - ST.lastRecordedMoveAt) < 5 then
        return
    end
    ST.lastRecordedMoveAt = now
    local z = (zoneID and zoneID > 0) and zoneID or resolveZoneMapID("player")
    local list = getZoneMovesList(z, true)
    if list then
        list[#list + 1] = epochNow()
    end
    ST.zoneCapRefused[z] = nil
end

local function getZoneCapInfo(zoneID)
    local z = (zoneID and zoneID > 0) and zoneID or resolveZoneMapID("player")
    local list = getZoneMovesList(z, false)
    local used = list and #list or 0
    local waitLeft = 0
    if used >= CFG.ZONE_CAP_MAX and list and list[1] then
        waitLeft = math.max(1, floor((list[1] + CFG.ZONE_CAP_WINDOW) - epochNow()))
    else
        local refusedUntil = ST.zoneCapRefused[z]
        if refusedUntil and refusedUntil > nowSec() then
            waitLeft = math.max(1, floor(refusedUntil - nowSec()))
        end
    end
    return used, CFG.ZONE_CAP_MAX, waitLeft
end

local function getEvictRemaining()
    if ST.evictAt <= 0 then return 0 end
    local rem = floor(ST.evictAt - nowSec())
    if rem <= 0 then
        ST.evictAt = 0
        return 0
    end
    return rem
end

local function isGrouped()
    if type(IsInRaid) == "function" then
        local ok, r = pcall(IsInRaid)
        if ok and not ns.IsSecret(r) and r then return true end
    end
    if type(IsInGroup) == "function" then
        local ok, g = pcall(IsInGroup)
        if ok and not ns.IsSecret(g) and g then return true end
        local home = rawget(_G, "LE_PARTY_CATEGORY_HOME")
        if home then
            local okH, gH = pcall(IsInGroup, home)
            if okH and not ns.IsSecret(gH) and gH then return true end
        end
        local inst = rawget(_G, "LE_PARTY_CATEGORY_INSTANCE")
        if inst then
            local okI, gI = pcall(IsInGroup, inst)
            if okI and not ns.IsSecret(gI) and gI then return true end
        end
    end
    if type(GetNumGroupMembers) == "function" then
        local ok, n = pcall(GetNumGroupMembers)
        if ok and type(n) == "number" and not ns.IsSecret(n) and n > 0 then return true end
    end
    if type(GetNumSubgroupMembers) == "function" then
        local ok, n = pcall(GetNumSubgroupMembers)
        if ok and type(n) == "number" and not ns.IsSecret(n) and n > 0 then return true end
    end
    return false
end

local function finishSwapPartyLeave(reasonMsg, keepParty)
    local sw = ST.pendingSwap
    if not sw then return end
    ST.pendingSwap = nil
    local now = nowSec()
    ST.recentSwapDoneAt = now
    if sw.transferred then
        ST.recentLeaveAt = now
        ST.recentLeaveZone = resolveZoneMapID("player")
    end
    if C_Timer and type(C_Timer.After) == "function" then
        HOST.postSwapUntil = now + CFG.HOST_POST_SWAP_CD
    end
    if not keepParty and sw.phase == "shifting" and isGrouped() then
        local leave = (C_PartyInfo and C_PartyInfo.LeaveParty) or _G.LeaveParty
        if type(leave) == "function" then pcall(leave) end
    end
    if reasonMsg and ns.Print then ns.Print(reasonMsg) end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
end

local function isInRestrictedInstance()
    if type(IsInInstance) == "function" then
        local ok, inInst, instType = pcall(IsInInstance)
        if ok and not ns.IsSecret(inInst) and inInst then return true end
        if ok and type(instType) == "string" and not ns.IsSecret(instType) and instType ~= "" and instType ~= "none" then
            return true
        end
    end
    return false
end

local function currentContinentID()
    if type(GetInstanceInfo) == "function" then
        local ok, _, instType, _, _, _, _, _, instID = pcall(GetInstanceInfo)
        if ok and type(instID) == "number" and not ns.IsSecret(instID) then
            if type(instType) == "string" and instType ~= "" and instType ~= "none" then
                return nil
            end
            return instID
        end
    end
    return nil
end

local function isCampingOrSleeping()
    if not (C_UnitAuras and type(C_UnitAuras.GetAuraDataByIndex) == "function") then return false end
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not aura then break end
        local sid = type(aura) == "table" and aura.spellId
        if type(sid) == "number" and not ns.IsSecret(sid) and CFG.CAMP_AURAS[sid] then
            return true
        end
    end
    return false
end

local function hasActiveQueueOrListing()
    if C_LFGList and type(C_LFGList.HasActiveEntryInfo) == "function" then
        local ok, active = pcall(C_LFGList.HasActiveEntryInfo)
        if ok and not ns.IsSecret(active) and active then return true end
    end
    if type(GetLFGMode) == "function" then
        local maxCat = tonumber(rawget(_G, "NUM_LE_LFG_CATEGORYS")) or 4
        for cat = 1, maxCat do
            local ok, mode = pcall(GetLFGMode, cat)
            if ok and type(mode) == "string" and not ns.IsSecret(mode)
                and (mode == "queued" or mode == "listed" or mode == "rolecheck" or mode == "proposal") then
                return true
            end
        end
    end
    if type(GetBattlefieldStatus) == "function" then
        local maxBG = (type(GetMaxBattlefieldID) == "function" and tonumber(GetMaxBattlefieldID())) or 3
        for i = 1, maxBG do
            local ok, status = pcall(GetBattlefieldStatus, i)
            if ok and type(status) == "string" and not ns.IsSecret(status)
                and (status == "queued" or status == "confirm" or status == "active") then
                return true
            end
        end
    end
    return false
end

local function isTradeWindowOpen()
    local tf = rawget(_G, "TradeFrame")
    if type(tf) == "table" and type(tf.IsShown) == "function" then
        local ok, shown = pcall(tf.IsShown, tf)
        if ok and not ns.IsSecret(shown) and shown then return true end
    end
    return false
end

local function isHostRateLimited(now)
    local cutoff = now - CFG.HOST_RATE_WINDOW
    local list = HOST.inviteTimes
    local w = 1
    for r = 1, #list do
        if list[r] > cutoff then
            list[w] = list[r]
            w = w + 1
        end
    end
    for i = w, #list do list[i] = nil end
    return #list >= CFG.HOST_RATE_CAP
end

local function setLootMethodSafe(kind)
    if HOST.lootBlocked then return false end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return false end
    if type(UnitIsGroupLeader) == "function" then
        local okL, leader = pcall(UnitIsGroupLeader, "player")
        if okL and not ns.IsSecret(leader) and not leader then return false end
    end
    if C_PartyInfo and type(C_PartyInfo.SetLootMethod) == "function" then
        local enumTbl = Enum and Enum.LootMethod
        local val = enumTbl and (kind == "ffa" and enumTbl.Freeforall or enumTbl.Group)
        if val ~= nil then
            return pcall(C_PartyInfo.SetLootMethod, val)
        end
    end
    if type(SetLootMethod) == "function" then
        return pcall(SetLootMethod, kind == "ffa" and "freeforall" or "group")
    end
    return false
end

local function applyHostFreeForAllLoot()
    if setLootMethodSafe("ffa") then
        HOST.ffaActive = true
        HOST.ffaSetAt = nowSec()
    end
end

local function restoreGroupLootIfNeeded()
    if not HOST.ffaActive then return end
    local now = nowSec()
    HOST.ffaActive = false
    if (now - HOST.ffaSetAt) > CFG.FFA_RESTORE_WINDOW then return end
    setLootMethodSafe("group")
end

local function scanVisibleNameplatesForLayer()
    if isInRestrictedInstance() then return nil end
    if C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for i = 1, #plates do
                local plate = plates[i]
                local unit = type(plate) == "table" and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
                if type(unit) == "string" and unit ~= "" then
                    local z = LayerAndNotes.ObserveUnit(unit)
                    if z and not ST.pendingSwap then return z end
                end
            end
        end
    end
    if ST.pendingSwap and ST.pendingSwap.phase == "shifting" then
        LayerAndNotes.ObserveUnit("party1target")
    end
    return ST.layerID
end

local function scheduleSwapSettleLeave(sw, msg)
    local keepParty = (ns.db and ns.db.layerAutoLeave == false) and true or false
    if keepParty then
        finishSwapPartyLeave(tr("위상 이동 완료! (설정: 자동 탈퇴 꺼짐 — 파티 유지)",
            "Layer swapped! (Auto-leave is off — staying in party.)"), true)
        return
    end
    if not (C_Timer and type(C_Timer.After) == "function") then
        finishSwapPartyLeave(msg, false)
        return
    end
    local tok = sw.token
    local now = nowSec()
    local anchorAt = sw.joinedAt or sw.acceptedAt or now
    local wait = math.max(0.5, CFG.AUTO_LEAVE_DELAY - (now - anchorAt))
    sw.leaveScheduled = true
    sw.statusText = tr("위상 이동 확인됨 · 안정화 후 임시 파티 자동 탈퇴...",
        "Shard transfer confirmed · leaving temporary party shortly...")
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    C_Timer.After(wait, function()
        if ST.pendingSwap and ST.pendingSwap.token == tok then
            finishSwapPartyLeave(msg, false)
        end
    end)
end

function LayerAndNotes.ObserveUnit(unit)
    if isInRestrictedInstance() then return nil end
    if type(UnitPlayerControlled) == "function" then
        local okP, pc = pcall(UnitPlayerControlled, unit)
        if okP and not ns.IsSecret(pc) and pc == true then return nil end
    end
    if type(UnitGUID) ~= "function" then return nil end
    local ok, rawGuid = pcall(UnitGUID, unit)
    if not ok then return nil end
    local guid = ns.SafeString(rawGuid)
    if not guid then return nil end
    local now = nowSec()
    local staleUntil = ST.staleGuids[guid]
    if staleUntil then
        if staleUntil > now then return nil end
        ST.staleGuids[guid] = nil
    end

    local z, instID, srvID = LayerAndNotes.ParseLayerFromGUID(guid)
    if not z then return nil end

    if not ST.seenGuids[guid] then
        ST.seenGuidCount = ST.seenGuidCount + 1
        if ST.seenGuidCount > 80 then
            ST.seenGuids = {}
            ST.seenGuidCount = 1
        end
    end
    ST.seenGuids[guid] = now

    local curZone = resolveZoneMapID("player")
    local prev = ST.layerID
    local inActiveShift = (ST.pendingSwap and ST.pendingSwap.phase == "shifting") and true or false
    local recentShard = (ST.shardTransferredAt > 0 and (now - ST.shardTransferredAt) <= 15)
    local zoneChanged = (curZone > 0 and ST.zoneID > 0 and curZone ~= ST.zoneID)

    if prev ~= nil and prev ~= z and not inActiveShift and not recentShard and not zoneChanged then
        if ST.candLayer == z and ST.candGuid ~= guid and (now - ST.candAt) <= CFG.VOTE_WINDOW_SEC then
            ST.candLayer, ST.candGuid, ST.candAt = nil, nil, 0
        else
            ST.candLayer, ST.candGuid, ST.candAt = z, guid, now
            return nil
        end
    else
        ST.candLayer, ST.candGuid, ST.candAt = nil, nil, 0
    end

    ST.layerID = z
    if curZone > 0 then ST.zoneID = curZone end
    if instID and instID >= 0 then ST.instanceID = instID end
    if srvID and srvID > 0 then ST.serverID = srvID end
    ST.observedAt = now
    ST.visitedLayers[z] = now

    local share = getShare()
    if share and type(share.SetCurrentLayer) == "function" and (prev ~= z or not LayerAndNotes._layerShared) then
        LayerAndNotes._layerShared = true
        pcall(share.SetCurrentLayer, z)
    end

    if inActiveShift and ST.pendingSwap.fromLayer and z ~= ST.pendingSwap.fromLayer then
        local sw = ST.pendingSwap
        if not sw.transferred then
            sw.transferred = true
            recordZoneSwapMove(curZone)
        end
        if not sw.leaveScheduled then
            local msg = tr(
                format("위상 이동 완료! (#%d → #%d) 임시 파티에서 자동 탈퇴했습니다.", sw.fromLayer, z),
                format("Layer swapped! (#%d -> #%d) Left temporary swap party.", sw.fromLayer, z))
            scheduleSwapSettleLeave(sw, msg)
        end
    end
    return z
end

function LayerAndNotes.CountOtherLayerPeers()
    prunePeers()
    local total, other = 0, 0
    for _, rec in pairs(ST.peerLayers) do
        total = total + 1
        if rec.layer and rec.layer > 0 and rec.layer ~= ST.layerID then
            other = other + 1
        end
    end
    return other, total
end

function ns.CurrentLayerInfo()
    local used, capMax, waitLeft = getZoneCapInfo()
    local evictLeft = getEvictRemaining()
    return ST.layerID, waitLeft, ST.observedAt, used, capMax, evictLeft
end

function ns.GetLayerSwapStatus()
    local other, total = LayerAndNotes.CountOtherLayerPeers()
    local hasChan = canUseShareChannel() and (shareChannelId() ~= nil) and not ST.channelAddonRefused or false
    local inGuild = type(IsInGuild) == "function" and IsInGuild() or false
    local used, capMax, waitLeft = getZoneCapInfo()
    local evictLeft = getEvictRemaining()
    local sameShardCount = 0
    for _ in pairs(ST.sameShardHosts) do sameShardCount = sameShardCount + 1 end
    return {
        active = ST.pendingSwap ~= nil,
        phase = ST.pendingSwap and ST.pendingSwap.phase or nil,
        statusText = ST.pendingSwap and ST.pendingSwap.statusText or nil,
        otherPeers = other,
        totalPeers = total,
        connected = hasChan or inGuild or total > 0,
        hasShareChannel = hasChan,
        channelRestricted = ST.channelAddonRefused,
        zoneUsed = used,
        zoneCap = capMax,
        capWaitLeft = waitLeft,
        evictLeft = evictLeft,
        sameShardCount = sameShardCount,
    }
end

function ns.PingLayerPeers(force)
    local now = nowSec()
    if not force and (now - ST.lastPingAt) < 15 then return false end
    ST.lastPingAt = now
    local instPart = ST.instanceID ~= nil and tostring(ST.instanceID) or ""
    return sendSilent(format("PING|%d|%d|%s|%s", ST.layerID or 0, resolveZoneMapID("player"), instPart, preferredLanguageKey()))
end

local function getHostBlockReason()
    if ns.db and ns.db.layerAutoHost == false then return "off" end
    if ST.pendingSwap then return "swapping" end
    if isGrouped() then return "group" end
    if isInRestrictedInstance() then return "instance" end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return "combat" end
    if type(UnitAffectingCombat) == "function" and UnitAffectingCombat("player") then return "combat" end
    if type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("player") then return "dead" end
    if type(UnitIsAFK) == "function" then
        local ok, afk = pcall(UnitIsAFK, "player")
        if ok and not ns.IsSecret(afk) and afk then return "afk" end
    end
    if type(UnitIsDND) == "function" then
        local ok, dnd = pcall(UnitIsDND, "player")
        if ok and not ns.IsSecret(dnd) and dnd then return "afk" end
    end
    if type(UnitOnTaxi) == "function" then
        local ok, taxi = pcall(UnitOnTaxi, "player")
        if ok and not ns.IsSecret(taxi) and taxi then return "taxi" end
    end
    if isCampingOrSleeping() then return "camp" end
    if getEvictRemaining() > 0 then return "evict" end
    if hasActiveQueueOrListing() then return "lfg" end
    if isTradeWindowOpen() then return "trade" end
    if not ST.layerID or ST.layerID <= 0 then return "nolayer" end
    local now = nowSec()
    if ST.observedAt > 0 and now > 0 and (now - ST.observedAt) > CFG.LAYER_STALE_SEC then return "stale" end
    local curInst = currentContinentID()
    if curInst and ST.instanceID and curInst ~= ST.instanceID then return "stale" end
    if isHostRateLimited(now) then return "ratecap" end
    if HOST.lockUntil > now or HOST.postCombatUntil > now or HOST.postSwapUntil > now then return "busy" end
    return nil
end

local function canHostLayerSwap()
    return getHostBlockReason() == nil
end
LayerAndNotes.GetHostBlockReason = getHostBlockReason
LayerAndNotes.CanHostLayerSwap = canHostLayerSwap

function ns.GetLayerHostStatus()
    local enabled = not (ns.db and ns.db.layerAutoHost == false)
    local reason = getHostBlockReason()
    return enabled, (reason == nil), reason
end

local function buildAvoidCSV()
    local now = nowSec()
    local list = {}
    for lid, at in pairs(ST.visitedLayers) do
        if (now - at) < 900 and lid ~= ST.layerID then
            list[#list + 1] = tostring(lid)
            if #list >= 5 then break end
        end
    end
    return table.concat(list, ",")
end

function ns.CancelLayerSwap(quiet)
    if not ST.pendingSwap then return false end
    ST.pendingSwap = nil
    if not quiet and ns.Print then
        ns.Print(tr("자동 위상 이동 요청을 취소했습니다.", "Layer swap request cancelled."))
    end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    return true
end

function ns.RequestLayerSwap()
    if ST.pendingSwap then
        return ns.CancelLayerSwap(false)
    end
    if (type(InCombatLockdown) == "function" and InCombatLockdown())
        or (type(UnitAffectingCombat) == "function" and UnitAffectingCombat("player")) then
        if ns.Print then ns.Print(tr("전투 중에는 위상 이동을 요청할 수 없습니다.", "Cannot request layer swap during combat.")) end
        return false
    end
    if isInRestrictedInstance() then
        if ns.Print then ns.Print(tr("인스턴스 안에서는 위상 이동을 할 수 없습니다.", "Cannot swap layers inside an instance.")) end
        return false
    end
    if isGrouped() then
        if ns.Print then ns.Print(tr("파티·공격대를 먼저 탈퇴한 뒤 위상 이동을 눌러 주세요.", "Leave your current group before requesting a layer swap.")) end
        return false
    end
    if type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("player") then
        if ns.Print then ns.Print(tr("사망·유령 상태에서는 위상 이동을 할 수 없습니다.", "Cannot swap layers while dead or ghost.")) end
        return false
    end
    if type(UnitOnTaxi) == "function" then
        local ok, taxi = pcall(UnitOnTaxi, "player")
        if ok and not ns.IsSecret(taxi) and taxi then
            if ns.Print then ns.Print(tr("비행 이동 중에는 위상 이동을 할 수 없습니다.", "Cannot swap layers while on a flight path.")) end
            return false
        end
    end
    if hasActiveQueueOrListing() then
        if ns.Print then ns.Print(tr("파티 모집·전장 대기 중에는 위상 이동을 할 수 없습니다.", "Cannot swap layers while listed in LFG or queued for battleground.")) end
        return false
    end
    local avoid = buildAvoidCSV()
    local curZone = resolveZoneMapID("player")
    local instPart = ST.instanceID ~= nil and tostring(ST.instanceID) or ""
    local payload = format("REQ|%d|%d|%s|%s|%s", ST.layerID or 0, curZone, avoid, instPart, preferredLanguageKey())
    local sent = sendSilent(payload, nil, true)
    if not sent then
        if ns.Print then
            ns.Print(tr("공유 채널(bayzdata26) 또는 길드에 연결되어 있어야 사용자 간 자동 위상 이동이 동작합니다. (/bzshare에서 채널 켜기 확인)",
                "Silent layer swap requires the BayzUI share channel (bayzdata26) or a guild. Check /bzshare channel settings."))
        end
        return false
    end
    local reqToken = nowSec()
    ST.pendingSwap = {
        token = reqToken,
        fromLayer = ST.layerID,
        fromZone = curZone,
        startedAt = reqToken,
        phase = "searching",
        offeredHosts = {},
        transferred = false,
        leaveScheduled = false,
        statusText = tr("다른 위상의 BayzUI 사용자를 찾는 중... (채팅 전송 없음)", "Finding a BayzUI user on another layer... (silent)"),
    }
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(CFG.SWAP_TIMEOUT, function()
            if ST.pendingSwap and ST.pendingSwap.token == reqToken and ST.pendingSwap.phase == "searching" then
                ST.pendingSwap = nil
                if ns.Print then
                    ns.Print(tr("현재 다른 위상에서 대기 중인 BayzUI 사용자를 찾지 못했습니다. 잠시 후 다시 시도해 주세요.",
                        "No idle BayzUI users on another layer responded. Try again shortly."))
                end
                if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
            end
        end)
    end
    return true
end

function LayerAndNotes.OnAddonMessage(prefix, payload, dist, sender)
    if prefix ~= LAYER_PREFIX then return end
    payload = ns.SafeString(payload)
    sender = ns.SafeString(sender)
    if not payload or not sender then return end
    local selfName = fullUnitName("player")
    local senderKey = normalizeKey(sender)
    if not senderKey then return end
    if selfName and senderKey == normalizeKey(selfName) then return end

    local cmd, a, b, c, d, e = payload:match("^([^|]+)|?([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)$")
    local now = nowSec()

    if cmd == "PING" then
        local pLayer, pZone = tonumber(a) or 0, tonumber(b) or 0
        local pInst = (type(c) == "string" and c ~= "") and tonumber(c) or nil
        if pLayer > 0 then
            ST.peerLayers[senderKey] = { name = sender, layer = pLayer, zoneID = pZone, instID = pInst, lang = d or "", seenAt = now }
        end
        if ns.db and ns.db.layerGuildOnly == true and dist ~= "GUILD" then return end
        if canHostLayerSwap() and not isShareBusy() and ST.layerID and ST.layerID > 0 then
            local lastAt = ST.lastPongTo[senderKey]
            local layerDiffers = (pLayer == 0) or (pLayer ~= ST.layerID)
            if layerDiffers and (not lastAt or (now - lastAt) >= CFG.PONG_COOLDOWN) then
                local _, totalPeers = LayerAndNotes.CountOtherLayerPeers()
                local allowProb = (totalPeers < CFG.PONG_SOFT_PEER_CAP)
                    or (math.random() < (CFG.PONG_SOFT_PEER_CAP / totalPeers))
                if allowProb then
                    ST.lastPongTo[senderKey] = now
                    local pongTarget = sender
                    local function sendPong()
                        if not canHostLayerSwap() or isShareBusy() or not (ST.layerID and ST.layerID > 0) then
                            return
                        end
                        local myInst = ST.instanceID ~= nil and tostring(ST.instanceID) or ""
                        sendSilent(format("PONG|%d|%d|%s|%s", ST.layerID, resolveZoneMapID("player"), myInst, preferredLanguageKey()), pongTarget)
                    end
                    if C_Timer and type(C_Timer.After) == "function" then
                        local jitter = CFG.PONG_JITTER_MIN + math.random() * (CFG.PONG_JITTER_MAX - CFG.PONG_JITTER_MIN)
                        C_Timer.After(jitter, sendPong)
                    else
                        sendPong()
                    end
                end
            end
        end
    elseif cmd == "PONG" then
        local pLayer, pZone = tonumber(a) or 0, tonumber(b) or 0
        local pInst = (type(c) == "string" and c ~= "") and tonumber(c) or nil
        if pLayer > 0 then
            ST.peerLayers[senderKey] = { name = sender, layer = pLayer, zoneID = pZone, instID = pInst, lang = d or "", seenAt = now }
            if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        end
    elseif cmd == "CLAIM" then
        local reqKey = normalizeKey(a)
        if reqKey then ST.claimedRequesters[reqKey] = now end
    elseif cmd == "OFFER" then
        local hostLayer = tonumber(a) or 0
        if ST.pendingSwap and ST.pendingSwap.phase == "searching" then
            if ST.sameShardHosts[senderKey] and ST.sameShardHosts[senderKey] > now then
                return
            end
            ST.pendingSwap.offeredHosts[senderKey] = hostLayer
            ST.pendingSwap.hostKey = senderKey
            ST.pendingSwap.hostName = sender
            ST.pendingSwap.targetLayer = hostLayer
            ST.pendingSwap.statusText = tr(
                format("위상 #%d 사용자(%s)와 매칭됨 · 초대 수락 대기 중...", hostLayer, sender:gsub("%-[^%-]+$", "")),
                format("Matched with layer #%d (%s) · awaiting invite...", hostLayer, sender:gsub("%-[^%-]+$", "")))
            if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        elseif ST.recentSwapDoneAt > 0 and (now - ST.recentSwapDoneAt) <= CFG.LATE_INVITE_GUARD then
            ST.recentSwapHosts[senderKey] = now + CFG.LATE_INVITE_GUARD
        end
    elseif cmd == "REQ" then
        local reqLayer, reqZone = tonumber(a) or 0, tonumber(b) or 0
        local reqInst = (type(d) == "string" and d ~= "") and tonumber(d) or nil
        local reqLang = type(e) == "string" and e or ""
        if reqLayer > 0 then
            ST.peerLayers[senderKey] = { name = sender, layer = reqLayer, zoneID = reqZone, instID = reqInst, lang = reqLang, seenAt = now }
        end
        if not canHostLayerSwap() then return end
        if ns.db and ns.db.layerGuildOnly == true and dist ~= "GUILD" then return end
        if reqLayer > 0 and ST.layerID == reqLayer then return end
        if reqInst ~= nil and ST.instanceID ~= nil and reqInst ~= ST.instanceID then return end

        if type(c) == "string" and c ~= "" then
            for tok in c:gmatch("[^,]+") do
                if tonumber(tok) == ST.layerID then return end
            end
        end

        local note = ns.GetPlayerNote and ns.GetPlayerNote(sender)
        if note and note.kind == "ignore" then return end

        local myZone = resolveZoneMapID("player")
        local sameZone = (reqZone > 0 and myZone > 0 and reqZone == myZone)
        local isGuildReq = (dist == "GUILD")
        local jitter
        if sameZone and isGuildReq then
            jitter = 0.05 + (math.random() * 0.13)
        elseif sameZone then
            jitter = 0.18 + (math.random() * 0.22)
        elseif isGuildReq then
            jitter = 0.40 + (math.random() * 0.20)
        else
            jitter = 0.60 + (math.random() * 0.30)
        end
        local myLang = preferredLanguageKey()
        if reqLang ~= "" and myLang ~= "" and reqLang == myLang then
            jitter = math.max(0.03, jitter - 0.08)
        end

        local function tryClaimAndInvite()
            if not canHostLayerSwap() then return end
            local claimedAt = ST.claimedRequesters[senderKey]
            if claimedAt and (nowSec() - claimedAt) < 10 then return end
            local ts = nowSec()
            ST.claimedRequesters[senderKey] = ts
            HOST.lockUntil = ts + CFG.HOST_INVITE_LOCK
            HOST.inviteTimes[#HOST.inviteTimes + 1] = ts
            HOST.activeSession = {
                key = senderKey,
                name = sender,
                invitedAt = ts,
                joined = false,
                token = ts,
            }
            sendSilent(format("CLAIM|%s|%d", sender, ST.layerID or 0))
            sendSilent(format("OFFER|%d|%d", ST.layerID or 0, resolveZoneMapID("player")), sender)
            local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or _G.InviteUnit
            if type(inv) == "function" then pcall(inv, sender) end
        end
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(jitter, tryClaimAndInvite)
        else
            tryClaimAndInvite()
        end
    end
end

local function declinePartyInviteSafe()
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
    if type(DeclineGroup) == "function" then pcall(DeclineGroup) end
    if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "PARTY_INVITE") end
end

function LayerAndNotes.OnPartyInvite(inviter, _, _, _, _, isCrossShard)
    local invKey = normalizeKey(inviter)
    if not invKey then return false end
    local now = nowSec()

    if not ST.pendingSwap then
        local exp = ST.recentSwapHosts[invKey]
        if exp and exp > now then
            ST.recentSwapHosts[invKey] = nil
            declinePartyInviteSafe()
        end
        return false
    end

    if ST.pendingSwap.phase ~= "searching" then
        if ST.pendingSwap.offeredHosts and ST.pendingSwap.offeredHosts[invKey] then
            declinePartyInviteSafe()
        end
        return false
    end

    local isKnownHost = (ST.pendingSwap.hostKey == invKey)
        or (ST.pendingSwap.offeredHosts and ST.pendingSwap.offeredHosts[invKey] ~= nil)
    if not isKnownHost then return false end

    if isCrossShard == false then
        declinePartyInviteSafe()
        ST.sameShardHosts[invKey] = now + CFG.SAME_SHARD_HOLD
        if ST.pendingSwap.offeredHosts then ST.pendingSwap.offeredHosts[invKey] = nil end
        if ST.pendingSwap.hostKey == invKey then ST.pendingSwap.hostKey = nil end
        ST.pendingSwap.statusText = tr(
            "같은 위상 호스트 초대를 자동 거절했습니다 · 다른 위상 대기 중...",
            "Auto-declined same-shard invite · waiting for another layer...")
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        return false
    end

    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        ST.pendingSwap.statusText = tr("전투 중에는 위상 이동 초대를 자동 수락할 수 없습니다.",
            "Cannot auto-accept swap invite during combat.")
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        return false
    end

    ST.pendingSwap.phase = "shifting"
    ST.pendingSwap.acceptedAt = now
    ST.pendingSwap.acceptedHost = invKey
    ST.pendingSwap.statusText = tr("위상 이동 파티 수락됨 · 위상 전환 확인 후 자동 탈퇴합니다...",
        "Swap invite accepted · verifying shard transfer...")
    if ST.pendingSwap.offeredHosts then
        for k in pairs(ST.pendingSwap.offeredHosts) do
            if k ~= invKey then
                ST.recentSwapHosts[k] = now + CFG.LATE_INVITE_GUARD
            end
        end
    end

    if type(AcceptGroup) == "function" then pcall(AcceptGroup) end
    if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "PARTY_INVITE") end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end

    local tok = ST.pendingSwap.token
    if C_Timer and type(C_Timer.After) == "function" then
        for _, probeDelay in ipairs({ 1.2, 2.5, 4.0 }) do
            C_Timer.After(probeDelay, function()
                if ST.pendingSwap and ST.pendingSwap.token == tok and ST.pendingSwap.phase == "shifting" then
                    scanVisibleNameplatesForLayer()
                end
            end)
        end
        C_Timer.After(CFG.SHIFT_FALLBACK_LEAVE, function()
            if ST.pendingSwap and ST.pendingSwap.token == tok and ST.pendingSwap.phase == "shifting" and not ST.pendingSwap.leaveScheduled then
                local keepParty = (ns.db and ns.db.layerAutoLeave == false) and true or false
                finishSwapPartyLeave(tr(
                    "임시 파티에서 자동 탈퇴했습니다. 주변 NPC를 바라보면 새 위상이 갱신됩니다.",
                    "Left temporary swap party. Look at a nearby NPC to confirm your new layer."), keepParty)
            end
        end)
    end
    return true
end

local function inspectJoinPhaseResult(sw)
    if not sw or sw.transferred or sw.phase ~= "shifting" then return end
    if not isGrouped() then return end
    local curZone = resolveZoneMapID("player")
    if sw.joinZone and sw.joinZone > 0 and curZone > 0 and curZone ~= sw.joinZone then return end

    local phaseReason = nil
    if type(UnitPhaseReason) == "function" then
        local okR, r = pcall(UnitPhaseReason, "party1")
        if okR and not ns.IsSecret(r) then phaseReason = r end
    end
    local inPartyShard = nil
    if type(UnitInPartyShard) == "function" then
        local okS, s = pcall(UnitInPartyShard, "party1")
        if okS and not ns.IsSecret(s) then inPartyShard = s end
    end

    local hasPhaseAPI = (type(UnitPhaseReason) == "function") or (type(UnitInPartyShard) == "function")
    if not hasPhaseAPI then return end

    local shardingEnum = (Enum and Enum.PhaseReason and Enum.PhaseReason.Sharding) or 1
    if phaseReason == shardingEnum or inPartyShard == false then
        ST.zoneCapRefused[curZone] = nowSec() + 180
        finishSwapPartyLeave(tr(
            "서버가 위상 이동을 제한했습니다 (지역 시간당 10회 한도 또는 서버 제한). 임시 파티에서 나왔습니다.",
            "Server refused shard transfer (zone 10/hr cap or transfer lockout). Left temp party."), false)
    elseif phaseReason == nil and inPartyShard ~= false then
        if sw.acceptedHost then
            ST.sameShardHosts[sw.acceptedHost] = nowSec() + CFG.SAME_SHARD_HOLD
        end
        finishSwapPartyLeave(tr(
            "호스트와 이미 같은 위상이어서 임시 파티에서 나왔습니다. (5분간 제외)",
            "Host was already on your shard. Left temp party (skipped for 5m)."), false)
    end
end
LayerAndNotes.InspectJoinPhaseResult = inspectJoinPhaseResult

local function handleShardTransfer()
    local now = nowSec()
    ST.evictAt = 0
    ST.shardTransferredAt = now
    for g, seenAt in pairs(ST.seenGuids) do
        if (now - seenAt) <= 10 then
            ST.staleGuids[g] = now + CFG.STALE_GUID_SEC
        end
    end
    ST.seenGuids = {}
    ST.seenGuidCount = 0
    ST.candLayer, ST.candGuid, ST.candAt = nil, nil, 0

    local curZone = resolveZoneMapID("player")
    local sw = ST.pendingSwap
    if sw and sw.phase == "shifting" then
        ST.layerID = nil
        ST.observedAt = 0
        if not sw.transferred then
            sw.transferred = true
            recordZoneSwapMove(curZone)
        end
        if not sw.leaveScheduled then
            local msg = tr(
                "위상 이동 완료! (서버 위상 전환 확인) 임시 파티에서 자동 탈퇴했습니다.",
                "Layer swap confirmed by server! Left temporary swap party.")
            scheduleSwapSettleLeave(sw, msg)
        end
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(1.0, scanVisibleNameplatesForLayer)
        end
    else
        local onTaxi = false
        if type(UnitOnTaxi) == "function" then
            local okT, t = pcall(UnitOnTaxi, "player")
            if okT and not ns.IsSecret(t) and t then onTaxi = true end
        end
        if not isGrouped() and not onTaxi and ST.recentLeaveAt > 0
            and (now - ST.recentLeaveAt) <= CFG.BOUNCE_WINDOW
            and (ST.recentLeaveZone == 0 or curZone == 0 or curZone == ST.recentLeaveZone) then
            ST.recentLeaveAt = 0
            if ns.Print then
                ns.Print(tr(
                    "임시 파티 탈퇴 직후 원래 위상으로 되돌아왔습니다. (서버 선호 언어·지역 차이로 발생할 수 있으며, 설정에서 '위상 이동 후 자동 탈퇴'를 끄면 파티를 유지할 수 있습니다.)",
                    "Bounced back to your original layer right after leaving the temp party (can occur across shard language settings; disable 'Auto-leave after layer swap' in settings to stay grouped)."))
            end
        end
        ST.layerID = nil
        ST.observedAt = 0
    end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
end

local sysPatterns = nil
local function matchSystemTarget(msg)
    if not sysPatterns then
        sysPatterns = {}
        for _, key in ipairs({ "ERR_ALREADY_IN_GROUP_S", "ERR_DECLINE_GROUP_S" }) do
            local fmt = rawget(_G, key)
            if type(fmt) == "string" and fmt ~= "" then
                local esc = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%1%%%$s", "(.+)"):gsub("%%%%s", "(.+)")
                sysPatterns[#sysPatterns + 1] = "^" .. esc .. "$"
            end
        end
    end
    for i = 1, #sysPatterns do
        local who = msg:match(sysPatterns[i])
        if who and who ~= "" then return who end
    end
    return nil
end

local evFrame = CreateFrame("Frame")
for _, ev in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD",
    "TRADE_SHOW", "TRADE_CLOSED",
    "GROUP_JOINED", "GROUP_LEFT", "GROUP_ROSTER_UPDATE",
    "SHARD_TRANSFER", "SHARD_TRANSFER_IMMINENT", "SHARD_TRANSFER_CANCELLED",
    "CHAT_MSG_SYSTEM", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
    "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED",
    "UNIT_TARGET", "NAME_PLATE_UNIT_ADDED",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_YELL", "CHAT_MSG_ADDON",
    "PARTY_INVITE_REQUEST",
}) do
    pcall(evFrame.RegisterEvent, evFrame, ev)
end
evFrame:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5, a6)
    if event == "PLAYER_LOGIN" then
        ensureAddonPrefix()
        HOST.wasGrouped = isGrouped()
        pruneAllZoneMoves()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if isInRestrictedInstance() then
            ST.layerID, ST.serverID, ST.instanceID, ST.zoneID, ST.observedAt = nil, nil, nil, 0, 0
            ST.evictAt = 0
            HOST.lockUntil, HOST.activeSession = 0, nil
            if ST.pendingSwap and ST.pendingSwap.phase == "searching" then ns.CancelLayerSwap(true) end
        else
            local curInst = currentContinentID()
            if curInst and ST.instanceID and curInst ~= ST.instanceID then
                ST.layerID, ST.serverID, ST.instanceID, ST.zoneID, ST.observedAt = nil, nil, nil, 0, 0
            end
        end
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then
        if ST.pendingSwap and ST.pendingSwap.phase == "searching" then
            ns.CancelLayerSwap(true)
        end
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if C_Timer and type(C_Timer.After) == "function" then
            HOST.postCombatUntil = nowSec() + CFG.HOST_POST_COMBAT_CD
        end
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "TRADE_SHOW" or event == "TRADE_CLOSED" then
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "SHARD_TRANSFER" then
        handleShardTransfer()
    elseif event == "SHARD_TRANSFER_IMMINENT" then
        local rem = 60
        if type(GetEvictionTimeRemaining) == "function" then
            local okR, r = pcall(GetEvictionTimeRemaining)
            if okR and type(r) == "number" and not ns.IsSecret(r) and r > 0 then rem = r end
        end
        ST.evictAt = nowSec() + rem
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "SHARD_TRANSFER_CANCELLED" then
        ST.evictAt = 0
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local funcName = ns.SafeString(a2)
        if funcName and funcName:find("SetLootMethod", 1, true) then
            HOST.lootBlocked = true
        end
    elseif event == "CHAT_MSG_SYSTEM" then
        if HOST.activeSession and not HOST.activeSession.joined then
            local sysMsg = ns.SafeString(a1)
            local who = sysMsg and matchSystemTarget(sysMsg)
            if who and normalizeKey(who) == HOST.activeSession.key then
                HOST.activeSession = nil
                HOST.lockUntil = 0
                if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
            end
        end
    elseif event == "GROUP_JOINED" then
        local now = nowSec()
        if ST.pendingSwap and ST.pendingSwap.phase == "shifting" then
            local sw = ST.pendingSwap
            sw.joined = true
            sw.joinedAt = now
            sw.joinZone = resolveZoneMapID("player")
            local tok = sw.token
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(CFG.JOIN_CHECK_DELAY, function()
                    if ST.pendingSwap and ST.pendingSwap.token == tok then
                        inspectJoinPhaseResult(ST.pendingSwap)
                    end
                end)
            end
        elseif not HOST.activeSession then
            restoreGroupLootIfNeeded()
        end
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "GROUP_LEFT" then
        local now = nowSec()
        if ST.pendingSwap and ST.pendingSwap.phase == "shifting" then
            if ST.pendingSwap.transferred then
                ST.recentLeaveAt = now
                ST.recentLeaveZone = resolveZoneMapID("player")
            end
            ST.pendingSwap = nil
            ST.recentSwapDoneAt = now
            if C_Timer and type(C_Timer.After) == "function" then
                HOST.postSwapUntil = now + CFG.HOST_POST_SWAP_CD
            end
        end
        if HOST.activeSession then
            HOST.activeSession = nil
            HOST.lockUntil = math.min(HOST.lockUntil, now + CFG.HOST_POST_LEAVE_CD)
        end
        HOST.wasGrouped = false
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "GROUP_ROSTER_UPDATE" then
        local nowGrouped = isGrouped()
        local now = nowSec()
        if HOST.activeSession then
            if nowGrouped and not HOST.activeSession.joined then
                local inRaid = type(IsInRaid) == "function" and IsInRaid()
                local members = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 0
                local p1 = fullUnitName("party1")
                if not inRaid and members <= 2 and p1 and normalizeKey(p1) == HOST.activeSession.key then
                    if type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("party1") then
                        local uninv = (C_PartyInfo and C_PartyInfo.UninviteUnit) or _G.UninviteUnit
                        if type(uninv) == "function" then pcall(uninv, "party1") end
                        HOST.activeSession = nil
                    else
                        HOST.activeSession.joined = true
                        HOST.activeSession.joinedAt = now
                        applyHostFreeForAllLoot()
                        local sessTok = HOST.activeSession.token
                        if C_Timer and type(C_Timer.After) == "function" then
                            C_Timer.After(CFG.HOST_GUEST_TIMEOUT, function()
                                if HOST.activeSession and HOST.activeSession.token == sessTok and isGrouped() then
                                    local stillRaid = type(IsInRaid) == "function" and IsInRaid()
                                    local cnt = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 0
                                    if not stillRaid and cnt <= 2 then
                                        local leave = (C_PartyInfo and C_PartyInfo.LeaveParty) or _G.LeaveParty
                                        if type(leave) == "function" then pcall(leave) end
                                    end
                                    HOST.activeSession = nil
                                end
                            end)
                        end
                    end
                elseif inRaid or members > 2 then
                    HOST.activeSession = nil
                end
            elseif not nowGrouped and (HOST.wasGrouped or (now - (HOST.activeSession.invitedAt or 0)) > CFG.HOST_INVITE_LOCK) then
                HOST.activeSession = nil
            end
        elseif nowGrouped and not HOST.wasGrouped then
            restoreGroupLootIfNeeded()
        end
        if HOST.wasGrouped and not nowGrouped then
            HOST.lockUntil = math.min(HOST.lockUntil, now + CFG.HOST_POST_LEAVE_CD)
        end
        HOST.wasGrouped = nowGrouped
        LayerAndNotes.CheckGroupRoster()
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if LayerAndNotes.ObserveUnit("target") and ns.RefreshMainWindow then ns.RefreshMainWindow() end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        LayerAndNotes.ObserveUnit("mouseover")
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        LayerAndNotes.ObserveUnit("softinteract")
    elseif event == "PLAYER_SOFT_ENEMY_CHANGED" then
        LayerAndNotes.ObserveUnit("softenemy")
    elseif event == "PLAYER_SOFT_FRIEND_CHANGED" then
        LayerAndNotes.ObserveUnit("softfriend")
    elseif event == "UNIT_TARGET" then
        if ST.pendingSwap and ST.pendingSwap.phase == "shifting" and a1 == "party1" then
            LayerAndNotes.ObserveUnit("party1target")
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if ns.SafeString(a1) then LayerAndNotes.ObserveUnit(a1) end
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_YELL" then
        LayerAndNotes.CheckChatKeywords(a1, a2)
    elseif event == "CHAT_MSG_ADDON" then
        LayerAndNotes.OnAddonMessage(a1, a2, a3, a4)
    elseif event == "PARTY_INVITE_REQUEST" then
        LayerAndNotes.OnPartyInvite(a1, a2, a3, a4, a5, a6)
    end
end)
