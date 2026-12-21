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

local currentLayerID = nil
local currentLayerInstanceID = nil
local lastLayerChangeAt = 0
local layerObservedAt = 0
local LAYER_SWAP_COOLDOWN = 300
local LAYER_STALE_SEC = 600
local SWAP_TIMEOUT = 12
local AUTO_LEAVE_DELAY = 6
local HOST_INVITE_LOCK = 10
local HOST_POST_LEAVE_CD = 3
local hostLockUntil = 0
local wasGrouped = false

local visitedLayers = {}
local peerLayers = {}
local claimedRequesters = {}
local lastPongTo = {}
local PONG_COOLDOWN = 60
local PONG_JITTER_MIN = 0.2
local PONG_JITTER_MAX = 1.5
local PONG_SOFT_PEER_CAP = 8
local pendingSwap = nil
local lastPingAt = 0
local prefixRegistered = false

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

local function ensureAddonPrefix()
    if prefixRegistered then return true end
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        local ok = pcall(C_ChatInfo.RegisterAddonMessagePrefix, LAYER_PREFIX)
        if ok then prefixRegistered = true end
    end
    return prefixRegistered
end

local function currentPlayerMapID()
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and type(m) == "number" and not ns.IsSecret(m) then return m end
    end
    return 0
end

local function shareChannelId()
    if type(GetChannelName) ~= "function" then return nil end
    local ok, id = pcall(GetChannelName, SHARE_CHANNEL_NAME)
    if ok and type(id) == "number" and not ns.IsSecret(id) and id > 0 then
        return id
    end
    return nil
end

local function sendAddon(payload, dist, target)
    ensureAddonPrefix()
    local s = getShare()
    if s and type(s.SendAddonThrottled) == "function" then
        local ok, res = pcall(s.SendAddonThrottled, LAYER_PREFIX, payload, dist, target)
        if ok then return res ~= false end
    end
    if not (C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function") then return false end
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, LAYER_PREFIX, payload, dist, target)
    return ok and res ~= false
end

local function sendSilent(payload, targetWhisper)
    if targetWhisper then
        if isShareBusy() then return false end
        return sendAddon(payload, "WHISPER", targetWhisper)
    end
    local sentAny = false
    if canUseShareChannel() then
        local chanId = shareChannelId()
        if chanId and sendAddon(payload, "CHANNEL", chanId) then
            sentAny = true
        end
    end
    if type(IsInGuild) == "function" and IsInGuild() then
        if sendAddon(payload, "GUILD") then
            sentAny = true
        end
    end
    return sentAny
end

function LayerAndNotes.ParseLayerFromGUID(guid)
    guid = ns.SafeString(guid)
    if not guid then return nil end

    local kind, _, _, instanceID, zoneUID = guid:match("^(%a+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-")
    if (kind == "Creature" or kind == "Vehicle" or kind == "GameObject") and zoneUID then
        local z = tonumber(zoneUID)
        if z and z > 0 then return z, tonumber(instanceID) end
    end
    return nil
end

local function finishSwapPartyLeave(reasonMsg)
    local sw = pendingSwap
    if not sw then return end
    pendingSwap = nil
    if sw.phase == "shifting" and type(IsInGroup) == "function" and IsInGroup() then
        local leave = (C_PartyInfo and C_PartyInfo.LeaveParty) or _G.LeaveParty
        if type(leave) == "function" then pcall(leave) end
    end
    if reasonMsg and ns.Print then ns.Print(reasonMsg) end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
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

local function hasActiveQueueOrListing()
    if C_LFGList and type(C_LFGList.HasActiveEntryInfo) == "function" then
        local ok, active = pcall(C_LFGList.HasActiveEntryInfo)
        if ok and not ns.IsSecret(active) and active then return true end
    end
    if type(GetBattlefieldStatus) == "function" then
        for i = 1, 3 do
            local ok, status = pcall(GetBattlefieldStatus, i)
            if ok and type(status) == "string" and not ns.IsSecret(status)
                and (status == "confirm" or status == "active") then
                return true
            end
        end
    end
    return false
end

