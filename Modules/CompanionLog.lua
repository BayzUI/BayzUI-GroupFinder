local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local format, sort, min, concat = string.format, table.sort, math.min, table.concat

local CompanionLog = {}
ns.CompanionLog = CompanionLog

local MAX_RECORDS = 300
local TOAST_DURATION = 25
local BACK_SECONDS = 30 * 60      -- back in the same dungeon within this time: the same run
local OVER_SECONDS = 180          -- alive outside, still in the group, for this long: the run is over

local dungeonID = 0

local activeRun = nil
local sessionReunited = {}
local toastFrame = nil
local toastToken = 0

local function isEnabled()
    return not ns.db or ns.db.companionLog ~= false
end

local function isToastEnabled()
    return isEnabled() and (not ns.db or ns.db.companionToast ~= false)
end

local function normalizeKey(name)
    name = ns.SafeString and ns.SafeString(name) or (type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or nil)
    if not name then return nil end
    local base = name:gsub("%s*%-[^%-]*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if base == "" then return nil end
    return base:lower(), base
end

local function fullUnitName(unit)
    if type(UnitName) ~= "function" then return nil end
    local ok, first, second = pcall(UnitName, unit)
    if not ok then return nil end
    first = ns.SafeString and ns.SafeString(first) or (type(first) == "string" and first or nil)
    second = ns.SafeString and ns.SafeString(second) or (type(second) == "string" and second or nil)
    if not first or first == "" then return nil end
    local realm = type(GetRealmName) == "function" and GetRealmName() or nil
    realm = ns.SafeString and ns.SafeString(realm) or (type(realm) == "string" and realm or nil)
    if second and second ~= "" and second ~= realm then
        return first .. " " .. second
    end
    return first
end

local function store()
    if not ns.db then return nil end
    if type(ns.db.companionLogDB) ~= "table" then ns.db.companionLogDB = {} end
    return ns.db.companionLogDB
end

local function enforceCap(db)
    local keys = {}
    for k, rec in pairs(db) do
        keys[#keys + 1] = { k = k, at = tonumber(rec and rec.lastAt) or 0, pinned = (rec and rec.tag ~= nil) }
    end
    if #keys <= MAX_RECORDS then return end
    sort(keys, function(a, b)
        if a.pinned ~= b.pinned then return not a.pinned end
        if a.at ~= b.at then return a.at < b.at end
        return a.k < b.k
    end)
    for i = 1, #keys - MAX_RECORDS do
        db[keys[i].k] = nil
    end
end

local function textL(key, fallback)
    if type(ns.L) == "function" then
        local v = ns:L(key)
        if v and v ~= key then return v end
    end
    return fallback
end

function CompanionLog.GetRecord(rawName)
    local db = store()
    if not db then return nil end
    local key = normalizeKey(rawName)
    if not key then return nil end
    return db[key]
end

function CompanionLog.SetTag(rawName, tag)
    local db = store()
    local key, clean = normalizeKey(rawName)
    if not (db and key) then return nil end
    local rec = db[key]
    if not rec then
        rec = {
            key = key,
            name = clean,
            runs = 0,
            lastAt = (type(time) == "function" and time()) or 0,
            lastDate = (type(date) == "function" and date("%m-%d")) or "",
            lastInstance = "",
        }
        db[key] = rec
    end
    if tag == "good" or tag == "warn" then
        rec.tag = (rec.tag == tag) and nil or tag
    else
        rec.tag = nil
    end
    return rec
end

function CompanionLog.GetSummary(unitOrName, fallbackName)
    if not isEnabled() then return nil end
    local priv = rawget(_G, "BayzUI_Privacy")
    if type(priv) == "table" and type(priv.Active) == "function" then
        local okP, active = pcall(priv.Active, "tooltip")
        if okP and active == true then return nil end
    end
    local name
    if type(unitOrName) == "string" and (unitOrName == "target" or unitOrName == "mouseover"
        or unitOrName:find("^party%d+$") or unitOrName:find("^raid%d+$") or unitOrName:find("^nameplate%d+$")) then
        name = fullUnitName(unitOrName)
    end
    if not name then name = fallbackName or unitOrName end
    local rec = CompanionLog.GetRecord(name)
    if not rec or ((tonumber(rec.runs) or 0) <= 0 and not rec.tag) then return nil end
    local runs = tonumber(rec.runs) or 0
    local inst = (type(rec.lastInstance) == "string" and rec.lastInstance ~= "") and rec.lastInstance or nil
    local base
    if runs > 0 and inst then
        base = format(textL("compSummaryFmt", "%d runs · %s"), runs, inst)
    elseif runs > 0 then
        base = format(textL("compRunsOnlyFmt", "%d runs"), runs)
    else
        base = inst or ""
    end
    if rec.tag == "good" then
        local tagTxt = textL("compTagGood", "★")
        base = base ~= "" and (base .. " " .. tagTxt) or tagTxt
    elseif rec.tag == "warn" then
        local tagTxt = textL("compTagWarn", "⚠")
        base = base ~= "" and (base .. " " .. tagTxt) or tagTxt
    end
    return base ~= "" and base or nil
end

local function currentRoster()
    local units = {}
    local isRaid = type(IsInRaid) == "function" and IsInRaid()
    local count = type(GetNumGroupMembers) == "function" and tonumber(GetNumGroupMembers()) or 0
    if isRaid then
        for i = 1, min(40, count) do units[#units + 1] = "raid" .. i end
    else
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    local meKey = normalizeKey(fullUnitName("player") or "")
    local out = {}
    for _, u in ipairs(units) do
        local nm = fullUnitName(u)
        local k, clean = normalizeKey(nm)
        if k and k ~= meKey then
            local cls
            if type(UnitClass) == "function" then
                local okC, _, cFile = pcall(UnitClass, u)
                if okC then cls = ns.SafeString and ns.SafeString(cFile) or cFile end
            end
            out[#out + 1] = { key = k, name = clean, class = cls }
        end
    end
    return out
end

local function wallTime()
    return (type(time) == "function" and time()) or 0
end

local function unitFlag(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return false end
    local ok, on = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(on)) then return false end
    return on == true
end

local function unitGUID(unit)
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
    return guid
end

-- The run is saved, so that a reload or a disconnect inside does not count everybody again.
local function setRun(run)
    activeRun = run
    if ns.db then ns.db.companionRun = run end
end

local restored = false
local function restoreRun()
    if restored or not ns.db then return end
    restored = true
    local run = ns.db.companionRun
    if type(run) == "table" and type(run.seen) == "table" and type(run.list) == "table"
        and run.who == unitGUID("player") and wallTime() - (tonumber(run.lastAt) or 0) < BACK_SECONDS then
        activeRun = run
    else
        ns.db.companionRun = nil
    end
end

function CompanionLog.RecordInstanceMembers(instName)
    if not isEnabled() then return 0 end
    local db = store()
    if not db then return 0 end
    instName = ns.SafeString and ns.SafeString(instName) or (type(instName) == "string" and instName or "")
    if instName == "" then return 0 end

    local now = (type(time) == "function" and time()) or 0
    local stamp = (type(date) == "function" and date("%m-%d")) or ""
    restoreRun()
    local run = activeRun
    if not run or run.instance ~= instName or (run.leftAt and now - run.leftAt >= BACK_SECONDS) then
        if run and not run.toasted and #run.list > 0 then CompanionLog.ShowRunToast(run) end
        setRun({ instance = instName, seen = {}, list = {}, startedAt = now, who = unitGUID("player") })
    end
    activeRun.leftAt, activeRun.lastAt = nil, now

    local added = 0
    for _, m in ipairs(currentRoster()) do
        if not activeRun.seen[m.key] then
            activeRun.seen[m.key] = true
            activeRun.list[#activeRun.list + 1] = m
            local rec = db[m.key]
            if type(rec) ~= "table" then
                rec = { key = m.key, name = m.name, runs = 0 }
                db[m.key] = rec
            end
            rec.name = m.name
            if m.class then rec.class = m.class end
            rec.runs = (tonumber(rec.runs) or 0) + 1
            rec.lastInstance = instName
            rec.lastAt = now
            rec.lastDate = stamp
            added = added + 1
        end
    end
    if added > 0 then enforceCap(db) end
    return added
end

local MAX_REUNION_SINGLE = 3
local MAX_REUNION_WARN_SINGLE = 2
local MAX_REUNION_BATCH_NAMES = 3

local function reunionPriority(tag)
    if tag == "warn" then return 1 end
    if tag == "good" then return 2 end
    return 3
end

function CompanionLog.CheckReunion()
    if not isEnabled() then return 0 end
    local db = store()
    if not db then return 0 end
    local found = {}
    for _, m in ipairs(currentRoster()) do
        if not sessionReunited[m.key] and (not activeRun or not activeRun.seen[m.key]) then
            local rec = db[m.key]
            if type(rec) == "table" and ((tonumber(rec.runs) or 0) > 0 or rec.tag) then
                sessionReunited[m.key] = true
                local sum = CompanionLog.GetSummary(m.name)
                if sum then
                    found[#found + 1] = {
                        name = m.name,
                        sum = sum,
                        tag = rec.tag,
                        runs = tonumber(rec.runs) or 0,
                    }
                end
            end
        end
    end
    local alerts = #found
    if alerts == 0 or type(ns.Print) ~= "function" then return alerts end
    if alerts <= MAX_REUNION_SINGLE then
        for i = 1, alerts do
            local item = found[i]
            ns.Print(format(textL("compReunionFmt", "Reunited with %s — %s"), item.name, item.sum))
        end
        return alerts
    end
    sort(found, function(a, b)
        local pa, pb = reunionPriority(a.tag), reunionPriority(b.tag)
        if pa ~= pb then return pa < pb end
        if a.runs ~= b.runs then return a.runs > b.runs end
        return a.name < b.name
    end)
    local warnPrinted, rest = 0, {}
    for i = 1, alerts do
        local item = found[i]
        if item.tag == "warn" and warnPrinted < MAX_REUNION_WARN_SINGLE then
            warnPrinted = warnPrinted + 1
            ns.Print(format(textL("compReunionFmt", "Reunited with %s — %s"), item.name, item.sum))
        else
            rest[#rest + 1] = item
        end
    end
    if #rest > 0 then
        local names = {}
        local shown = min(#rest, MAX_REUNION_BATCH_NAMES)
        for i = 1, shown do
            names[i] = rest[i].name
        end
        local listText = concat(names, ", ")
        if #rest > shown then
            listText = format(textL("compReunionMoreFmt", "%s +%d more"), listText, #rest - shown)
        end
        ns.Print(format(textL("compReunionBatchFmt", "Reunited (%d): %s"), #rest, listText))
    end
    return alerts
end

local function ensureToast()
    if toastFrame then return toastFrame end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local ok, f = pcall(CreateFrame, "Frame", "BayzUICompanionToast", UIParent, "BackdropTemplate")
    if not ok or not f then ok, f = pcall(CreateFrame, "Frame", "BayzUICompanionToast", UIParent) end
    if not ok or not f then return nil end
    f:SetSize(288, 136)
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 150)
    f:SetFrameStrata("DIALOG")
    if f.SetBackdrop then
        pcall(f.SetBackdrop, f, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pcall(f.SetBackdropColor, f, 0.07, 0.09, 0.12, 0.95)
        pcall(f.SetBackdropBorderColor, f, 0.25, 0.36, 0.46, 0.95)
    end
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetPoint("TOPRIGHT", -26, -8)
    if title.SetJustifyH then title:SetJustifyH("LEFT") end
    f.title = title

    local close = CreateFrame("Button", nil, f)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", -6, -6)
    local cf = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cf:SetPoint("CENTER")
    cf:SetText("×")
    close:SetScript("OnClick", function() f:Hide() end)

    f.rows = {}
    for i = 1, 4 do
        local row = CreateFrame("Frame", nil, f)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 10, -28 - (i - 1) * 24)
        row:SetPoint("TOPRIGHT", -10, -28 - (i - 1) * 24)
        local nm = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nm:SetPoint("LEFT", 0, 0)
        nm:SetWidth(155)
        if nm.SetJustifyH then nm:SetJustifyH("LEFT") end
        local btnGood = CreateFrame("Button", nil, row, "BackdropTemplate")
        btnGood:SetSize(46, 18)
        btnGood:SetPoint("RIGHT", -50, 0)
        local bgf = btnGood:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bgf:SetPoint("CENTER")
        btnGood.label = bgf
        local btnWarn = CreateFrame("Button", nil, row, "BackdropTemplate")
        btnWarn:SetSize(46, 18)
        btnWarn:SetPoint("RIGHT", 0, 0)
        local bwf = btnWarn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bwf:SetPoint("CENTER")
        btnWarn.label = bwf
        row.nameText, row.btnGood, row.btnWarn = nm, btnGood, btnWarn
        f.rows[i] = row
    end
    f:Hide()
    toastFrame = f
    return f
end

function CompanionLog.ShowRunToast(run)
    if not isToastEnabled() then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if type(run) ~= "table" or type(run.list) ~= "table" or #run.list == 0 then return false end
    local f = ensureToast()
    if not f then return false end
    f.title:SetText(format(textL("compToastTitle", "Run complete: %s"), run.instance or ""))
    f.title:SetTextColor(0.55, 0.80, 1.0)
    local shown = min(4, #run.list)
    f:SetHeight(34 + shown * 24)
    for i = 1, 4 do
        local row = f.rows[i]
        local member = run.list[i]
        if member then
            row.nameText:SetText(member.name)
            row.btnGood.label:SetText(textL("compGood", "★"))
            row.btnWarn.label:SetText(textL("compWarn", "⚠"))
            local function paintButtons()
                local rec = CompanionLog.GetRecord(member.name)
                local tag = rec and rec.tag
                row.btnGood.label:SetTextColor(tag == "good" and 1.0 or 0.65, tag == "good" and 0.84 or 0.72, tag == "good" and 0.20 or 0.78)
                row.btnWarn.label:SetTextColor(tag == "warn" and 1.0 or 0.65, tag == "warn" and 0.35 or 0.72, tag == "warn" and 0.35 or 0.78)
            end
            paintButtons()
            row.btnGood:SetScript("OnClick", function() CompanionLog.SetTag(member.name, "good"); paintButtons() end)
            row.btnWarn:SetScript("OnClick", function() CompanionLog.SetTag(member.name, "warn"); paintButtons() end)
            row.btnGood:SetScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(textL("compGood", "★"), 1.0, 0.84, 0.20)
                GameTooltip:AddLine(textL("compGoodTip", "Mark as good companion (saved locally, shown in tooltips & reunions)"), 0.92, 0.95, 0.98, true)
                GameTooltip:Show()
            end)
            row.btnGood:SetScript("OnLeave", function(self)
                if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            row.btnWarn:SetScript("OnEnter", function(self)
                if not GameTooltip then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(textL("compWarn", "⚠"), 1.0, 0.42, 0.36)
                GameTooltip:AddLine(textL("compWarnTip", "Mark as caution (saved locally, shown in tooltips & reunions)"), 0.92, 0.95, 0.98, true)
                GameTooltip:Show()
            end)
            row.btnWarn:SetScript("OnLeave", function(self)
                if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            row:Show()
        else
            row:Hide()
        end
    end
    f:Show()
    toastToken = toastToken + 1
    local mine = toastToken
    if C_Timer and type(C_Timer.After) == "function" then
        pcall(C_Timer.After, TOAST_DURATION, function()
            if toastFrame and toastToken == mine then toastFrame:Hide() end
        end)
    end
    return true
end

-- Outside: dead or on the way back is not the end. It is over once the group is gone or the player stays away.
local function outside()
    restoreRun()
    local run = activeRun
    if not run then return end
    local now = wallTime()
    if not run.leftAt then
        run.leftAt, run.lastAt = now, now
        if C_Timer and type(C_Timer.After) == "function" then
            pcall(C_Timer.After, OVER_SECONDS + 1, function() CompanionLog.EvaluateEnvironment() end)
        end
    end
    local grouped = type(GetNumGroupMembers) == "function" and (tonumber(GetNumGroupMembers()) or 0) > 1
    if grouped and (unitFlag("UnitIsDeadOrGhost", "player") or now - run.leftAt < OVER_SECONDS) then return end
    if not run.toasted then
        if #run.list == 0 or CompanionLog.ShowRunToast(run) or not (InCombatLockdown and InCombatLockdown()) then
            run.toasted = true
        end
    end
    if not grouped and run.toasted then setRun(nil) end
end

-- Enemies carry the number of the dungeon copy they stand in: another number is another run of the same dungeon.
function CompanionLog.CheckCopy()
    local run = activeRun
    if not run or run.leftAt or not isEnabled() then return end
    local guid = unitGUID("target")
    if not guid or not unitFlag("UnitCanAttack", "player", "target") then return end
    local map, copy = guid:match("^Creature%-%d+%-%d+%-(%d+)%-(%d+)%-")
    if not copy or tonumber(map) ~= dungeonID then return end
    if run.copy and run.copy ~= copy then
        setRun(nil)
        CompanionLog.EvaluateEnvironment()
        run = activeRun
    end
    if run then run.copy = copy end
end

function CompanionLog.EvaluateEnvironment()
    if not isEnabled() then return end
    local inInst, instType = false, "none"
    if type(IsInInstance) == "function" then
        local ok, i1, i2 = pcall(IsInInstance)
        if ok then inInst, instType = i1 == true, i2 or "none" end
    end
    if inInst and (instType == "party" or instType == "raid") then
        local instName = type(GetInstanceInfo) == "function" and select(1, GetInstanceInfo()) or ""
        dungeonID = type(GetInstanceInfo) == "function" and tonumber((select(8, GetInstanceInfo()))) or 0
        CompanionLog.RecordInstanceMembers(instName)
    else
        outside()
    end
end

ns.GetCompanionSummary = CompanionLog.GetSummary
ns.SetCompanionTag = CompanionLog.SetTag
ns.GetCompanionRecord = CompanionLog.GetRecord

local api = rawget(_G, "BayzUI_GroupFinder")
if type(api) ~= "table" then
    api = {}
    _G.BayzUI_GroupFinder = api
end
api.GetCompanionSummary = CompanionLog.GetSummary
api.GetCompanionRecord = CompanionLog.GetRecord
api.SetCompanionTag = CompanionLog.SetTag

local evFrame = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
if evFrame then
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE",
        "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }) do
        pcall(evFrame.RegisterEvent, evFrame, ev)
    end
    evFrame:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_TARGET_CHANGED" then
            CompanionLog.CheckCopy()
        elseif ev == "PLAYER_LOGOUT" then
            if activeRun and not activeRun.leftAt then activeRun.lastAt = wallTime() end
        elseif ev == "PLAYER_REGEN_ENABLED" then
            if activeRun and activeRun.leftAt and not activeRun.toasted then CompanionLog.EvaluateEnvironment() end
        elseif ev == "GROUP_ROSTER_UPDATE" then
            CompanionLog.CheckReunion()
            CompanionLog.EvaluateEnvironment()
        else
            CompanionLog.EvaluateEnvironment()
        end
    end)
end
