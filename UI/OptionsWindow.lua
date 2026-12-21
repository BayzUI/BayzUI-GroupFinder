local _, ns = ...
local ipairs, pairs, rawget, type, wipe = ipairs, pairs, rawget, type, wipe
local format = string.format

local settingsWin, canvasHandle

local function tr(ko, en)
    local active = ns.GetActiveLang and ns:GetActiveLang() or "koKR"
    return active == "koKR" and ko or en
end

local function blockedCount()
    if not (ns.db and type(ns.db.blocked) == "table") then return 0 end
    local n = 0
    for _ in pairs(ns.db.blocked) do n = n + 1 end
    return n
end

function ns.ShowDonatePopup()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({
            url = ns.DONATE_URL,
            icon = ns.MEDIA_PATH .. "Icon",
            text = tr,
        })
    end
end

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local langOptions = function()
        local out = {}
        for i, v in ipairs(ns.LANGUAGE_OPTIONS or {}) do
            out[i] = { value = v[1], text = v[2] }
        end
        return out
    end

    local function toggleRow(dbKey, labelKey, after)
        return {
            kind = "toggle",
            key = dbKey,
            text = function() return ns:L(labelKey) end,
            get = function() return ns.db[dbKey] and true or false end,
            set = function(v)
                ns.db[dbKey] = v and true or false
                if after then after(v) end
                ns.RefreshMainWindow()
            end,
        }
    end

    settingsWin = lib.New({
        name = "BayzUIGroupFinderConfig",
        title = ns.TITLE,
        subtitle = function() return ns:L("settingsSub") end,
        icon = ns.MEDIA_PATH .. "Icon",
        accent = ns.Style.accent,
        text = tr,
        place = function() return ns.db and ns.db.frames and ns.db.frames.settings end,
        onMove = function(p, rp, x, y)
            if ns.db and ns.db.frames then ns.db.frames.settings = { p, rp, x, y } end
        end,
        tabs = {
            {
                key = "collect",
                text = function() return ns:L("optTabCollect") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secCollect") end,
                        rows = {
                            { kind = "note", key = "liveStatus", lines = 1,
                                tip = function() return ns:L("optStatusTip") end,
                                text = function()
                                    local counts = ns.CountByCategory and ns.CountByCategory() or {}
                                    local lfg = ns.GetJoinedLFGChannel and ns.GetJoinedLFGChannel()
                                    local lfgTxt = lfg and format(ns:L("kpiChanIn"), lfg.id) or ns:L("kpiChanOut")
                                    local lid = ns.CurrentLayerInfo and ns.CurrentLayerInfo() or nil
                                    local lst = ns.GetLayerSwapStatus and ns.GetLayerSwapStatus() or {}
                                    local layerTxt = lid and format(ns:L("kpiLayer"), lid, lst.otherPeers or 0)
                                        or format(ns:L("kpiLayerOff"), lst.otherPeers or 0)
                                    local notes = ns.ListPlayerNotes and #ns.ListPlayerNotes("") or 0
                                    return format(ns:L("optStatusSummary"), #(ns.Posts or {}), counts.mylevel or 0,
                                        lfgTxt, layerTxt, blockedCount(), notes)
                                end },
                            { kind = "choice", key = "language", list = true,
                                text = function() return ns:L("language") end,
                                options = langOptions,
                                get = function() return ns.db.language end,
                                set = function(code)
                                    ns.db.language = code
                                    ns.RefreshMainWindow()
                                    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
                                end },
                            toggleRow("collectChannel", "optChannels"),
                            toggleRow("collectSay", "optSay"),
                            toggleRow("collectGuild", "optGuild"),
                            toggleRow("autoJoinLFG", "optAutoJoin", function() ns.EnsureLFGChannel(true) end),
                            { kind = "edit", key = "joinChannels", maxLetters = 120,
                                text = function() return ns:L("optJoinChannels") end,
                                placeholder = function() return ns:L("joinPlaceholder") end,
                                tip = function() return ns:L("joinHint") end,
                                get = function() return ns.db.joinChannels or "" end,
                                set = function(text)
                                    if text ~= ns.db.joinChannels then
                                        ns.db.joinChannels = text
                                        ns.EnsureLFGChannel()
                                    end
                                end },
                            { kind = "number", key = "expireMinutes",
                                text = function() return ns:L("optExpire") end,
                                min = 3, max = 30, step = 1, bigStep = 5,
                                get = function() return ns.db.expireMinutes or 10 end,
                                format = function(v) return format(ns:L("minutes"), v) end,
                                set = function(v)
                                    ns.db.expireMinutes = v
                                    ns.PrunePosts()
                                    ns.RefreshMainWindow()
                                end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("secView") .. " · " .. ns:L("secAlert") end,
                        rows = {
                            toggleRow("myLevelOnly", "optMyLevel"),
                            toggleRow("hideBoost", "optHideBoost"),
                            toggleRow("autoTranslate", "optAutoTranslate"),
                            toggleRow("langMatchWhisper", "optLangMatchWhisper"),
                            toggleRow("showIcon", "optIcon", function(v) ns.SetLauncherShown(v) end),
                            toggleRow("alertMyLevel", "optAlertMyLevel"),
                            toggleRow("alertWishlist", "optAlertWishlist"),
                            toggleRow("alertSound", "optSound"),
                            { kind = "note", key = "watchHint", lines = 2,
                                text = function() return ns:L("watchHint") end },
                        },
                    },
                },
            },
            {
                key = "manage",
                text = function() return ns:L("optTabManage") end,
                sections = {
                    {
                        column = 1,
                        text = function() return ns:L("secGreet") end,
                        rows = {
                            toggleRow("greetSelf", "optGreetSelf"),
                            toggleRow("greetWelcome", "optGreetWelcome"),
                            toggleRow("thankBuffs", "optThankBuffs"),
                            toggleRow("companionLog", "optCompanionLog"),
                            toggleRow("companionToast", "optCompanionToast"),
                            toggleRow("chatAdFilter", "optChatAdFilter"),
                            toggleRow("whisperInbox", "optWhisperInbox", function()
                                if ns.ChatShield then ns.ChatShield.RefreshInboxUI() end
                            end),
                            toggleRow("partyGps", "optPartyGps", function()
                                if ns.PartyGPS then ns.PartyGPS.RefreshUI() end
                            end),
                            toggleRow("layerGuildOnly", "optLayerGuildOnly"),
                            toggleRow("layerAutoLeave", "optLayerAutoLeave"),
                        },
                    },
                    {
                        column = 2,
                        text = function() return ns:L("optSecTools") end,
                        rows = {
                            { kind = "action", key = "openMain", text = function() return ns:L("panelOpen") end,
                                run = function() ns.ToggleMainWindow("browse") end },
                            { kind = "action", key = "unblock",
                                enabled = function() return blockedCount() > 0 end,
                                text = function() return format(ns:L("unblock"), blockedCount()) end,
                                run = function()
                                    wipe(ns.db.blocked)
                                    ns.RefreshMainWindow()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return ns:L("resetPos") end,
                                run = function(w)
                                    ns.ResetMainWindowPosition()
                                    ns.db.frames.icon = nil
                                    ns.db.frames.settings = nil
                                    local icon = _G.BayzUI_GroupFinderIcon
                                    if icon then
                                        icon:ClearAllPoints()
                                        ns.PlaceLauncherDefault(icon)
                                    end
                                    if w then w:ResetPlace() end
                                end },
                            { kind = "donate", key = "donate", run = function() ns.ShowDonatePopup() end },
                        },
                    },
                },
            },
        },
    })
    return settingsWin
