local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local format, sort, min, max = string.format, table.sort, math.min, math.max

local PartyGPS = {}
ns.PartyGPS = PartyGPS

local CAPITAL_PATTERNS = {
    "stormwind", "ironforge", "darnassus", "orgrimmar", "undercity", "thunder bluff",
    "스톰윈드", "아이언포지", "다르나서스", "오그리마", "언더시티", "썬더 블러프",
    "sturmwind", "eisenschmiede", "unterstadt", "donnerfels",
    "hurlevent", "forgefer", "fossoyeuse", "pitons-du-tonnerre",
    "ventormenta", "forjaz", "entrañas", "cima del trueno",
    "штормград", "стальгорн", "дарнас", "оргриммар", "подгород", "громовой утес", "громовой утёс",
    "暴风城", "铁炉堡", "达纳苏斯", "奥格瑞玛", "幽暗城", "雷霆崖",
    "暴風城", "鐵爐堡", "達納蘇斯", "奧格瑪", "幽暗城", "雷霆崖",
}
local ENTRANCE_PATTERNS = {
    "입구", "던전 앞", "문 앞", "소환 가능", "소환가능", "앞 대기", "at entrance", "summon ready", "at stone", "at door",
}

local gpsPill, gpsPanel = nil, nil

local function safeStr(v)
    if ns.SafeString then return ns.SafeString(v) end
    if type(v) ~= "string" or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function isEnabled()
    return not ns.db or ns.db.partyGps ~= false
end

local function textL(key, fallback)
    if type(ns.L) == "function" then
        local v = ns:L(key)
        if v and v ~= key then return v end
    end
    return fallback
end

function PartyGPS.IsCapitalZone(zone)
    local s = safeStr(zone)
    if not s or s == "" then return false end
    local low = type(ns.LowerText) == "function" and ns.LowerText(s) or s:lower()
    for i = 1, #CAPITAL_PATTERNS do
        if low:find(CAPITAL_PATTERNS[i], 1, true) then return true end
    end
    return false
end

local function fullUnitName(unit)
    if type(UnitName) ~= "function" then return nil end
    local ok, first, second = pcall(UnitName, unit)
    if not ok then return nil end
    first, second = safeStr(first), safeStr(second)
    if not first or first == "" then return nil end
    local realm = type(GetRealmName) == "function" and safeStr((GetRealmName())) or nil
    if second and second ~= "" and second ~= realm then
        local sep = (type(ns.SurnameSeparator) == "function" and ns.SurnameSeparator()) or " "
        return first .. sep .. second
    end
    return first
end