function LayerAndNotes.ObserveUnit(unit)
    if isInRestrictedInstance() then return nil end
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok then return nil end
    local z, instID = LayerAndNotes.ParseLayerFromGUID(guid)
    if not z then return nil end
    local now = nowSec()
    local prev = currentLayerID
    if prev and prev ~= z then
        lastLayerChangeAt = now
    end
    currentLayerID = z
    if instID and instID >= 0 then currentLayerInstanceID = instID end
    layerObservedAt = now
    visitedLayers[z] = now
    local share = getShare()
    if share and type(share.SetCurrentLayer) == "function" and (prev ~= z or not LayerAndNotes._layerShared) then
        LayerAndNotes._layerShared = true
        pcall(share.SetCurrentLayer, z)
    end

    if pendingSwap and pendingSwap.phase == "shifting" and pendingSwap.fromLayer and z ~= pendingSwap.fromLayer then
        local msg = tr(
            format("위상 이동 완료! (#%d → #%d) 임시 파티에서 자동 탈퇴했습니다.", pendingSwap.fromLayer, z),
            format("Layer swapped! (#%d -> #%d) Left temporary swap party.", pendingSwap.fromLayer, z))
        finishSwapPartyLeave(msg)
    end
    return z
end

local function prunePeers()
    local now = nowSec()
    for k, rec in pairs(peerLayers) do
        if (now - (rec.seenAt or 0)) > 180 then peerLayers[k] = nil end
    end
end

function LayerAndNotes.CountOtherLayerPeers()
    prunePeers()
    local total, other = 0, 0
    for _, rec in pairs(peerLayers) do
        total = total + 1
        if rec.layer and rec.layer > 0 and rec.layer ~= currentLayerID then
            other = other + 1
        end
    end
    return other, total
end

function ns.CurrentLayerInfo()
    local now = nowSec()
    local cdLeft = lastLayerChangeAt > 0 and math.max(0, floor(LAYER_SWAP_COOLDOWN - (now - lastLayerChangeAt))) or 0
    return currentLayerID, cdLeft, layerObservedAt
end

function ns.GetLayerSwapStatus()
    local other, total = LayerAndNotes.CountOtherLayerPeers()
    local hasChan = canUseShareChannel() and (shareChannelId() ~= nil) or false
    local inGuild = type(IsInGuild) == "function" and IsInGuild() or false
    return {
        active = pendingSwap ~= nil,
        phase = pendingSwap and pendingSwap.phase or nil,
        statusText = pendingSwap and pendingSwap.statusText or nil,
        otherPeers = other,
        totalPeers = total,
        connected = hasChan or inGuild,
        hasShareChannel = hasChan,
    }
end

function ns.PingLayerPeers(force)
    local now = nowSec()
    if not force and (now - lastPingAt) < 15 then return false end
    lastPingAt = now
    return sendSilent(format("PING|%d|%d", currentLayerID or 0, currentPlayerMapID()))
end

