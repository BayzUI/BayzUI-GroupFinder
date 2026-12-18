local ADDON_NAME, ns = ...
local type, ipairs, pairs, pcall, tonumber = type, ipairs, pairs, pcall, tonumber

local Greeter = {}
ns.Greeter = Greeter

local function isSecret(value)
    return ns.IsSecret and ns.IsSecret(value) or false
end

local function opt(key)
    return ns.db and ns.db[key] == true
end

local function mainTalentTree()

    local tooltipAddon = _G.BayzUI_Tooltip
    if type(tooltipAddon) == "table" and type(tooltipAddon.GetPlayerTalentTreeName) == "function" then
        local ok, name = pcall(tooltipAddon.GetPlayerTalentTreeName)
        if ok and type(name) == "string" and name ~= "" and not isSecret(name) then return name end
    end
    if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
    local ok, tabs = pcall(GetNumTalentTabs)
    if not ok or type(tabs) ~= "number" then return nil end
    local bestName, bestPoints = nil, 0
    for tab = 1, math.min(tabs, 3) do
        local okTab, a1, a2, a3, a4, a5 = pcall(GetTalentTabInfo, tab)
        if okTab and a1 ~= nil then

            local name, points
            if type(a1) == "number" then
                name, points = a2, tonumber(a5)
            else
                name, points = a1, tonumber(a3)
            end

            if (not points or points == 0) and GetNumTalents and GetTalentInfo then
                local okNum, num = pcall(GetNumTalents, tab)
                if okNum and type(num) == "number" then
                    local sum = 0
                    for index = 1, num do
                        local okInfo, r1, _, _, _, r5 = pcall(GetTalentInfo, tab, index)
                        if okInfo then
                            if type(r1) == "table" then
                                sum = sum + (tonumber(r1.rank) or 0)
                            else
                                sum = sum + (tonumber(r5) or 0)
                            end
                        end
                    end
                    points = sum
                end
            end
            if type(name) == "string" and points and points > bestPoints then
                bestName, bestPoints = name, points
            end
        end
    end
    return bestName
end

local function selfIntroduction()
    local level = UnitLevel and UnitLevel("player")
    if isSecret(level) or type(level) ~= "number" then level = nil end
    local className = UnitClass and UnitClass("player")
    if isSecret(className) or type(className) ~= "string" then className = nil end
    if not (level and className) then return nil end
    local tree = mainTalentTree()
    local who = tree and (tree .. " " .. className) or className
    return ns:L("greetSelfText"):format(level, who)
end

local function groupChannel()
    if IsInRaid and IsInRaid() then return nil end
    local instanceCat = LE_PARTY_CATEGORY_INSTANCE
    if instanceCat and IsInGroup and IsInGroup(instanceCat) then return "INSTANCE_CHAT" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

local function chatLocked()
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and not isSecret(locked) and locked then return true end
    end
    return false
end

local function say(text, tries)
    if not text or text == "" then return end
    local channel = groupChannel()
    if not channel then return end
    if chatLocked() then
        tries = (tries or 0) + 1
        if tries <= 15 then C_Timer.After(2, function() say(text, tries) end) end
        return
    end
    local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
    if type(fn) == "function" then pcall(fn, text, channel) end
end

local inGroup = false
local members = {}
local welcomeQueued = false
local pendingWelcome = {}

local function currentMembers()
    local list = {}
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) then
            local guid = UnitGUID(unit)
            if guid and not isSecret(guid) then list[guid] = true end
        end
    end
    return list
end

local function memberName(guid)
    for i = 1, 4 do
        local unit = "party" .. i
        local unitGuid = UnitExists(unit) and UnitGUID(unit)
        if unitGuid and not isSecret(unitGuid) and unitGuid == guid then
            local name, second = UnitName(unit)
            if type(name) == "string" and name ~= "" and not isSecret(name)
                and name ~= (_G.UNKNOWNOBJECT or "") then
                if type(second) == "string" and second ~= "" and not isSecret(second) then
                    local realm = GetRealmName and GetRealmName() or ""
                    local normalized = GetNormalizedRealmName and GetNormalizedRealmName() or ""
                    if second ~= realm and second ~= normalized and second ~= realm:gsub("%s+", "") then
                        return name .. " " .. second
                    end
                end
                return name
            end
        end
    end
    return nil
end

