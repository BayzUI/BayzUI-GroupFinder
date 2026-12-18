local _, ns = ...
local type, ipairs, pcall, select = type, ipairs, pcall, select

local LFG_HINTS = {
    "파티찾기", "lookingforgroup", "suchenachgruppe", "recherchedegroupe",
    "buscargrupo", "поискспутников", "寻求组队", "尋求組隊",
}

local function compact(name)
    return (ns.LowerText(name or ""):gsub("%s+", ""))
end

function ns.IsLFGChannelName(name)
    if type(name) ~= "string" or ns.IsSecret(name) then return false end
    local key = compact(name)
    for _, hint in ipairs(LFG_HINTS) do
        if key:find(hint, 1, true) then return true end
    end
    return false
end

function ns.GetServerChannels()
    local out = {}
    if type(EnumerateServerChannels) ~= "function" then return out end
    local ok, list = pcall(function() return { EnumerateServerChannels() } end)
    if not ok or type(list) ~= "table" then return out end
    for _, name in ipairs(list) do
        if type(name) == "string" and not ns.IsSecret(name) and name ~= "" then out[#out + 1] = name end
    end
    return out
end

function ns.GetJoinedChannels()
    local out = {}
    if type(GetChannelName) ~= "function" then return out end
    for index = 1, 20 do
        local ok, id, name = pcall(GetChannelName, index)
        if ok and type(id) == "number" and id > 0 and type(name) == "string" and not ns.IsSecret(name) and name ~= "" then
            out[#out + 1] = { id = id, name = name }
        end
    end
    return out
end

function ns.GetJoinedLFGChannel()
    for _, channel in ipairs(ns.GetJoinedChannels()) do
        if ns.IsLFGChannelName(channel.name) then return channel end
    end
    return nil
end

function ns.FindLFGServerChannel()
    for _, name in ipairs(ns.GetServerChannels()) do
        if ns.IsLFGChannelName(name) then return name end
    end
    return nil
end

local GENERAL_NAMES = {
    "공개", "general", "allgemein", "général", "geral", "generale", "общий", "综合", "綜合",
}

function ns.IsGeneralChannelName(name)
    if type(name) ~= "string" or ns.IsSecret(name) then return false end
    local key = compact(name:match("^(.-)%s+%-%s") or name)
    for _, word in ipairs(GENERAL_NAMES) do
        if key == word then return true end
    end
    return false
end

function ns.GetJoinedGeneralChannel()
    for _, channel in ipairs(ns.GetJoinedChannels()) do
        if ns.IsGeneralChannelName(channel.name) then return channel end
    end
    return nil
end

function ns.GetCustomChannelNames()
    local out = {}
    local text = ns.db and ns.db.joinChannels or ""
    for name in tostring(text):gmatch("[^,]+") do
        name = name:gsub("^%s+", ""):gsub("%s+$", "")
        if name ~= "" then out[#out + 1] = name end
    end
    return out
end

local function isJoined(name)
    local ok, id = pcall(GetChannelName, name)
    return ok and type(id) == "number" and id > 0
end

local function joinChannel(name)
    if isJoined(name) then return end
    local join = (C_ChatInfo and type(C_ChatInfo.JoinChannelByName) == "function" and C_ChatInfo.JoinChannelByName)
        or (type(JoinChannelByName) == "function" and JoinChannelByName)
        or (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
    if join then pcall(join, name) end
end

local HOLD_NAME = "BayzUIGFHold"
local holding = false

local function after(seconds, fn)
    if C_Timer and C_Timer.After then C_Timer.After(seconds, fn) else fn() end
end

local function channelAt(index)
    local ok, id, name = pcall(GetChannelName, index)
    if ok and type(id) == "number" and id == index and type(name) == "string" and not ns.IsSecret(name) then
        return name
    end
    return nil
end

local function isHoldName(name)
    return type(name) == "string" and not ns.IsSecret(name) and name:lower():find(HOLD_NAME:lower(), 1, true) == 1
end

local function leaveChannel(name)
    local leave = (C_ChatInfo and type(C_ChatInfo.LeaveChannelByName) == "function" and C_ChatInfo.LeaveChannelByName)
        or (type(LeaveChannelByName) == "function" and LeaveChannelByName)
    if leave and isJoined(name) then pcall(leave, name) end
end

local function withFirstSlotHeld(joinFn)
    if holding then return end
    if ns.GetJoinedGeneralChannel() or channelAt(1) then joinFn() return end
    holding = true
    local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
        or (C_ChatInfo and type(C_ChatInfo.JoinChannelByName) == "function" and C_ChatInfo.JoinChannelByName)
        or (type(JoinChannelByName) == "function" and JoinChannelByName)
    if join then pcall(join, HOLD_NAME) end
    local tries = 0
    local function step()
        tries = tries + 1
        if isHoldName(channelAt(1)) or tries >= 8 then

            joinFn()
            after(4, function()
                leaveChannel(HOLD_NAME)
                holding = false
            end)
        else
            after(0.5, step)
        end
    end
    after(0.5, step)
end

do
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
    if type(addFilter) == "function" then

        local function holdFilter(_, _, _, _, _, channelString, _, _, _, _, channelBaseName)
            return isHoldName(channelBaseName) or isHoldName(channelString)
        end
        for _, event in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER",
            "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE", "CHAT_MSG_CHANNEL" }) do
            pcall(addFilter, event, holdFilter)
        end
    end
end

local lfgJoinedOnce = false
local lfgLeftByPlayer = false
local lastLoadingTime = 0
local movingLFG = false
local movedThisSession = false

local function leftOnPurpose(index, channelString)
    if type(index) ~= "number" or ns.IsSecret(index) or index <= 0 then
        index = type(channelString) == "string" and not ns.IsSecret(channelString)
            and tonumber(channelString:match("^%s*(%d+)%.")) or nil
    end
    return index ~= 1
end

local JOIN_DELAY = 15
local GENERAL_WAIT = 60
local CHECK_EVERY = 3
local ORDER_FIX = 2

local function nowTime()
    return type(GetTime) == "function" and GetTime() or 0
end

local function inInstance()
    if type(IsInInstance) ~= "function" then return false end
    local ok, inside = pcall(IsInInstance)
    return ok and inside == true
end

local worldAt, firstWorldAt = nil, nil

local function channelState()
    if not worldAt then return "later" end
    local now = nowTime()
    if now - worldAt < JOIN_DELAY then return "wait" end
    if ns.GetJoinedGeneralChannel() then return "ready" end
    if now - (firstWorldAt or worldAt) < GENERAL_WAIT then return "wait" end

    if inInstance() then return "later" end
    return "ready"
end

local function characterKey()
    local guid = UnitGUID and UnitGUID("player")
    if type(guid) ~= "string" or ns.IsSecret(guid) then return nil end
    return guid
end

local function savedLeft(value)
    local key = characterKey()
    if not (key and ns.db) then return false end
    if type(ns.db.lfgLeft) ~= "table" then ns.db.lfgLeft = {} end
    if value ~= nil then ns.db.lfgLeft[key] = value or nil end
    return ns.db.lfgLeft[key] == true
end

local function fixLFGOrder()
    local key = characterKey()
    if not (key and ns.db) then return false end
    if type(ns.db.lfgOrderFixed) ~= "table" then ns.db.lfgOrderFixed = {} end
    if ns.db.lfgOrderFixed[key] == ORDER_FIX then return true end
    local lfg, general = ns.GetJoinedLFGChannel(), ns.GetJoinedGeneralChannel()
    if not (lfg and general) then return false end
    local swap = C_ChatInfo and type(C_ChatInfo.SwapChatChannelsByChannelIndex) == "function"
        and C_ChatInfo.SwapChatChannelsByChannelIndex
    if swap and lfg.id < general.id then
        if InCombatLockdown and InCombatLockdown() then return false end
        pcall(swap, lfg.id, general.id)
    end
    ns.db.lfgOrderFixed[key] = ORDER_FIX
    return true
end

local checkQueued = false
local function checkLater(seconds)
    if checkQueued or not (C_Timer and C_Timer.After) then return end
    checkQueued = true
    C_Timer.After(seconds, function()
        checkQueued = false
        ns.EnsureLFGChannel()
    end)
end

function ns.JoinLFGChannelNow()
    lfgLeftByPlayer = false
    savedLeft(false)
    if ns.GetJoinedLFGChannel() then return true end
    local locale = type(GetLocale) == "function" and GetLocale() or ""
    local name = ns.FindLFGServerChannel() or (locale == "koKR" and "파티찾기" or "LookingForGroup")
    withFirstSlotHeld(function() joinChannel(name) end)
    return true
end

function ns.EnsureLFGChannel(fromOption)
    if not ns.db then return end
    if fromOption == true then
        lfgLeftByPlayer = false
        lfgJoinedOnce = false
        savedLeft(false)
    end
    if savedLeft() then lfgLeftByPlayer = true end
    if ns.GetJoinedLFGChannel() then
        lfgJoinedOnce = true
        fixLFGOrder()
    end
    local state = channelState()
    if state == "wait" then
        local left = worldAt and (JOIN_DELAY - (nowTime() - worldAt)) or 0
        checkLater(left > 0 and left or CHECK_EVERY)
        return
    elseif state == "later" then
        return
    end
    local locale = type(GetLocale) == "function" and GetLocale() or ""
    local lfgName = ns.FindLFGServerChannel() or (locale == "koKR" and "파티찾기" or "LookingForGroup")

    local lfg = ns.GetJoinedLFGChannel()
    if lfg and lfg.id == 1 and not ns.GetJoinedGeneralChannel() and not movedThisSession and not holding then
        movedThisSession = true
        movingLFG = true
        leaveChannel(lfg.name)
        after(1.5, function()
            withFirstSlotHeld(function() joinChannel(lfgName) end)
            after(8, function() movingLFG = false end)
        end)
        return
    end
    local need = not ns.GetJoinedLFGChannel() and ns.db.autoJoinLFG and not lfgJoinedOnce and not lfgLeftByPlayer
    for _, name in ipairs(ns.GetCustomChannelNames()) do
        if not isJoined(name) then need = true end
    end
    if need then
        withFirstSlotHeld(function()
            for _, name in ipairs(ns.GetCustomChannelNames()) do joinChannel(name) end
            if not ns.GetJoinedLFGChannel() and ns.db.autoJoinLFG and not lfgJoinedOnce and not lfgLeftByPlayer then

                joinChannel(lfgName)
            end
        end)
    end
    C_Timer.After(2, function() if ns.NotifyPostsChanged then ns.NotifyPostsChanged() end end)
end

function ns.PrintChannels()
    local joined = {}
    for _, channel in ipairs(ns.GetJoinedChannels()) do
        joined[#joined + 1] = channel.id .. ". " .. channel.name .. (ns.IsLFGChannelName(channel.name) and " *" or "")
    end
    ns.Print(ns:L("channelsJoined") .. ": " .. (#joined > 0 and table.concat(joined, ", ") or "-"))
    local server = ns.GetServerChannels()
    ns.Print(ns:L("channelsServer") .. ": " .. (#server > 0 and table.concat(server, ", ") or "-"))
    local lfg = ns.FindLFGServerChannel()
    ns.Print(ns:L("channelsLFG") .. ": " .. (lfg or "-"))
end

local watcher = CreateFrame("Frame")
pcall(watcher.RegisterEvent, watcher, "PLAYER_ENTERING_WORLD")
pcall(watcher.RegisterEvent, watcher, "PLAYER_LEAVING_WORLD")
pcall(watcher.RegisterEvent, watcher, "CHANNEL_UI_UPDATE")
pcall(watcher.RegisterEvent, watcher, "CHAT_MSG_CHANNEL_NOTICE")
pcall(watcher.RegisterEvent, watcher, "PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        lastLoadingTime = nowTime()
        worldAt = lastLoadingTime
        firstWorldAt = firstWorldAt or worldAt
        local isInitialLogin = ...
        if isInitialLogin == true then savedLeft(false) end

        checkLater(JOIN_DELAY)
    elseif event == "PLAYER_LEAVING_WORLD" then
        lastLoadingTime = nowTime()
    elseif event == "PLAYER_REGEN_ENABLED" then

        fixLFGOrder()
    elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
        local notice = ...
        local channelName = select(9, ...)
        local channelString = select(4, ...)
        if ns.IsSecret(notice) then return end
        local isLFG = ns.IsLFGChannelName(channelName) or ns.IsLFGChannelName(channelString)
        if isLFG and notice == "YOU_LEFT" then

            if nowTime() - lastLoadingTime > 5 and not movingLFG then
                if leftOnPurpose(select(8, ...), channelString) then
                    lfgLeftByPlayer = true
                    savedLeft(true)
                else

                    lfgJoinedOnce = false
                    checkLater(CHECK_EVERY)
                end
            end
        elseif isLFG and (notice == "YOU_JOINED" or notice == "YOU_CHANGED") then
            lfgJoinedOnce = true
            lfgLeftByPlayer = false
            savedLeft(false)
            C_Timer.After(1, fixLFGOrder)
        elseif (notice == "YOU_JOINED" or notice == "YOU_CHANGED")
            and (ns.IsGeneralChannelName(channelName) or ns.IsGeneralChannelName(channelString)) then

            C_Timer.After(1, fixLFGOrder)
        end
    elseif ns.NotifyPostsChanged then
        ns.NotifyPostsChanged()
    end
end)