local function getHostBlockReason()
    if ns.db and ns.db.layerAutoHost == false then return "off" end
    if pendingSwap then return "swapping" end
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
    if hasActiveQueueOrListing() then return "lfg" end
    if not currentLayerID or currentLayerID <= 0 then return "nolayer" end
    local now = nowSec()
    if layerObservedAt > 0 and now > 0 and (now - layerObservedAt) > LAYER_STALE_SEC then return "stale" end
    local curInst = currentContinentID()
    if curInst and currentLayerInstanceID and curInst ~= currentLayerInstanceID then return "stale" end
    if hostLockUntil > now then return "busy" end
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
    for lid, at in pairs(visitedLayers) do
        if (now - at) < 900 and lid ~= currentLayerID then
            list[#list + 1] = tostring(lid)
            if #list >= 5 then break end
        end
    end
    return table.concat(list, ",")
end

function ns.CancelLayerSwap(quiet)
    if not pendingSwap then return false end
    pendingSwap = nil
    if not quiet and ns.Print then
        ns.Print(tr("자동 위상 이동 요청을 취소했습니다.", "Layer swap request cancelled."))
    end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    return true
end

function ns.RequestLayerSwap()
    if pendingSwap then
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
    local instPart = currentLayerInstanceID ~= nil and tostring(currentLayerInstanceID) or ""
    local payload = format("REQ|%d|%d|%s|%s", currentLayerID or 0, currentPlayerMapID(), avoid, instPart)
    local sent = sendSilent(payload)
    if not sent then
        if ns.Print then
            ns.Print(tr("공유 채널(bayzdata26) 또는 길드에 연결되어 있어야 사용자 간 자동 위상 이동이 동작합니다. (/bzshare에서 채널 켜기 확인)",
                "Silent layer swap requires the BayzUI share channel (bayzdata26) or a guild. Check /bzshare channel settings."))
        end
        return false
    end
    local reqToken = nowSec()
    pendingSwap = {
        token = reqToken,
        fromLayer = currentLayerID,
        startedAt = reqToken,
        phase = "searching",
        statusText = tr("다른 위상의 BayzUI 사용자를 찾는 중... (채팅 전송 없음)", "Finding a BayzUI user on another layer... (silent)"),
    }
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(SWAP_TIMEOUT, function()
            if pendingSwap and pendingSwap.token == reqToken and pendingSwap.phase == "searching" then
                pendingSwap = nil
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

    local cmd, a, b, c, d = payload:match("^([^|]+)|?([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)$")
    local now = nowSec()

    if cmd == "PING" then
        local pLayer, pMap = tonumber(a) or 0, tonumber(b) or 0
        if pLayer > 0 then
            peerLayers[senderKey] = { name = sender, layer = pLayer, mapID = pMap, seenAt = now }
        end
        if canHostLayerSwap() and not isShareBusy() and currentLayerID and currentLayerID > 0 then
            local lastAt = lastPongTo[senderKey]
            local layerDiffers = (pLayer == 0) or (pLayer ~= currentLayerID)
            if layerDiffers and (not lastAt or (now - lastAt) >= PONG_COOLDOWN) then
                local _, totalPeers = LayerAndNotes.CountOtherLayerPeers()
                local allowProb = (totalPeers < PONG_SOFT_PEER_CAP)
                    or (math.random() < (PONG_SOFT_PEER_CAP / totalPeers))
                if allowProb then
                    lastPongTo[senderKey] = now
                    local pongTarget = sender
                    local function sendPong()
                        if not canHostLayerSwap() or isShareBusy() or not (currentLayerID and currentLayerID > 0) then
                            return
                        end
                        sendSilent(format("PONG|%d|%d", currentLayerID, currentPlayerMapID()), pongTarget)
                    end
                    if C_Timer and type(C_Timer.After) == "function" then
                        local jitter = PONG_JITTER_MIN + math.random() * (PONG_JITTER_MAX - PONG_JITTER_MIN)
                        C_Timer.After(jitter, sendPong)
                    else
                        sendPong()
                    end
                end
            end
        end
    elseif cmd == "PONG" then
        local pLayer, pMap = tonumber(a) or 0, tonumber(b) or 0
        if pLayer > 0 then
            peerLayers[senderKey] = { name = sender, layer = pLayer, mapID = pMap, seenAt = now }
            if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        end
    elseif cmd == "CLAIM" then
        local reqKey = normalizeKey(a)
        if reqKey then claimedRequesters[reqKey] = now end
    elseif cmd == "OFFER" then
        local hostLayer = tonumber(a) or 0
        if pendingSwap and pendingSwap.phase == "searching" then
            pendingSwap.hostKey = senderKey
            pendingSwap.hostName = sender
            pendingSwap.targetLayer = hostLayer
            pendingSwap.statusText = tr(
                format("위상 #%d 사용자(%s)와 매칭됨 · 초대 수락 대기 중...", hostLayer, sender:gsub("%-[^%-]+$", "")),
                format("Matched with layer #%d (%s) · awaiting invite...", hostLayer, sender:gsub("%-[^%-]+$", "")))
            if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        end
    elseif cmd == "REQ" then
        local reqLayer, reqMap = tonumber(a) or 0, tonumber(b) or 0
        local reqInst = (type(d) == "string" and d ~= "") and tonumber(d) or nil
        if reqLayer > 0 then
            peerLayers[senderKey] = { name = sender, layer = reqLayer, mapID = reqMap, seenAt = now }
        end
        if not canHostLayerSwap() then return end
        if reqLayer > 0 and currentLayerID == reqLayer then return end
        if reqInst ~= nil and currentLayerInstanceID ~= nil and reqInst ~= currentLayerInstanceID then return end

        if type(c) == "string" and c ~= "" then
            for tok in c:gmatch("[^,]+") do
                if tonumber(tok) == currentLayerID then return end
            end
        end

        local note = ns.GetPlayerNote and ns.GetPlayerNote(sender)
        if note and note.kind == "ignore" then return end

        local myMap = currentPlayerMapID()

        local baseDelay = (reqMap > 0 and myMap > 0 and reqMap == myMap) and 0.45 or 0.15
        local jitter = baseDelay + (math.random() * 0.45)
        local function tryClaimAndInvite()
            if not canHostLayerSwap() then return end
            local claimedAt = claimedRequesters[senderKey]
            if claimedAt and (nowSec() - claimedAt) < 10 then return end
            local ts = nowSec()
            claimedRequesters[senderKey] = ts
            hostLockUntil = ts + HOST_INVITE_LOCK
            sendSilent(format("CLAIM|%s|%d", sender, currentLayerID or 0))
            sendSilent(format("OFFER|%d|%d", currentLayerID or 0, currentPlayerMapID()), sender)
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

function LayerAndNotes.OnPartyInvite(inviter)
    if not (pendingSwap and pendingSwap.phase == "searching") then return false end
    local invKey = normalizeKey(inviter)
    if not invKey then return false end

    if pendingSwap.hostKey and pendingSwap.hostKey ~= invKey then return false end
    if not pendingSwap.hostKey then return false end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        pendingSwap.statusText = tr("전투 중에는 위상 이동 초대를 자동 수락할 수 없습니다.",
            "Cannot auto-accept swap invite during combat.")
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
        return false
    end
    pendingSwap.phase = "shifting"
    pendingSwap.joinedAt = nowSec()
    pendingSwap.statusText = tr("위상 이동 파티 수락됨 · 위상 전환 후 자동 탈퇴합니다...",
        "Swap invite accepted · will auto-leave after layer shift...")
    if not (type(InCombatLockdown) == "function" and InCombatLockdown()) then
        if type(AcceptGroup) == "function" then pcall(AcceptGroup) end
        if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "PARTY_INVITE") end
    end
    if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    local tok = pendingSwap.token
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(AUTO_LEAVE_DELAY, function()
            if pendingSwap and pendingSwap.token == tok and pendingSwap.phase == "shifting" then
                finishSwapPartyLeave(tr("위상 이동 파티에서 자동 탈퇴했습니다.", "Automatically left the temporary layer swap party."))
            end
        end)
    end
    return true
end

local evFrame = CreateFrame("Frame")
for _, ev in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED",
    "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "NAME_PLATE_UNIT_ADDED", "CHAT_MSG_CHANNEL", "CHAT_MSG_YELL", "CHAT_MSG_ADDON",
    "PARTY_INVITE_REQUEST",
}) do
    pcall(evFrame.RegisterEvent, evFrame, ev)