local function displayName(unit, rawName)
    local clean = safeStr(rawName) or ""
    clean = clean:gsub("%s*%-[^%-]*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local priv = rawget(_G, "BayzUI_Privacy")
    if type(priv) == "table" and type(priv.TransformPrimary) == "function" then
        local ok, out, changed = pcall(priv.TransformPrimary, unit, clean, "party")
        if ok and changed and type(out) == "string" and out ~= "" then return out end
    end
    return clean
end

local function unitMapID(unit)
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local okM, mapID = pcall(C_Map.GetBestMapForUnit, unit)
        if okM and type(mapID) == "number" and not (issecretvalue and issecretvalue(mapID)) then
            return mapID
        end
    end
    return nil
end

local function unitZone(unit)
    local mapID = unitMapID(unit)
    if mapID and C_Map and type(C_Map.GetMapInfo) == "function" then
        local okI, info = pcall(C_Map.GetMapInfo, mapID)
        if okI and type(info) == "table" and safeStr(info.name) then
            return info.name
        end
    end
    return nil
end

local function isUnitOnTaxi(unit)
    if type(UnitOnTaxi) ~= "function" then return false end
    local ok, taxi = pcall(UnitOnTaxi, unit)
    if ok and not (issecretvalue and issecretvalue(taxi)) and taxi == true then return true end
    return false
end

function PartyGPS.CollectSnapshot(targetZone)
    local isGroup = type(IsInGroup) == "function" and select(2, pcall(IsInGroup)) == true
    local isRaid = type(IsInRaid) == "function" and select(2, pcall(IsInRaid)) == true
    if not isGroup and not isRaid then
        return { members = {}, arrived = 0, transit = 0, city = 0, offline = 0, targetZone = targetZone, inInstance = false }
    end

    local zoneByName = {}
    local onlineByName = {}
    local total = type(GetNumGroupMembers) == "function" and tonumber(GetNumGroupMembers()) or 0
    if type(GetRaidRosterInfo) == "function" then
        for i = 1, min(40, total) do
            local ok, rName, _, _, _, _, _, rZone, rOnline = pcall(GetRaidRosterInfo, i)
            if ok and safeStr(rName) then
                local k = rName:gsub("%s*%-[^%-]*$", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
                if safeStr(rZone) then zoneByName[k] = rZone end
                onlineByName[k] = (rOnline ~= false)
            end
        end
    end

    local inInst, instType = false, "none"
    if type(IsInInstance) == "function" then
        local okI, a, b = pcall(IsInInstance)
        if okI then inInst, instType = a == true, b or "none" end
    end
    local inDungeonInst = inInst and (instType == "party" or instType == "raid" or instType == "pvp" or instType == "arena")
    local realZone = type(GetRealZoneText) == "function" and safeStr(GetRealZoneText()) or nil
    local playerOnTaxi = isUnitOnTaxi("player")

    local units = {}
    if isRaid then
        for i = 1, min(40, total) do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end

    local rawList = {}
    local zoneCounts = {}
    for _, u in ipairs(units) do
        local raw = fullUnitName(u)
        if raw and raw ~= "" then
            local key = raw:gsub("%s*%-[^%-]*$", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
            local isSelf = (u == "player")
                or (type(UnitIsUnit) == "function" and select(2, pcall(UnitIsUnit, u, "player")) == true)
            local isOnline = true
            if type(UnitIsConnected) == "function" then
                local okO, conn = pcall(UnitIsConnected, u)
                if okO and conn == false then isOnline = false end
            elseif onlineByName[key] == false then
                isOnline = false
            end
            local uMap = unitMapID(u)
            local z = zoneByName[key] or unitZone(u) or (isSelf and realZone) or ""
            local zLow = z ~= "" and z:lower() or nil
            local onTaxi = isSelf and playerOnTaxi or isUnitOnTaxi(u)
            rawList[#rawList + 1] = {
                unit = u,
                raw = raw,
                isSelf = isSelf,
                isOnline = isOnline,
                uMap = uMap,
                zone = z,
                zLow = zLow,
                onTaxi = onTaxi,
            }
            if isOnline and not onTaxi and zLow and not PartyGPS.IsCapitalZone(z) then
                local entry = zoneCounts[zLow]
                if not entry then
                    entry = { count = 0, label = z, mapID = uMap }
                    zoneCounts[zLow] = entry
                end
                entry.count = entry.count + 1
                if not entry.mapID and uMap then entry.mapID = uMap end
            end
        end
    end

    local myZone = safeStr(targetZone)
    local myZones = {}
    local myMapID = nil
    if myZone then
        myZones[myZone:lower()] = true
    elseif inDungeonInst then
        if type(GetInstanceInfo) == "function" then
            local instName = safeStr((GetInstanceInfo()))
            if instName then
                myZone = instName
                myZones[instName:lower()] = true
            end
        end
        if realZone then
            myZone = myZone or realZone
            myZones[realZone:lower()] = true
        end
        local pMapZone = unitZone("player")
        if pMapZone then myZones[pMapZone:lower()] = true end
        myMapID = unitMapID("player")
    else
        local playerGroundedLow = (not playerOnTaxi and realZone and not PartyGPS.IsCapitalZone(realZone))
            and realZone:lower() or nil
        local bestLow, bestEntry = nil, nil
        for zLow, entry in pairs(zoneCounts) do
            if not bestEntry or entry.count > bestEntry.count
                or (entry.count == bestEntry.count and zLow == playerGroundedLow)
                or (entry.count == bestEntry.count and bestLow ~= playerGroundedLow and zLow < bestLow) then
                bestLow, bestEntry = zLow, entry
            end
        end
        if bestEntry then
            myZone = bestEntry.label
            myZones[bestLow] = true
            myMapID = bestEntry.mapID
            if bestLow == playerGroundedLow then
                local pMapZone = unitZone("player")
                if pMapZone and not PartyGPS.IsCapitalZone(pMapZone) then myZones[pMapZone:lower()] = true end
                myMapID = myMapID or unitMapID("player")
            end
        elseif playerGroundedLow then
            myZone = realZone
            myZones[playerGroundedLow] = true
            myMapID = unitMapID("player")
        end
    end

    local members = {}
    local arrived, transit, city, offline = 0, 0, 0, 0
    local myZoneLow = myZone and myZone:lower() or nil
    for i = 1, #rawList do
        local r = rawList[i]
        local z = r.zone
        if z == "" and r.isSelf and myZone and not r.onTaxi then z = myZone end
        local zLow = z ~= "" and z:lower() or nil
        local isArrived = false
        if r.isOnline and not r.onTaxi and (myZoneLow or inDungeonInst) then
            if zLow and myZones[zLow] then
                isArrived = true
            elseif inDungeonInst and myZoneLow and zLow and (zLow:find(myZoneLow, 1, true) or myZoneLow:find(zLow, 1, true)) then
                isArrived = true
            elseif myMapID and r.uMap and r.uMap == myMapID then
                isArrived = true
            elseif inDungeonInst and (r.isSelf or (type(UnitIsVisible) == "function" and select(2, pcall(UnitIsVisible, r.unit)) == true)) then
                isArrived = true
            end
        end
        local bucket
        if not r.isOnline then
            bucket = "offline"
            offline = offline + 1
        elseif isArrived then
            bucket = "arrived"
            arrived = arrived + 1
        elseif not r.onTaxi and PartyGPS.IsCapitalZone(z) then
            bucket = "city"
            city = city + 1
        else
            bucket = "transit"
            transit = transit + 1
        end
        members[#members + 1] = {
            unit = r.unit,
            name = displayName(r.unit, r.raw),
            zone = z,
            bucket = bucket,
        }
    end

    local BUCKET_ORDER = { arrived = 1, transit = 2, city = 3, offline = 4 }
    sort(members, function(a, b)
        local oa, ob = BUCKET_ORDER[a.bucket] or 9, BUCKET_ORDER[b.bucket] or 9
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)

    return {
        members = members,
        arrived = arrived,
        transit = transit,
        city = city,
        offline = offline,
        targetZone = myZone,
        inInstance = inDungeonInst,
    }
end

function PartyGPS.InferPostZone(post)
    if type(post) ~= "table" then return nil, nil end
    local txt = safeStr(post.text)
    if txt then
        local low = txt:lower()
        for i = 1, #ENTRANCE_PATTERNS do
            if low:find(ENTRANCE_PATTERNS[i], 1, true) then
                return textL("gpsAtEntrance", "At entrance"), "arrived"
            end
        end
    end
    local sender = safeStr(post.sender)
    if sender and type(GetNumGuildMembers) == "function" and type(GetGuildRosterInfo) == "function" then
        local targetKey = sender:gsub("%s*%-[^%-]*$", ""):lower()
        local okN, n = pcall(GetNumGuildMembers)
        for i = 1, min(200, tonumber(okN and n or 0) or 0) do
            local okG, gName, _, _, _, _, gZone = pcall(GetGuildRosterInfo, i)
            if okG and safeStr(gName) and gName:gsub("%s*%-[^%-]*$", ""):lower() == targetKey and safeStr(gZone) then
                return gZone, PartyGPS.IsCapitalZone(gZone) and "city" or "transit"
            end
        end
    end
    return nil, nil
end

local function updatePillText(pill, snap)
    if not (pill and pill.label and snap) then return end
    pill.label:SetText(format(
        textL("gpsSummaryFmt", "GPS: Ready %d · En route %d · City %d"),
        snap.arrived, snap.transit, snap.city
    ))
    pill.label:SetTextColor(0.84, 0.93, 1.0)
    if type(pill.label.GetStringWidth) == "function" and type(pill.SetWidth) == "function" then
        local w = max(218, math.floor((pill.label:GetStringWidth() or 196) + 22))
        pill:SetWidth(w)
    end
end

local function ensureGpsUI()
    if gpsPill then return gpsPill end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local ok, pill = pcall(CreateFrame, "Button", "BayzUIPartyGPSPill", UIParent, "BackdropTemplate")
    if not ok or not pill then ok, pill = pcall(CreateFrame, "Button", "BayzUIPartyGPSPill", UIParent) end
    if not ok or not pill then return nil end
    pill:SetSize(218, 22)
    pill:SetPoint("TOP", UIParent, "TOP", 0, -54)
    pill:SetFrameStrata("HIGH")
    pill:SetMovable(true)
    pill:RegisterForDrag("LeftButton")
    pill:SetScript("OnDragStart", pill.StartMoving)
    pill:SetScript("OnDragStop", pill.StopMovingOrSizing)
    if pill.SetBackdrop then
        pcall(pill.SetBackdrop, pill, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pcall(pill.SetBackdropColor, pill, 0.07, 0.10, 0.14, 0.92)
        pcall(pill.SetBackdropBorderColor, pill, 0.28, 0.45, 0.62, 0.92)
    end
    local lbl = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("CENTER")
    pill.label = lbl
    pill._tick = 0
    pill:SetScript("OnUpdate", function(self, elapsed)
        self._tick = (self._tick or 0) + (elapsed or 0)
        if self._tick < 3.0 then return end
        self._tick = 0
        if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
        PartyGPS.RefreshUI()
    end)
    pill:SetScript("OnClick", function()
        if gpsPanel and gpsPanel:IsShown() then
            gpsPanel:Hide()
        else
            PartyGPS.ShowPanel()
        end
    end)
    pill:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            pcall(self.SetBackdropBorderColor, self, 0.50, 0.78, 1.0, 1.0)
        end
        local snap = PartyGPS.CollectSnapshot()
        updatePillText(self, snap)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(textL("gpsTipTitle", "Party / Raid GPS"), 0.52, 0.80, 1.0)
        GameTooltip:AddLine(textL("gpsTipDesc", "Shows how many party or raid members are at the gathering zone, en route, or in a capital city."), 0.90, 0.94, 0.98, true)
        if snap and snap.targetZone and snap.targetZone ~= "" then
            GameTooltip:AddLine(format(textL("gpsTargetZoneFmt", "Target zone: %s"), snap.targetZone), 0.50, 0.85, 0.69)
        end
        if snap and #snap.members > 0 then
            GameTooltip:AddLine(" ")
            local COLORS = {
                arrived = { 0.28, 0.92, 0.44 },
                transit = { 1.00, 0.82, 0.30 },
                city    = { 0.49, 0.78, 1.00 },
                offline = { 0.54, 0.58, 0.63 },
            }
            local shown = min(8, #snap.members)
            for i = 1, shown do
                local m = snap.members[i]
                local c = COLORS[m.bucket] or { 0.93, 0.94, 0.95 }
                local tag = textL("gpsBucket_" .. m.bucket, m.bucket)
                local z = m.zone ~= "" and m.zone or textL("gpsUnknownZone", "Unknown")
                GameTooltip:AddDoubleLine("[" .. tag .. "] " .. m.name, z, c[1], c[2], c[3], 0.75, 0.80, 0.86)
            end
            if #snap.members > shown then
                GameTooltip:AddLine(format("+%d", #snap.members - shown), 0.65, 0.72, 0.78)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(textL("gpsTipHint", "Click: Toggle member list · Drag: Move"), 1.0, 0.84, 0.30, true)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then
            pcall(self.SetBackdropBorderColor, self, 0.28, 0.45, 0.62, 0.92)
        end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    pill:Hide()
    gpsPill = pill
    return pill
end

function PartyGPS.ShowPanel(preSnap)
    if not gpsPanel and type(CreateFrame) == "function" and UIParent then
        local ok, p = pcall(CreateFrame, "Frame", "BayzUIPartyGPSPanel", UIParent, "BackdropTemplate")
        if not ok or not p then ok, p = pcall(CreateFrame, "Frame", "BayzUIPartyGPSPanel", UIParent) end
        if ok and p then
            p:SetSize(268, 160)
            p:SetPoint("TOP", gpsPill or UIParent, "BOTTOM", 0, -4)
            p:SetFrameStrata("DIALOG")
            if p.SetBackdrop then
                pcall(p.SetBackdrop, p, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
                pcall(p.SetBackdropColor, p, 0.07, 0.09, 0.12, 0.96)
                pcall(p.SetBackdropBorderColor, p, 0.25, 0.36, 0.46, 0.95)
            end
            p.rows = {}
            for i = 1, 10 do
                local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 18)
                fs:SetPoint("TOPRIGHT", -10, -8 - (i - 1) * 18)
                if fs.SetJustifyH then fs:SetJustifyH("LEFT") end
                if fs.SetWordWrap then fs:SetWordWrap(false) end
                p.rows[i] = fs
            end
            p:Hide()
            if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BayzUIPartyGPSPanel" end
            gpsPanel = p
        end
    end
    if not gpsPanel then return end
    local snap = preSnap or PartyGPS.CollectSnapshot()
    if gpsPill then updatePillText(gpsPill, snap) end
    local shown = min(10, #snap.members)
    gpsPanel:SetHeight(max(44, 16 + shown * 18))
    local COLORS = {
        arrived = "|cff48eb70",
        transit = "|cffffd24c",
        city    = "|cff7cc6ff",
        offline = "|cff8a95a1",
    }
    for i = 1, 10 do
        local m = snap.members[i]
        if m then
            local c = COLORS[m.bucket] or "|cffeeeff2"
            local z = m.zone ~= "" and m.zone or textL("gpsUnknownZone", "Unknown")
            gpsPanel.rows[i]:SetText(format("%s[%s]|r %s · %s", c, textL("gpsBucket_" .. m.bucket, m.bucket), m.name, z))
            gpsPanel.rows[i]:Show()
        else
            gpsPanel.rows[i]:Hide()
        end
    end
    gpsPanel:Show()
end

function PartyGPS.RefreshUI()
    if not isEnabled() then
        if gpsPill then gpsPill:Hide() end
        if gpsPanel then gpsPanel:Hide() end
        return false
    end
    local snap = PartyGPS.CollectSnapshot()
    if #snap.members <= 1 or (snap.inInstance and snap.transit == 0 and snap.city == 0 and snap.offline == 0) then
        if gpsPill then gpsPill:Hide() end
        if gpsPanel then gpsPanel:Hide() end
        return false
    end
    local pill = ensureGpsUI()
    if not pill then return false end
    updatePillText(pill, snap)
    pill:Show()
    if gpsPanel and gpsPanel:IsShown() then PartyGPS.ShowPanel(snap) end
    return true
end

local evFrame = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
if evFrame then
    for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "UNIT_AREA", "PLAYER_ENTERING_WORLD" }) do
        pcall(evFrame.RegisterEvent, evFrame, ev)
    end
    evFrame:SetScript("OnEvent", function()
        PartyGPS.RefreshUI()
    end)
end
