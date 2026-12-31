local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall = type, pairs, ipairs, tonumber, tostring, pcall
local tinsert, tremove, wipe = table.insert, table.remove, wipe

ns.Posts = {}
local postBySender = {}
local listeners = {}
local nextId = 0

local LFG_WORDS = {
    "lfg", "lf group", "lf grp", "looking for group", "lf party",
    "파티구", "팟구", "파티찾", "팟찾", "껴주", "끼워", "데려가", "구직",
}

local NOT_LFG_WORDS = { "파티구성", "팟구성", "파티구인", "팟구인", "파티구하는분", "팟구하는분" }
local LFM_WORDS = {
    "lfm", "lf1m", "lf2m", "lf3m", "lf4m", "lf",
    "구함", "구해", "구합", "구하는", "구인", "모집", "오실분", "모십", "모셔", "갈분", "가실분", "갈사람", "급구", "자리남", "남은자리",
}
local BOOST_WORDS = { "boost", "boosting", "carry", "버스", "쩔" }
local TRADE_WORDS = { "wts", "wtb", "wtt", "selling", "buying", "팝니다", "삽니다", "판매", "구매", "시세", "경매장", "싸게", "가격", "골드" }
local GUILD_WORDS = { "길드", "guild" }
local GUILD_AD_WORDS = { "모집", "영입", "가입", "모십", "모셔", "구합", "구해", "환영", "recruit", "recruiting" }

local GUILD_MEMBER_WORDS = { "길드원", "길원" }

local GROUP_WORDS = { "파티", "팟", "파원", "인원", "group", "grp", "party" }
local QUEST_WORDS = { "퀘", "quest", "엘리트", "정예", "elite" }
local ROLE_WORDS = {
    tank   = { "tank", "tanks", "탱" },
    healer = { "heal", "heals", "healer", "healers", "힐" },
    dps    = { "dps", "dd", "rdps", "mdps", "딜" },
}

local ROLE_NOISE = { "힐즈", "힐스", "탱탱" }

local NEED_MARKERS = { "구합", "구해", "구함", "구하", "모십", "모셔", "오세요", "오실", "급구", "구인", "need", "lf", "lfm" }
local HAVE_MARKERS = { "대기", "있음", "있어", "있습", "확정", "보유", "출발" }
local HAVE_PREFIX = { have = true, got = true }

local function isLatin(word)
    return not word:find("[\128-\255]")
end