end
evFrame:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "PLAYER_LOGIN" then
        ensureAddonPrefix()
        wasGrouped = isGrouped()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if isInRestrictedInstance() then
            currentLayerID, currentLayerInstanceID, layerObservedAt, hostLockUntil = nil, nil, 0, 0
            if pendingSwap and pendingSwap.phase == "searching" then ns.CancelLayerSwap(true) end
        else
            local curInst = currentContinentID()
            if curInst and currentLayerInstanceID and curInst ~= currentLayerInstanceID then
                currentLayerID, currentLayerInstanceID, layerObservedAt = nil, nil, 0
            end
        end
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if pendingSwap and pendingSwap.phase == "searching" then
            ns.CancelLayerSwap(true)
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        local nowGrouped = isGrouped()
        if wasGrouped and not nowGrouped then
            hostLockUntil = math.min(hostLockUntil, nowSec() + HOST_POST_LEAVE_CD)
        end
        wasGrouped = nowGrouped
        LayerAndNotes.CheckGroupRoster()
        if ns.RefreshMainWindow then pcall(ns.RefreshMainWindow) end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if LayerAndNotes.ObserveUnit("target") and ns.RefreshMainWindow then ns.RefreshMainWindow() end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        LayerAndNotes.ObserveUnit("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if ns.SafeString(a1) then LayerAndNotes.ObserveUnit(a1) end
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_YELL" then
        LayerAndNotes.CheckChatKeywords(a1, a2)
    elseif event == "CHAT_MSG_ADDON" then
        LayerAndNotes.OnAddonMessage(a1, a2, a3, a4)
    elseif event == "PARTY_INVITE_REQUEST" then
        LayerAndNotes.OnPartyInvite(a1)
    end
end)