end

function ns:ToggleOptions()
    if not self.db then return end
    local w = ensureWindow()
    if w then w:Toggle() end
end

function ns:RegisterBlizzardOptions()
    if canvasHandle then return end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = ns.TITLE,
            frameName = "BayzUIGroupFinderOptionsPanel",
            icon = ns.MEDIA_PATH .. "Icon",
            accent = ns.Style.accent,
            command = "/bzgf config",
            text = tr,
            desc = function() return ns:L("panelDesc") end,
            openText = function() return (ns:L("settings") or "설정") .. " (/bzgf config)" end,
            mainText = function() return ns:L("panelOpen") end,
            onOpen = function() ns:ToggleOptions() end,
            onMain = function() ns.ToggleMainWindow("browse") end,
            hint = function() return ns:L("panelHint") end,
        })
    end
end

SLASH_BAYZUIGROUPFINDER1 = "/bzgf"
SLASH_BAYZUIGROUPFINDER2 = "/파티찾기"
SLASH_BAYZUIGROUPFINDER3 = "/bayzuigroupfinder"

SlashCmdList.BAYZUIGROUPFINDER = function(msg)
    if not ns.db then
        ns.Print(ns:L("waiting"))
        return
    end
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "config" or msg == "options" or msg == "설정" then
        ns:ToggleOptions()
    elseif msg == "donate" or msg == "후원" then
        ns.ShowDonatePopup()
    elseif msg == "post" or msg == "모집" then
        ns.ToggleMainWindow("compose")
    elseif msg == "layer" or msg == "swap" or msg == "위상" then
        if ns.RequestLayerSwap then ns.RequestLayerSwap() end
    elseif msg == "channels" or msg == "채널" then
        ns.PrintChannels()
    elseif msg == "clear" then
        ns.ClearPosts()
    elseif msg == "icon" or msg == "아이콘" then
        ns.db.frames.icon = nil
        ns.SetLauncherShown(true)
        ns.PlaceLauncherDefault(ns.CreateLauncher())
    elseif msg:match("^lang") then
        local arg = msg:match("^%S+%s+(%S+)")
        local norm = arg and ns.LANG_ALIASES[arg]
        if not norm then
            ns.Print("/bzgf lang auto | ko | en | de | fr | es | ru | cn | tw")
            return
        end
        ns.db.language = norm
        if settingsWin then settingsWin:Refresh() end
        if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
        ns.RefreshMainWindow()
        ns.Print(ns:L("language") .. ": " .. norm .. " (" .. ns:GetActiveLang() .. ")")
    elseif msg == "debug" then
        ns.debug = not ns.debug
        ns.Print("debug: " .. (ns.debug and "on" or "off"))
    else
        ns.ToggleMainWindow()
    end
end