local function welcomeLine(guids)
    local names, suffix = {}, ns:L("greetNameSuffix")
    if suffix == "greetNameSuffix" then suffix = "" end
    for _, guid in ipairs(guids) do
        local name = memberName(guid)
        if name then names[#names + 1] = name .. suffix end
    end
    if #names == 0 then return ns:L("greetWelcomeText") end
    return ns:L("greetWelcomeNamed"):format(table.concat(names, ", "))
end

local function queueWelcome(guid)
    if guid then pendingWelcome[#pendingWelcome + 1] = guid end
    if welcomeQueued then return end
    welcomeQueued = true

    C_Timer.After(2, function()
        welcomeQueued = false
        local guids = pendingWelcome
        pendingWelcome = {}
        if opt("greetWelcome") then say(welcomeLine(guids)) end
    end)
end

local function onRoster()
    local nowInGroup = (IsInGroup and IsInGroup()) and not (IsInRaid and IsInRaid()) or false
    if not nowInGroup then
        inGroup, members = false, {}
        return
    end
    local now = currentMembers()
    if not inGroup then
        inGroup = true
        local leader = UnitIsGroupLeader and UnitIsGroupLeader("player")
        if leader and not isSecret(leader) then

            for guid in pairs(now) do queueWelcome(guid) end
            if not next(now) then queueWelcome() end
        else

            C_Timer.After(2, function()
                if opt("greetSelf") then say(selfIntroduction()) end
            end)
        end
    else
        for guid in pairs(now) do
            if not members[guid] then queueWelcome(guid) end
        end
    end
    members = now
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "GROUP_ROSTER_UPDATE")
pcall(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then

        inGroup = (IsInGroup and IsInGroup()) and not (IsInRaid and IsInRaid()) or false
        members = inGroup and currentMembers() or {}
        return
    end
    pcall(onRoster)
end)

local THANK_AGAIN = 300
local THANK_GAP = 3
local THANK_QUEUE = 3
local thankedAt = {}
local thankQueue = {}
local lastThank, thankTimer, quietUntil = -100, false, 0

local function clock()
    return (GetTime and GetTime()) or 0
end

local function truthy(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, ...)
    return ok and not isSecret(value) and value and true or false
end

local function thankBlocked()
    if truthy(InCombatLockdown) or truthy(UnitAffectingCombat, "player") then return true end
    if truthy(IsInInstance) then return true end
    return chatLocked()
end

local function sendThanks()
    thankTimer = false
    if #thankQueue == 0 then return end
    local wait = THANK_GAP - (clock() - lastThank)
    if wait > 0 then
        thankTimer = true
        C_Timer.After(wait, sendThanks)
        return
    end
    local item = table.remove(thankQueue, 1)
    if opt("thankBuffs") and not thankBlocked() and type(DoEmote) == "function" then

        if item.name or not truthy(UnitExists, "target") then
            thankedAt[item.key] = clock()
            lastThank = clock()
            pcall(DoEmote, "THANK", item.name)
        end
    end
    if #thankQueue > 0 then
        thankTimer = true
        C_Timer.After(THANK_GAP, sendThanks)
    end
end

local function queueThanks(key, name)
    local at = thankedAt[key]
    if at and clock() - at < THANK_AGAIN then return end
    for _, item in ipairs(thankQueue) do
        if item.key == key then return end
    end
    if #thankQueue >= THANK_QUEUE then return end
    thankQueue[#thankQueue + 1] = { key = key, name = name }
    if not thankTimer then sendThanks() end
end

local function strangerName(unit)
    if type(unit) ~= "string" or unit == "" or isSecret(unit) then return nil end
    if not truthy(UnitExists, unit) or not truthy(UnitIsPlayer, unit) then return nil end
    if truthy(UnitIsUnit, unit, "player") or truthy(UnitInParty, unit) or truthy(UnitInRaid, unit) then return nil end
    local ok, name = pcall(UnitName, unit)
    if not ok or type(name) ~= "string" or name == "" or isSecret(name) or name == (_G.UNKNOWNOBJECT or "") then return nil end
    return name
end

local function field(aura, key)
    local ok, value = pcall(function() return aura[key] end)
    if not ok or isSecret(value) then return nil end
    return value
end

local function onPlayerAura(info)
    if not opt("thankBuffs") or clock() < quietUntil then return end
    if type(info) ~= "table" or info.isFullUpdate or type(info.addedAuras) ~= "table" then return end
    if thankBlocked() then return end
    for _, aura in ipairs(info.addedAuras) do
        if type(aura) == "table" and field(aura, "isHelpful") == true and field(aura, "isFromPlayerOrPlayerPet") == true then
            local unit = field(aura, "sourceUnit")
            if type(unit) == "string" and unit ~= "" then
                local name = strangerName(unit)
                if name then
                    local okGuid, guid = pcall(UnitGUID, unit)
                    local key = (okGuid and type(guid) == "string" and not isSecret(guid)) and guid or name
                    queueThanks(key, name)
                end
            elseif unit == nil then

                queueThanks("?", nil)
            end
        end
    end
end

local auraEvents = CreateFrame("Frame")
pcall(auraEvents.RegisterUnitEvent, auraEvents, "UNIT_AURA", "player")
pcall(auraEvents.RegisterEvent, auraEvents, "PLAYER_ENTERING_WORLD")
auraEvents:SetScript("OnEvent", function(_, event, _, info)
    if event == "PLAYER_ENTERING_WORLD" then

        quietUntil = clock() + 5
        return
    end
    pcall(onPlayerAura, info)
end)