local function escapePattern(word)
    return (word:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local function joinShort(s)
    s = s:gsub("(%a)'(%a)", "%1%2")
    return (s:gsub("(%a):(%a)%f[%A]", "%1%2"))
end

local function compile(words)
    local out = {}
    for _, word in ipairs(words) do
        word = ns.LowerText(word)
        if isLatin(word) then

            word = joinShort(word):gsub("%p", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
        end
        local plain = (word:gsub("%s+", ""))
        if isLatin(word) then
            out[#out + 1] = { latin = true, alpha = word:find("%a") ~= nil,
                pattern = "%f[%w]" .. escapePattern(word) .. "%f[^%w]", plain = plain }
        else
            out[#out + 1] = { latin = false, plain = plain }
        end
    end
    return out
end

local function hasAny(matchers, msg)
    for _, m in ipairs(matchers) do
        if m.latin then

            if (msg.hasLatin ~= false or not m.alpha) and msg.spaced:find(m.pattern) then return true end
        elseif msg.compact:find(m.plain, 1, true) then
            return true
        end
    end
    return false
end

local function longestMatch(matchers, msg)
    local best
    for _, m in ipairs(matchers) do
        local found
        if m.latin then
            found = (msg.hasLatin ~= false or not m.alpha) and msg.spaced:find(m.pattern) ~= nil
        else
            found = msg.compact:find(m.plain, 1, true) ~= nil
        end
        if found and (not best or #m.plain > #best) then best = m.plain end
    end
    return best
end

local M = {
    lfg = compile(LFG_WORDS), lfm = compile(LFM_WORDS), boost = compile(BOOST_WORDS),
    trade = compile(TRADE_WORDS), guild = compile(GUILD_WORDS), guildAd = compile(GUILD_AD_WORDS),
    quest = compile(QUEST_WORDS), guildMember = compile(GUILD_MEMBER_WORDS), group = compile(GROUP_WORDS),
    tank = compile(ROLE_WORDS.tank), healer = compile(ROLE_WORDS.healer), dps = compile(ROLE_WORDS.dps),
}

local dungeonMatchers = {}
for _, dungeon in ipairs(ns.Dungeons) do
    local words = {}
    for _, word in ipairs(dungeon.keys or {}) do words[#words + 1] = word end
    for _, name in pairs(dungeon.name or {}) do words[#words + 1] = name end
    dungeonMatchers[#dungeonMatchers + 1] = { dungeon = dungeon, matchers = compile(words) }
end

local function normalize(text)
    local lower = ns.LowerText(text)
    for _, noise in ipairs(ROLE_NOISE) do lower = lower:gsub(noise, " ") end
    local spaced = " " .. joinShort(lower):gsub("%p", " "):gsub("%s+", " ") .. " "
    spaced = spaced:gsub("%f[%w]dm me%f[^%w]", " ")
    return { lower = lower, spaced = spaced, compact = (lower:gsub("%s+", "")), hasLatin = spaced:find("%a") ~= nil }
end

local function rolesIn(piece)
    local found = {}
    local probe = { lower = piece, spaced = " " .. piece:gsub("%p", " ") .. " ", compact = (piece:gsub("%s+", "")),
        hasLatin = piece:find("%a") ~= nil }
    if hasAny(M.tank, probe) then found.tank = true end
    if hasAny(M.healer, probe) then found.healer = true end
    if hasAny(M.dps, probe) then found.dps = true end
    return found
end

local function hasMarker(token, list)
    for _, word in ipairs(list) do
        if isLatin(word) then
            if token:find("%f[%w]" .. word .. "%f[^%w]") then return true end
        elseif token:find(word, 1, true) then
            return true
        end
    end
    return false
end

function ns.ParseRoles(lower)
    local need, have, pending = {}, {}, {}
    local haveMode = false
    local function flush(into)
        for role in pairs(pending) do into[role] = true end
        pending = {}
    end
    for token in lower:gmatch("%S+") do
        local bare = token:gsub("%p", "")
        if HAVE_PREFIX[bare] then
            flush(need)
            haveMode = true
        else
            for piece in token:gmatch("[^,/%.]+") do
                for role in pairs(rolesIn(piece)) do
                    if haveMode then have[role] = true else pending[role] = true end
                end
            end
            if hasMarker(token, HAVE_MARKERS) then
                flush(have)
            elseif hasMarker(token, NEED_MARKERS) then
                flush(need)
                haveMode = false
            end
        end
    end
    flush(need)
    return { tank = need.tank, healer = need.healer, dps = need.dps }
end

function ns.ParseMessage(text)
    local clean = ns.StripCodes(text)
    if clean == "" then return nil end
    local msg = normalize(clean)

    local isGuildAd = hasAny(M.guildMember, msg) or (hasAny(M.guild, msg) and hasAny(M.guildAd, msg))
    if isGuildAd then return nil end

    local keys, seen, word = {}, {}, {}
    for _, entry in ipairs(dungeonMatchers) do
        local found = longestMatch(entry.matchers, msg)
        if found then
            keys[#keys + 1] = entry.dungeon.key
            seen[entry.dungeon.key] = true
            word[entry.dungeon.key] = found
        end
    end

    for i = #keys, 1, -1 do
        local mine = word[keys[i]]
        for _, other in ipairs(keys) do
            local theirs = word[other]
            if other ~= keys[i] and #theirs > #mine and theirs:find(mine, 1, true) then
                seen[keys[i]] = nil
                tremove(keys, i)
                break
            end
        end
    end

    local direMaulWing = seen.dme or seen.dmw or seen.dmn
    local stratWing = seen.stratlive or seen.stratud
    if seen.stratlive and msg.compact:find("스칼렛스트라솔름", 1, true) and not msg.compact:gsub("스칼렛", ""):find("스칼", 1, true) then
        seen.scholo = nil
        for i = #keys, 1, -1 do if keys[i] == "scholo" then tremove(keys, i) end end
    end
    if ns.DungeonByKey.stratud and msg.compact:find("후문", 1, true) and (#keys == 0 or (#keys == 1 and seen.strat)) then
        if not seen.stratud then
            seen.stratud = true
            keys[#keys + 1] = "stratud"
        end
        stratWing = true
    end
    for i = #keys, 1, -1 do
        local key = keys[i]
        if key == "sm" and (seen.smgy or seen.smlib or seen.smarm or seen.smcath) then tremove(keys, i)
        elseif key == "dmaul" and direMaulWing then tremove(keys, i)
        elseif key == "strat" and stratWing then tremove(keys, i)

        elseif key == "dm" and direMaulWing then tremove(keys, i) end
    end

    local roles = ns.ParseRoles(msg.lower)
    local hasRole = roles.tank or roles.healer or roles.dps

    local lfgMsg = msg
    for _, word in ipairs(NOT_LFG_WORDS) do
        if msg.compact:find(word, 1, true) then
            local compact = lfgMsg.compact:gsub(word, "|")
            lfgMsg = { lower = msg.lower, spaced = msg.spaced, compact = compact, hasLatin = msg.hasLatin }
        end
    end
    local kind
    if hasAny(M.lfg, lfgMsg) then
        kind = "lfg"
    elseif hasAny(M.lfm, msg) or msg.spaced:find("%f[%w]lf%d%d?m%f[%W]") then
        kind = "lfm"
    end
    local boost = hasAny(M.boost, msg)

    if #keys == 0 then
        if not kind then return nil end
        if hasAny(M.trade, msg) and not boost then return nil end

        local explicit = msg.spaced:find("%f[%w]lf[mg1-9]") or hasAny(M.group, msg) or hasRole or hasAny(M.quest, msg)
        if not explicit then return nil end
        keys[1] = hasAny(M.quest, msg) and "quest" or "other"
    elseif not kind then

        if not hasRole and not boost then return nil end
        kind = "lfm"
    end

    local need = tonumber(msg.spaced:match("%f[%w]lf(%d%d?)m%f[%W]")) or tonumber(msg.compact:match("%f[%d](%d%d?)명"))
    local have, capacity = msg.compact:match("%f[%d](%d%d?)/(%d%d?)%f[%D]")
    have, capacity = tonumber(have), tonumber(capacity)
    if not capacity or capacity ~= ns:GetGroupCapacity(keys[1]) or have > capacity then have, capacity = nil, nil end
    local level = tonumber(msg.compact:match("(%d%d?)렙")) or tonumber(msg.compact:match("(%d%d?)레벨"))
        or tonumber(msg.spaced:match("lvl ?(%d%d?)")) or tonumber(msg.spaced:match("level (%d%d?)"))

    return {
        text = clean,
        display = ns.DisplayText(text),
        kind = kind,
        keys = keys,
        key = keys[1],
        roles = roles,
        boost = boost or nil,
        need = need,
        have = have,
        capacity = capacity,
        level = level,
    }
end

function ns.OnPostsChanged(fn)
    listeners[#listeners + 1] = fn
end

local notifyPending = false
local function notify()
    if notifyPending then return end
    notifyPending = true
    C_Timer.After(0.4, function()
        notifyPending = false
        for _, fn in ipairs(listeners) do pcall(fn) end
    end)
end
ns.NotifyPostsChanged = notify

local function removePost(post)
    for i, p in ipairs(ns.Posts) do
        if p == post then tremove(ns.Posts, i) break end
    end
    if postBySender[post.sender] == post then postBySender[post.sender] = nil end
end

function ns.PrunePosts()
    local db = ns.db
    if not db then return end
    local limit = (db.expireMinutes or 10) * 60
    local now = GetTime()
    local changed = false
    for i = #ns.Posts, 1, -1 do
        local post = ns.Posts[i]
        if now - post.time > limit then
            postBySender[post.sender] = nil
            tremove(ns.Posts, i)
            changed = true
        end
    end
    while #ns.Posts > 300 do
        local post = tremove(ns.Posts)
        postBySender[post.sender] = nil
        changed = true
    end
    if changed then notify() end
end

function ns.ClearPosts()
    wipe(ns.Posts)
    wipe(postBySender)
    notify()
end

function ns.RemovePlayerPosts(sender)
    local post = postBySender[sender]
    if post then removePost(post) end
    notify()
end

function ns.PostVisible(post)
    local db = ns.db
    if post.hidden or db.blocked[post.sender] then return false end
    if post.kind == "lfm" and not db.showLFM then return false end
    if post.kind == "lfg" and not db.showLFG then return false end
    if post.boost and db.hideBoost then return false end

    local wantTank, wantHeal, wantDps = db.filterTank, db.filterHealer, db.filterDps
    if wantTank or wantHeal or wantDps then
        local roles = type(post.roles) == "table" and post.roles or nil
        if not roles or not ((wantTank and roles.tank) or (wantHeal and roles.healer) or (wantDps and roles.dps)) then
            return false
        end
    end
    if db.myLevelOnly and ns.DungeonByKey[post.key] then
        local fits = false
        for _, key in ipairs(post.keys) do
            if ns:DungeonFitsLevel(key) then fits = true break end
        end
        if not fits then return false end
    end
    return true
end

local CUSTOM_DUNGEONS = {
    thanes = true, rol = true, excav = true, dala = true,
    drowned = true, krol = true, alcaz = true, blackmaw = true, shaper = true,
}
ns.CustomDungeonKeys = CUSTOM_DUNGEONS

local function postInCategory(post, category)
    if category == "all" then return true end
    if category == "mylevel" then
        for _, key in ipairs(post.keys) do
            if ns:DungeonFitsLevel(key) then return true end
        end
        return false
    end
    if category == "raid" then
        for _, key in ipairs(post.keys) do
            local dungeon = ns.DungeonByKey[key]
            if dungeon and dungeon.raidSize ~= nil then return true end
        end
        return false
    end
    if category == "custom" then
        for _, key in ipairs(post.keys) do
            if CUSTOM_DUNGEONS[key] then return true end
        end
        return false
    end
    local sizeWant = type(category) == "string" and tonumber(category:match("^size:(%d+)$"))
    if sizeWant then
        for _, key in ipairs(post.keys) do
            local dungeon = ns.DungeonByKey[key]
            if dungeon and ns:GetGroupCapacity(key) == sizeWant then return true end
        end
        return false
    end
    for _, key in ipairs(post.keys) do
        if key == category then return true end
        local dungeon = ns.DungeonByKey[key]
        if dungeon and dungeon.parent == category then return true end
    end
    return false
end

local frozen, snapshotText
local hideSequence = 0
function ns.IsBrowsePaused()
    return frozen ~= nil
end

local function matchesBrowse(post, category, search)
    return ns.PostVisible(post) and postInCategory(post, category or "all")
        and (not search or post.searchText:find(search, 1, true))
end

function ns.ToggleBrowsePause()
    if frozen then frozen, snapshotText = nil, nil else
        frozen, snapshotText = {}, {}
        for i, post in ipairs(ns.Posts) do
            frozen[i] = post
            snapshotText[post.sender] = post.text
        end
    end
end

function ns.BrowsePausedCount(category, search)
    if not frozen then return nil end
    search = search and search ~= "" and ns.LowerText(search) or nil
    local n, oldest = 0, GetTime() - ns.db.expireMinutes * 60
    for _, post in ipairs(ns.Posts) do
        if post.time >= oldest and snapshotText[post.sender] ~= post.text and matchesBrowse(post, category, search) then
            n = n + 1
        end
    end
    return n
end

function ns.CurrentBrowsePost(post)
    local live = post and postBySender[post.sender]
    if live and live.text == post.text and GetTime() - live.time <= ns.db.expireMinutes * 60 then return live end
end

function ns.HideBrowsePost(post)
    hideSequence = hideSequence + 1
    post.hidden = hideSequence
    local live = ns.CurrentBrowsePost(post)
    if live then live.hidden = post.hidden end
end

function ns.RestoreBrowsePosts(restore)
    local n, latest = 0, 0
    local seen = {}
    local function visit(list)
        for _, post in ipairs(list) do
            local mark = post.hidden
            if mark and not seen[mark] then
                seen[mark], n = true, n + 1
                latest = math.max(latest, mark)
            end
        end
    end
    visit(ns.Posts)
    if frozen then visit(frozen) end
    if restore and n > 0 then
        local function undo(list)
            for _, post in ipairs(list) do
                if post.hidden == latest then post.hidden = nil end
            end
        end
        undo(ns.Posts)
        if frozen then undo(frozen) end
    end
    return n
end

function ns.GetFilteredPosts(category, search)
    local out = {}
    search = search and search ~= "" and ns.LowerText(search) or nil
    for _, post in ipairs(frozen or ns.Posts) do
        if matchesBrowse(post, category, search) then out[#out + 1] = post end
    end
    if ns.db.sortBySender then
        table.sort(out, function(a, b) return a.sender < b.sender end)
    end
    return out
end

function ns.CountByCategory()
    local counts = { all = 0, mylevel = 0, raid = 0, custom = 0, lfm = 0, lfg = 0,
        ["size:5"] = 0, ["size:10"] = 0, ["size:20"] = 0, ["size:40"] = 0 }
    for _, post in ipairs(frozen or ns.Posts) do
        if ns.PostVisible(post) then
            counts.all = counts.all + 1
            if post.kind == "lfg" then
                counts.lfg = counts.lfg + 1
            else
                counts.lfm = counts.lfm + 1
            end
            local fits, isRaid, isCustom, counted, sizeSeen = false, false, false, {}, {}
            for _, key in ipairs(post.keys) do
                if not counted[key] then
                    counted[key] = true
                    counts[key] = (counts[key] or 0) + 1
                end
                local dungeon = ns.DungeonByKey[key]
                if dungeon and dungeon.parent and not counted[dungeon.parent] then
                    counted[dungeon.parent] = true
                    counts[dungeon.parent] = (counts[dungeon.parent] or 0) + 1
                end
                if dungeon then
                    local sz = ns:GetGroupCapacity(key)
                    local sKey = "size:" .. sz
                    if not sizeSeen[sKey] then
                        sizeSeen[sKey] = true
                        counts[sKey] = (counts[sKey] or 0) + 1
                    end
                    if dungeon.raidSize ~= nil then isRaid = true end
                end
                if CUSTOM_DUNGEONS[key] then isCustom = true end
                if ns:DungeonFitsLevel(key) then fits = true end
            end
            if fits then counts.mylevel = counts.mylevel + 1 end
            if isRaid then counts.raid = counts.raid + 1 end
            if isCustom then counts.custom = counts.custom + 1 end
        end
    end
    return counts
end

local ALERT_COOLDOWN = 300
local keywordSetting, alertKeywords = "", {}

local WISHLIST_KEY_ALIASES = {
    krol = "kroldok", kroldok = "krol",
    dme = "dmeast", dmeast = "dme",
    dmw = "dmwest", dmwest = "dmw",
    dmn = "dmnorth", dmnorth = "dmn",
}

local wishlistCache = {}
local wishlistBoundProvider = nil
local wishlistAlerted = {}
local wishlistAlertCount = 0

function ns.InvalidateWishlistCache()
    wipe(wishlistCache)
end

local function ensureWishlistListener(bg)
    if not bg or wishlistBoundProvider == bg then return end
    wishlistBoundProvider = bg
    wipe(wishlistCache)
    if type(bg.OnWishlistChanged) == "function" then
        pcall(bg.OnWishlistChanged, function()
            wipe(wishlistCache)
            if ns.RefreshMainWindow then ns.RefreshMainWindow() end
        end)
    end
end

local function normalizeWishItems(raw)
    if type(raw) ~= "table" then return {} end
    local out, seen = {}, {}
    for _, entry in ipairs(raw) do
        local id, name, boss
        if type(entry) == "table" then
            id = tonumber(entry.itemID or entry.id)
            name = ns.SafeString(entry.name or entry.itemName or entry.title)
            boss = ns.SafeString(entry.boss or entry.bossName or entry.npc or entry.source) or ""
        elseif type(entry) == "string" and not ns.IsSecret(entry) then
            name = entry
            boss = ""
        end
        if not name or name == "" then
            name = id and ("#" .. tostring(id)) or nil
        end
        if name then
            local dedup = id and ("id:" .. tostring(id)) or ("n:" .. name)
            if not seen[dedup] then
                seen[dedup] = true
                out[#out + 1] = { id = id, name = name, boss = boss }
            end
        end
    end
    return out
end

local function queryBestGearDungeon(bg, key)
    local ok, raw = pcall(bg.GetWishlistByDungeon, key)
    if ok and type(raw) == "table" and #raw > 0 then
        return normalizeWishItems(raw)
    end
    local alt = WISHLIST_KEY_ALIASES[key]
    if alt then
        local okAlt, rawAlt = pcall(bg.GetWishlistByDungeon, alt)
        if okAlt and type(rawAlt) == "table" and #rawAlt > 0 then
            return normalizeWishItems(rawAlt)
        end
    end
    return nil
end

function ns.GetDungeonWishlist(dungeonKey)
    if type(dungeonKey) ~= "string" or dungeonKey == "" then return {} end
    local bg = rawget(_G, "BayzUI_BestGear")
    if type(bg) ~= "table" or type(bg.GetWishlistByDungeon) ~= "function" then
        if wishlistBoundProvider then
            wishlistBoundProvider = nil
            wipe(wishlistCache)
        end
        return {}
    end
    ensureWishlistListener(bg)
    local cached = wishlistCache[dungeonKey]
    if cached ~= nil then return cached end

    local items = queryBestGearDungeon(bg, dungeonKey)
    if not items then
        local merged, seen = {}, {}
        for _, d in ipairs(ns.Dungeons or {}) do
            if d.parent == dungeonKey then
                local sub = queryBestGearDungeon(bg, d.key)
                if sub then
                    for _, it in ipairs(sub) do
                        local dk = it.id and ("id:" .. tostring(it.id)) or ("n:" .. it.name)
                        if not seen[dk] then
                            seen[dk] = true
                            merged[#merged + 1] = it
                        end
                    end
                end
            end
        end
        items = merged
    end
    wishlistCache[dungeonKey] = items
    return items
end

function ns.GetPostWishlist(post)
    if type(post) ~= "table" or type(post.keys) ~= "table" then return {} end
    local bg = rawget(_G, "BayzUI_BestGear")
    if type(bg) ~= "table" or type(bg.GetWishlistByDungeon) ~= "function" then return {} end
    local out, seen = {}, {}
    local function appendKey(k)
        local list = ns.GetDungeonWishlist(k)
        for _, it in ipairs(list) do
            local dk = it.id and ("id:" .. tostring(it.id)) or ("n:" .. it.name)
            if not seen[dk] then
                seen[dk] = true
                out[#out + 1] = it
            end
        end
    end
    for _, key in ipairs(post.keys) do
        appendKey(key)
        local d = ns.DungeonByKey and ns.DungeonByKey[key]
        if d and d.parent and #out == 0 then
            appendKey(d.parent)
        end
    end
    return out
end

local function toastWishlistMatch(post, wish)
    if not wish or #wish == 0 then return false end
    local listingKey = tostring(post.sender or "") .. "\1" .. tostring(post.key or "") .. "\1" .. ns.LowerText(post.text or "")
    if wishlistAlerted[listingKey] then return false end
    if wishlistAlertCount >= 256 then
        wipe(wishlistAlerted)
        wishlistAlertCount = 0
    end
    wishlistAlerted[listingKey] = post.time or GetTime()
    wishlistAlertCount = wishlistAlertCount + 1
    post.wishlistAlert = true

    local names = {}
    for _, key in ipairs(post.keys) do names[#names + 1] = ns:GetDungeonName(key) end
    local dungeonStr = table.concat(names, " / ")
    local itemSummary = wish[1].name
    if #wish > 1 then
        itemSummary = itemSummary .. " (+" .. tostring(#wish - 1) .. ")"
    end
    local title = string.format(ns:L("bisAlertTitle"), dungeonStr)
    local link = "|Hplayer:" .. post.sender .. "|h[" .. post.shortName .. "]|h"
    local chatMsg = "|cffffd140" .. title .. "|r |cffffe58f[" .. itemSummary .. "]|r " .. link .. ": " .. post.text
    ns.Print(chatMsg)

    local errFrame = rawget(_G, "UIErrorsFrame")
    if errFrame and type(errFrame.AddMessage) == "function" then
        local toastText = "|cffffd140" .. title .. " — " .. itemSummary .. " (" .. post.shortName .. ")|r"
        pcall(errFrame.AddMessage, errFrame, toastText, 1.0, 0.82, 0.25)
    end
    if ns.db and ns.db.alertSound then
        local sound = SOUNDKIT and (SOUNDKIT.TELL_MESSAGE or SOUNDKIT.IG_PLAYER_INVITE)
        if sound then pcall(PlaySound, sound, "Master") end
    end
    return true
end

local function matchAlertKeywords(post)
    local setting = ns.SafeString(ns.db.alertKeywords) or ""
    if setting ~= keywordSetting then
        keywordSetting, alertKeywords = setting, {}
        local seen = {}
        local entries = setting:gsub("，", ",")
        for entry in entries:gmatch("[^,\r\n]+") do
            local label = ns.StripCodes(entry)
            local term = ns.LowerText(label)
            if term ~= "" and not seen[term] then
                seen[term] = true
                alertKeywords[#alertKeywords + 1] = { term = term, label = label:gsub("|", "||") }
            end
        end
    end
    if #alertKeywords == 0 then return end

    local text = ns.LowerText(post.text)
    local last = post.keywordAlertTimes and post.keywordAlertTimes[text]
    if last and post.time - last < ALERT_COOLDOWN then return end

    local matches = {}
    for _, keyword in ipairs(alertKeywords) do
        if text:find(keyword.term, 1, true) then matches[#matches + 1] = keyword.label end
    end
    if #matches > 0 then return table.concat(matches, ", "), text end
end

local function shouldAlert(post)
    local db = ns.db

    if post.lastAlert and post.time - post.lastAlert < ALERT_COOLDOWN then return false end
    for _, key in ipairs(post.keys) do
        local dungeon = ns.DungeonByKey[key]
        if db.watch[key] or (dungeon and dungeon.parent and db.watch[dungeon.parent]) then return true end
    end
    if db.alertMyLevel and post.kind == "lfm" then
        for _, key in ipairs(post.keys) do
            if ns:DungeonFitsLevel(key) then return true end
        end
    end
    return false
end

local pendingAlerts = {}

local function keywordAlertTitle(post)
    return ns:L("optAlertKeywords") .. " [" .. post.alertKeywords .. "]"
end

local function printAlert(post)
    local title
    if post.alertKeywords then
        title = keywordAlertTitle(post)
    else
        local names = {}
        for _, key in ipairs(post.keys) do names[#names + 1] = ns:GetDungeonName(key) end
        title = string.format(ns:L("alertMsg"), table.concat(names, " / "))
    end
    local link = "|Hplayer:" .. post.sender .. "|h[" .. post.shortName .. "]|h"
    ns.Print(title .. " " .. link .. ": " .. post.text)
end

function ns.FlushPendingAlerts()
    if InCombatLockdown() then return end
    local list = pendingAlerts
    pendingAlerts = {}
    for _, post in ipairs(list) do
        local current = postBySender[post.sender]
        local stillCurrent = current == post
            or (post.alertKeywords and current and current.lastAlert == post.lastAlert
                and ns.LowerText(current.text) == ns.LowerText(post.text))
        if stillCurrent and ns.PostVisible(current)
            and (post.alertKeywords or not (ns.MainWindowShown and ns.MainWindowShown())) then
            printAlert(post)
        end
    end
end

local function alert(post)
    if not post.alertKeywords and ns.MainWindowShown and ns.MainWindowShown() then return false end
    if post.alertKeywords and ns.ShowKeywordAlert then
        local message = (post.shortName .. ": " .. post.text):gsub("|", "||")
        pcall(ns.ShowKeywordAlert, keywordAlertTitle(post), message)
    end
    if InCombatLockdown() then
        for i = #pendingAlerts, 1, -1 do
            if pendingAlerts[i].sender == post.sender then tremove(pendingAlerts, i) end
        end
        pendingAlerts[#pendingAlerts + 1] = post
        while #pendingAlerts > 3 do tremove(pendingAlerts, 1) end
    else
        printAlert(post)
    end
    if ns.db.alertSound then
        local sound = SOUNDKIT and (SOUNDKIT.TELL_MESSAGE or SOUNDKIT.IG_PLAYER_INVITE)
        if sound then pcall(PlaySound, sound, "Master") end
    end
    return true
end

local function alertIfNeeded(post)
    if post.mine or not ns.PostVisible(post) then return end
    if ns.db and ns.db.alertWishlist and post.kind == "lfm" and not post.boost then
        local wish = ns.GetPostWishlist(post)
        if #wish > 0 then
            toastWishlistMatch(post, wish)
        end
    end
    local matches, text = matchAlertKeywords(post)
    post.alertKeywords = matches
    if not (matches or shouldAlert(post)) or not alert(post) then return end

    post.lastAlert = post.time
    if matches then
        local times = post.keywordAlertTimes or {}
        for key, last in pairs(times) do
            if post.time - last >= ALERT_COOLDOWN then times[key] = nil end
        end
        times[text] = post.time
        post.keywordAlertTimes = times
    end
end

-- Whether the post that just came from this sender has had its keyword alert (now, or for the same words a moment ago).
function ns.KeywordAlerted(sender)
    sender = ns.SafeString(sender)
    local post = sender and postBySender[sender]
    if not post or GetTime() - post.time > 1 then return false end
    return post.keywordAlertTimes ~= nil and post.keywordAlertTimes[ns.LowerText(post.text)] ~= nil
end

local SOURCE_BY_EVENT = {
    CHAT_MSG_CHANNEL = "channel",
    CHAT_MSG_SAY = "say",
    CHAT_MSG_YELL = "say",
    CHAT_MSG_GUILD = "guild",
}

local function sourceEnabled(source)
    local db = ns.db
    if source == "channel" then return db.collectChannel end
    if source == "say" then return db.collectSay end
    if source == "guild" then return db.collectGuild end
    return false
end

local function channelLabel(event, channelName, channelBaseName)
    if event == "CHAT_MSG_SAY" then return ns:L("chSay") end
    if event == "CHAT_MSG_YELL" then return ns:L("chYell") end
    if event == "CHAT_MSG_GUILD" then return ns:L("chGuild") end
    local label = ns.SafeString(channelBaseName)
    if not label or label == "" then
        label = ns.SafeString(channelName) or ""
        label = label:gsub("^%d+%.%s*", "")
    end
    return label
end

local function senderClass(guid)
    guid = ns.SafeString(guid)
    if not guid or guid == "" or type(GetPlayerInfoByGUID) ~= "function" then return nil end
    local ok, _, classFile = pcall(GetPlayerInfoByGUID, guid)
    if ok and type(classFile) == "string" and not ns.IsSecret(classFile) then return classFile end
    return nil
end

local function onChat(event, text, sender, _, channelName, _, _, _, _, channelBaseName, _, _, guid)
    local source = SOURCE_BY_EVENT[event]
    if not source or not ns.db or not sourceEnabled(source) then return end
    text, sender = ns.SafeString(text), ns.SafeString(sender)
    if not text or not sender or sender == "" then return end

    local post = ns.ParseMessage(text)
    if not post then return end

    local now = GetTime()
    local previous = postBySender[sender]
    nextId = nextId + 1
    post.id = nextId
    post.hidden = previous and previous.text == post.text and previous.hidden or nil
    post.sender = sender
    post.shortName = ns.ShortName(sender)
    post.class = senderClass(guid) or (previous and previous.class)
    post.channel = channelLabel(event, channelName, channelBaseName)
    post.time = now
    post.lastAlert = (previous and previous.key == post.key) and previous.lastAlert or nil
    post.keywordAlertTimes = previous and previous.keywordAlertTimes or nil
    post.mine = ns.IsMe(guid, post.shortName)
    post.searchText = ns.LowerText(post.text .. " " .. post.shortName)

    if previous then removePost(previous) end
    tinsert(ns.Posts, 1, post)
    postBySender[sender] = post

    alertIfNeeded(post)
    notify()
end

function ns.StartCollector()
    local frame = CreateFrame("Frame")
    for event in pairs(SOURCE_BY_EVENT) do
        pcall(frame.RegisterEvent, frame, event)
    end
    pcall(frame.RegisterEvent, frame, "PLAYER_LEVEL_UP")
    pcall(frame.RegisterEvent, frame, "PLAYER_REGEN_ENABLED")
    pcall(frame.RegisterEvent, frame, "PLAYER_LOGIN")
    frame:SetScript("OnEvent", function(_, event, ...)
        if event == "PLAYER_LEVEL_UP" then
            notify()
            return
        elseif event == "PLAYER_REGEN_ENABLED" then
            pcall(ns.FlushPendingAlerts)
            return
        elseif event == "PLAYER_LOGIN" then
            local bg = rawget(_G, "BayzUI_BestGear")
            if type(bg) == "table" and type(bg.GetWishlistByDungeon) == "function" then
                ensureWishlistListener(bg)
            end
            return
        end
        local ok, err = pcall(onChat, event, ...)
        if not ok and ns.debug then ns.Print(err) end
    end)
    C_Timer.NewTicker(15, ns.PrunePosts)
end
