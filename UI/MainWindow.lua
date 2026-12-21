local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall = type, pairs, ipairs, tonumber, tostring, pcall

local UIKit = ns.UIKit
local WIDTH, HEIGHT = 820, 540
local SIDEBAR_WIDTH = 206
local CONTENT_TOP = -100
local FOOTER_HEIGHT = 34
local NOTE_BYTES = 200
local POST_BYTES = 255

local window
local browse, compose = {}, {}
local setTab

local COL = { kind = 12, dungeon = 62, roles = 300, members = 392, level = 446 }

local function rgba(c) return c[1], c[2], c[3], c[4] or 1 end
local function S() return ns.Style end

local function hexColor(c)
    return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local function colorize(text, c)
    return "|cff" .. hexColor(c) .. text .. "|r"
end

local function rolesMarkup(roles)
    local out = {}
    if roles.tank then out[#out + 1] = colorize(ns:L("roleTank"), S().tank) end
    if roles.healer then out[#out + 1] = colorize(ns:L("roleHeal"), S().healer) end
    if roles.dps then out[#out + 1] = colorize(ns:L("roleDps"), S().dps) end
    return table.concat(out, " ")
end

local function ageText(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes < 1 then return ns:L("agoNow") end
    return string.format(ns:L("agoMin"), minutes)
end

local function kindColor(post)
    if post.boost then return S().boost end
    if post.kind == "lfg" then return S().lfg end
    return S().accent
end

local function kindLabel(post)
    if post.boost then return ns:L("kindBoost") end
    return ns:L(post.kind == "lfg" and "kindLFG" or "kindLFM")
end

local function postTitle(post)
    local names = {}
    for _, key in ipairs(post.keys) do names[#names + 1] = ns:GetDungeonName(key) end
    return table.concat(names, " / ")
end

local function langShortTag(code)
    if type(code) ~= "string" then return "" end
    local low = code:lower()
    if low == "zhcn" or low == "zhtw" or low == "zh" then return "ZH" end
    return code:sub(1, 2):upper()
end

function ns.GetPostTranslation(post)
    if type(post) ~= "table" then return nil, nil, nil end
    if ns.db and ns.db.autoTranslate == false then return nil, nil, nil end
    local api = rawget(_G, "BayzUI_TranslatorAPI")
    if type(api) ~= "table" or type(api.DetectLanguage) ~= "function" or type(api.TranslateLine) ~= "function" then
        return nil, nil, nil
    end
    local text = ns.SafeString(post.text)
    if not text or text == "" then return nil, nil, nil end
    local myLang = (type(ns.PlayerLangCode) == "function" and ns.PlayerLangCode()) or "en"
    local srcLang = post._detectedLang
    if srcLang == nil then
        local okDet, det = pcall(api.DetectLanguage, text)
        srcLang = (okDet and ns.SafeString(det)) or false
        post._detectedLang = srcLang
    end
    if not srcLang then return nil, nil, myLang end
    if type(ns.SameLangBase) == "function" and ns.SameLangBase(srcLang, myLang) then
        return nil, srcLang, myLang
    end
    local okTr, translated = pcall(api.TranslateLine, text, srcLang, myLang)
    if not okTr or not ns.SafeString(translated) or translated == "" then
        return nil, srcLang, myLang
    end
    return translated, srcLang, myLang
end

local function appendWishlistToTooltip(wish)
    if type(wish) ~= "table" or #wish == 0 then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(ns:L("bisTooltipTitle"), 1.00, 0.82, 0.25)
    for _, item in ipairs(wish) do
        local name = item.name or ""
        local boss = item.boss or ""
        if boss ~= "" then
            GameTooltip:AddDoubleLine("• " .. name, boss, 1.00, 0.90, 0.55, 0.72, 0.78, 0.84)
        else
            GameTooltip:AddLine("• " .. name, 1.00, 0.90, 0.55)
        end
    end
end

local function setWatchIcon(texture)
    local atlas = "PetJournal-FavoritesIcon"
    if C_Texture and type(C_Texture.GetAtlasInfo) == "function" and C_Texture.GetAtlasInfo(atlas) then
        texture:SetAtlas(atlas)
    else
        texture:SetTexture("Interface\\COMMON\\FavoritesIcon")
    end
end

local SIZE_TABS = {
    { key = "all", loc = "catAll",      color = { 0.90, 0.48, 0.56 } },
    { key = "5",   loc = "sizeShort5",  secLoc = "secDungeon5", sizeNum = 5,  color = { 0.44, 0.86, 0.92 } },
    { key = "10",  loc = "sizeShort10", secLoc = "secRaid10",   sizeNum = 10, color = { 0.48, 0.72, 1.00 } },
    { key = "20",  loc = "sizeShort20", secLoc = "secRaid20",   sizeNum = 20, color = { 0.80, 0.56, 1.00 } },
    { key = "40",  loc = "sizeShort40", secLoc = "secRaid40",   sizeNum = 40, color = { 1.00, 0.72, 0.28 } },
}
local SIZE_COLOR = {
    [5]  = { 0.44, 0.86, 0.92 },
    [10] = { 0.48, 0.72, 1.00 },
    [20] = { 0.80, 0.56, 1.00 },
    [40] = { 1.00, 0.72, 0.28 },
}
local SIZE_SECTIONS = {
    { key = "5",  sizeNum = 5,  secLoc = "secDungeon5", shortLoc = "sizeShort5",  color = SIZE_COLOR[5] },
    { key = "10", sizeNum = 10, secLoc = "secRaid10",   shortLoc = "sizeShort10", color = SIZE_COLOR[10] },
    { key = "20", sizeNum = 20, secLoc = "secRaid20",   shortLoc = "sizeShort20", color = SIZE_COLOR[20] },
    { key = "40", sizeNum = 40, secLoc = "secRaid40",   shortLoc = "sizeShort40", color = SIZE_COLOR[40] },
}

local function dungeonLevelBadge(dungeon)
    if not dungeon then return "", nil end
    if dungeon.raidSize then
        local shortKey = "sizeShort" .. tostring(dungeon.raidSize)
        return tostring(dungeon.min) .. " · " .. ns:L(shortKey), SIZE_COLOR[dungeon.raidSize]
    end
    return dungeon.min .. "-" .. dungeon.max, nil
end

local function categoryItems()
    local sf = (ns.db and ns.db.sizeFilter) or "all"
    local items = {}
    if sf == "all" then
        items[#items + 1] = { key = "all" }
        items[#items + 1] = { key = "mylevel" }
    end
    for _, sec in ipairs(SIZE_SECTIONS) do
        if sf == "all" or sf == sec.key then
            local bucket = {}
            for _, dungeon in ipairs(ns.Dungeons) do
                if (dungeon.raidSize or 5) == sec.sizeNum then
                    bucket[#bucket + 1] = dungeon
                end
            end
            if #bucket > 0 then
                items[#items + 1] = {
                    header = true,
                    key = "size:" .. sec.key,
                    secLoc = sec.secLoc,
                    color = sec.color,
                    dungeonCount = #bucket,
                }
                for _, dungeon in ipairs(bucket) do
                    items[#items + 1] = { key = dungeon.key, dungeon = dungeon }
                end
            end
        end
    end
    if sf == "all" then
        items[#items + 1] = { key = "quest" }
        items[#items + 1] = { key = "other" }
    end
    return items
end

local function categoryName(key)
    if key == "all" then return ns:L("catAll") end
    if key == "mylevel" then return ns:L("catMyLevel") end
    if key == "size:5" then return ns:L("secDungeon5") end
    if key == "size:10" then return ns:L("secRaid10") end
    if key == "size:20" then return ns:L("secRaid20") end
    if key == "size:40" then return ns:L("secRaid40") end
    return ns:GetDungeonName(key)
end

local function createCategoryRow(list)
    local row = CreateFrame("Button", nil, list)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(2)
    row.bar:SetColorTexture(rgba(S().accent))
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetJustifyH("LEFT")
    row.levels = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.levels:SetTextColor(rgba(S().textMuted))
    row.bis = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.bis:SetTextColor(1.00, 0.82, 0.25)
    row.bis:Hide()
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.count:SetPoint("RIGHT", -6, 0)
    row.star = row:CreateTexture(nil, "OVERLAY")
    row.star:SetSize(13, 13)
    setWatchIcon(row.star)

    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if ns.DungeonByKey[self.key] then
                ns.db.watch[self.key] = not ns.db.watch[self.key] or nil
                ns.RefreshMainWindow()
            end
            return
        end
        ns.db.selected = self.key
        browse.list.offset = 0
        ns.RefreshMainWindow()
    end)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        browse.paintCategory(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(categoryName(self.key), rgba(S().accent))
        local dungeon = ns.DungeonByKey[self.key]
        if dungeon then
            GameTooltip:AddLine(string.format(ns:L("levelRange"), dungeon.min, dungeon.max), rgba(S().textBody))
            GameTooltip:AddLine(ns.db.watch[self.key] and ns:L("watchOn") or ns:L("watchTip"), rgba(S().textMuted))
            local wish = ns.GetDungeonWishlist and ns.GetDungeonWishlist(self.key) or nil
            appendWishlistToTooltip(wish)
        elseif self.key == "mylevel" then
            GameTooltip:AddLine(string.format(ns:L("myLevelTip"), ns.PlayerLevel()), rgba(S().textMuted))
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        browse.paintCategory(self)
        GameTooltip:Hide()
    end)
    return row
end

function browse.paintCategory(row)
    local selected = ns.db.selected == row.key
    if row.isHeader then
        local col = row.hdrColor or S().accent
        if selected then
            row.bg:SetColorTexture(col[1] * 0.24, col[2] * 0.24, col[3] * 0.24, 0.92)
        elseif row.hover then
            row.bg:SetColorTexture(0.15, 0.20, 0.26, 0.95)
        else
            row.bg:SetColorTexture(0.11, 0.15, 0.20, 0.90)
        end
        row.bar:SetWidth(3)
        row.bar:SetColorTexture(col[1], col[2], col[3], 1)
        row.bar:Show()
        return
    end
    row.bar:SetWidth(2)
    row.bar:SetColorTexture(rgba(S().accent))
    if selected then
        row.bg:SetColorTexture(rgba(S().bgAccent))
    elseif row.hover then
        row.bg:SetColorTexture(S().bgHover[1], S().bgHover[2], S().bgHover[3], 0.8)
    else
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
    row.bar:SetShown(selected)
end

local function updateCategoryRow(row, item)
    row.key = item.key
    row.isHeader = item.header == true
    row.hdrColor = item.color
    local count = browse.counts and browse.counts[item.key] or 0
    row.count:SetText(count > 0 and tostring(count) or "")
    row.count:SetTextColor(rgba(count > 0 and (item.color or S().accent) or S().disabled))

    if item.header then
        row.star:Hide()
        row.bis:Hide()
        row.levels:Hide()
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", row, "LEFT", 9, 0)
        local rowWidth = row:GetWidth() or 0
        if rowWidth < 50 then rowWidth = SIDEBAR_WIDTH - 14 end
        local title = string.format("%s (%d)", ns:L(item.secLoc), item.dungeonCount or 0)
        ns.FitText(row.name, title, math.max(50, rowWidth - 36), 11, 8)
        local col = item.color or S().accent
        row.name:SetTextColor(col[1], col[2], col[3], 1)
        browse.paintCategory(row)
        return
    end

    local dungeon = item.dungeon
    local indent = (dungeon and dungeon.parent) and 18 or 8
    local watched = ns.db.watch[item.key] and true or false
    row.star:SetShown(watched)

    local fits = dungeon and ns:DungeonFitsLevel(item.key)
    local levels, levelCol = dungeonLevelBadge(dungeon)
    local wish = dungeon and ns.GetDungeonWishlist and ns.GetDungeonWishlist(item.key) or nil
    local hasBis = (wish and #wish > 0) and true or false
    row.hasBis = hasBis
    if hasBis then
        row.bis:SetText(string.format("|cffffd140★ BiS (%d)|r", #wish))
        row.bis:ClearAllPoints()
        row.bis:SetPoint("RIGHT", row, "RIGHT", -26, 0)
        row.bis:Show()
        row.levels:SetText("")
        row.levels:Hide()
    else
        row.bis:SetText("")
        row.bis:Hide()
        row.levels:SetText(levels)
        row.levels:ClearAllPoints()
        row.levels:SetPoint("RIGHT", row, "RIGHT", -24, 0)
        row.levels:Show()
        if levelCol then
            row.levels:SetTextColor(levelCol[1], levelCol[2], levelCol[3], 1)
        elseif fits then
            row.levels:SetTextColor(rgba(S().accent))
        else
            row.levels:SetTextColor(rgba(S().textMuted))
        end
    end

    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", row, "LEFT", indent + (watched and 15 or 0), 0)
    row.star:ClearAllPoints()
    row.star:SetPoint("LEFT", row, "LEFT", indent - 2, 0)
    local rowWidth = row:GetWidth() or 0
    if rowWidth < 50 then rowWidth = SIDEBAR_WIDTH - 14 end
    local levelW = (levels ~= "" and (dungeon and dungeon.raidSize and 54 or 38)) or 0
    local rightReserve = hasBis and 60 or levelW
    local nameWidth = rowWidth - indent - (watched and 15 or 0) - 28 - rightReserve
    ns.FitText(row.name, categoryName(item.key), math.max(40, nameWidth), (dungeon and dungeon.parent) and 11 or 12, 8)
    if item.key == "all" or item.key == "mylevel" then
        row.name:SetTextColor(rgba(S().textBody))
    else
        row.name:SetTextColor(rgba((count > 0 or (dungeon and dungeon.raidSize)) and S().textBody or S().textMuted))
    end
    browse.paintCategory(row)
end

local function showPostTooltip(row)
    local post = row.post
    if not post then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR_RIGHT")
    GameTooltip:SetText(postTitle(post), rgba(kindColor(post)))
    local r, g, b = ns.ClassColor(post.class)
    local kc, muted = kindColor(post), S().textMuted
    GameTooltip:AddDoubleLine(post.sender, kindLabel(post), r or 1, g or 1, b or 1, kc[1], kc[2], kc[3])
    GameTooltip:AddLine(post.display or post.text, 0.929, 0.957, 0.969, true)
    local trans, srcLang, dstLang = ns.GetPostTranslation(post)
    if trans and trans ~= "" then
        local tag = "[" .. langShortTag(srcLang) .. "→" .. langShortTag(dstLang) .. "] "
        GameTooltip:AddLine(tag .. trans, 0.56, 0.90, 0.65, true)
    end
    local wish = (post.kind == "lfm") and ns.GetPostWishlist and ns.GetPostWishlist(post) or nil
    appendWishlistToTooltip(wish)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(post.channel or "", ageText(GetTime() - post.time), muted[1], muted[2], muted[3], muted[1], muted[2], muted[3])
    if not post.mine then
        GameTooltip:AddLine(ns:L("tipClick"), rgba(S().textMuted))
        GameTooltip:AddLine(ns:L("tipAlt"), rgba(S().textMuted))
        GameTooltip:AddLine(ns:L("hideSingle"), rgba(S().textMuted))
    end
    GameTooltip:Show()
end

local function actionable(row)
    local post = ns.CurrentBrowsePost(row.post)
    if not post then ns.Print(ns:L("stalePost")) end
    return post
end

local function getDungeonGuideLauncher(dungeonKey)
    if not dungeonKey or not (ns.DungeonByKey and ns.DungeonByKey[dungeonKey]) then return nil, nil end
    local dg = rawget(_G, "BayzUI_DungeonGuide")
    if type(dg) == "table" then
        local fn = (type(dg.OpenDungeon) == "function" and dg.OpenDungeon)
            or (type(dg.ShowMap) == "function" and dg.ShowMap)
            or (type(dg.ToggleMap) == "function" and dg.ToggleMap)
        if fn then
            return "guide", function() pcall(fn, dungeonKey) end
        end
    end
    local slashes = rawget(_G, "SlashCmdList")
    if type(slashes) == "table" and type(slashes.BAYZUIDUNGEONGUIDE) == "function" then
        return "guide", function() pcall(slashes.BAYZUIDUNGEONGUIDE, "") end
    end
    if type(slashes) == "table" and type(slashes.BAYZUIMAPFINDER) == "function" then
        local dName = ns:GetDungeonName(dungeonKey)
        if dName and dName ~= "" then
            return "map", function() pcall(slashes.BAYZUIMAPFINDER, dName) end
        end
    end
    return nil, nil
end

local function openPostCopy(post)
    if not post then return end
    local body = tostring(post.sender or post.shortName or "") .. " — " .. tostring(post.text or "")
    local settingsLib = rawget(_G, "BayzUISettings")
    if type(settingsLib) == "table" and type(settingsLib.OpenCopyPopup) == "function" then
        settingsLib.OpenCopyPopup({
            url = body,
            icon = ns.MEDIA_PATH .. "Icon",
            accent = S().accent,
            title = ns:L("copyPostTitle"),
            prompt = ns:L("copyPostPrompt"),
        })
        return
    end
    local chatOpen = (ChatFrameUtil and type(ChatFrameUtil.OpenChat) == "function" and ChatFrameUtil.OpenChat)
        or (type(ChatFrame_OpenChat) == "function" and ChatFrame_OpenChat)
    if chatOpen then pcall(chatOpen, post.shortName or post.sender or "") end
end

local function createPostRow(list)
    local row = CreateFrame("Button", nil, list, "BackdropTemplate")
    UIKit:ApplyBackdrop(row)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", 1, -1)
    row.bar:SetPoint("BOTTOMLEFT", 1, 1)
    row.bar:SetWidth(3)

    row.kind = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.kind:SetPoint("TOPLEFT", COL.kind, -7)
    row.kind:SetWidth(COL.dungeon - COL.kind - 4)
    row.kind:SetJustifyH("LEFT")
    row.kind:SetWordWrap(false)
    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.title:SetPoint("LEFT", row, "TOPLEFT", COL.dungeon, -13)
    row.title:SetJustifyH("LEFT")
    row.bis = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.bis:SetTextColor(1.00, 0.82, 0.25)
    row.bis:Hide()
    row.roles = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.roles:SetPoint("LEFT", row, "TOPLEFT", COL.roles, -13)
    row.roles:SetJustifyH("LEFT")
    row.members = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.members:SetPoint("LEFT", row, "TOPLEFT", COL.members, -13)
    row.members:SetJustifyH("LEFT")
    row.level = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.level:SetPoint("LEFT", row, "TOPLEFT", COL.level, -13)
    row.level:SetJustifyH("LEFT")
    row.level:SetTextColor(rgba(S().textMuted))
    row.age = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.age:SetPoint("TOPRIGHT", -10, -7)
    row.age:SetTextColor(rgba(S().textMuted))

    row.body = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.body:SetPoint("BOTTOMLEFT", 12, 8)
    row.body:SetJustifyH("LEFT")
    row.trans = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.trans:SetPoint("BOTTOMLEFT", 12, 7)
    row.trans:SetJustifyH("LEFT")
    row.trans:Hide()

    row.invite = UIKit:CreateButton(row, 48, 20, "", false, "GameFontHighlightSmall")
    row.invite:SetPoint("BOTTOMRIGHT", -8, 5)
    row.whisper = UIKit:CreateButton(row, 48, 20, "", true, "GameFontHighlightSmall")
    row.whisper:SetPoint("RIGHT", row.invite, "LEFT", -4, 0)
    row.whisper:SetScript("OnClick", function() local post = actionable(row); if post then ns.WhisperPlayer(post.sender) end end)
    row.invite:SetScript("OnClick", function() local post = actionable(row); if post then ns.InvitePlayer(post.sender) end end)

    row.copyBtn = UIKit:CreateButton(row, 42, 20, "", false, "GameFontHighlightSmall")
    row.copyBtn:SetScript("OnClick", function()
        if row.post then openPostCopy(row.post) end
    end)
    row.copyBtn.tooltip = function() return ns:L("copyPostPrompt") end

    row.guideBtn = UIKit:CreateButton(row, 42, 20, "", false, "GameFontHighlightSmall")
    row.guideBtn:SetScript("OnClick", function()
        if not row.post then return end
        local _, launcher = getDungeonGuideLauncher(row.post.key)
        if launcher then launcher() end
    end)
    row.guideBtn.tooltip = function()
        if not row.post then return nil end
        local mode = getDungeonGuideLauncher(row.post.key)
        local name = ns:GetDungeonName(row.post.key)
        if mode == "guide" then return string.format(ns:L("guideTip"), name) end
        if mode == "map" then return string.format(ns:L("mapTip"), name) end
        return nil
    end
    row.guideBtn:Hide()

    row.joinBtns = {}
    for _, role in ipairs({ "tank", "healer", "dps" }) do
        local b = UIKit:CreateButton(row, 34, 20, "", false, "GameFontHighlightSmall")
        b.role = role
        b:SetScript("OnClick", function(self)
            local post = actionable(row)
            if not post then return end
            local ok, sentMsg, targetLang = ns.SendJoinWhisper(post, self.role)
            if ok then
                local who = row.post.shortName or row.post.sender
                local base = string.format(ns:L("joinSent"), who)
                if targetLang and sentMsg then
                    ns.Print(base .. " |cff7ADAD4[" .. langShortTag(targetLang) .. "]|r |cff9CE8B0" .. sentMsg .. "|r")
                elseif sentMsg then
                    ns.Print(base .. " |cff9fb0c2" .. sentMsg .. "|r")
                else
                    ns.Print(base)
                end
            end
        end)
        b:HookScript("OnEnter", function(self)
            if not row.post then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            local preview, targetLang = ns.BuildJoinWhisper(row.post, self.role)
            local head = ns:L("joinTip")
            if targetLang then head = head .. " |cff7ADAD4[" .. langShortTag(targetLang) .. "]|r" end
            GameTooltip:AddLine(head, 1, 1, 1)
            GameTooltip:AddLine(preview, rgba(targetLang and S().trans or S().textMuted))
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        row.joinBtns[role] = b
    end

    row:SetScript("OnClick", function(self, button)
        local post = self.post
        if not post or post.mine then return end
        if button == "RightButton" then
            ns.HideBrowsePost(post)
            ns.RefreshMainWindow()
            return
        end
        if IsAltKeyDown() then
            if ns.SetPlayerNote then
                ns.SetPlayerNote(post.sender, "ignore", post.classFile, "Alt+Click", post.shortName)
            else
                ns.db.blocked[post.sender] = true
            end
            ns.Print(string.format(ns:L("blockedMsg"), post.shortName))
            ns.RefreshMainWindow()
            return
        end
        if actionable(self) then ns.WhisperPlayer(post.sender) end
    end)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        browse.paintPost(self)
        showPostTooltip(self)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        browse.paintPost(self)
        GameTooltip:Hide()
    end)
    return row
end

function browse.paintPost(row)
    local post = row.post
    if ns.Skin then ns.Skin.Row(row, row.hover) end
    local goldHighlight = row.hasBis and (not ns.db or ns.db.alertWishlist ~= false)
    if row.hover then
        row:SetBackdropColor(rgba(S().bgHover))
        row:SetBackdropBorderColor(rgba(goldHighlight and S().gold or (post and kindColor(post) or S().accent)))
    elseif goldHighlight then
        row:SetBackdropColor(0.145, 0.145, 0.120, 0.96)
        row:SetBackdropBorderColor(rgba(S().goldBorder))
    else
        row:SetBackdropColor(rgba(S().bgSecondary))
        row:SetBackdropBorderColor(rgba(S().border))
    end
end

local function updatePostRow(row, post)
    row.post = post
    local color = kindColor(post)
    row.bar:SetColorTexture(rgba(color))
    row.kind:SetText(kindLabel(post))
    row.kind:SetTextColor(rgba(color))

    local width = row:GetWidth() or 0
    if width < 100 then width = WIDTH - SIDEBAR_WIDTH - 52 end
    row.age:SetText(ageText(GetTime() - post.time))

    local roles = rolesMarkup(post.roles or {})
    row.roles:SetText(roles ~= "" and roles or colorize("-", S().disabled))

    if post.have then
        row.members:SetText(colorize(post.have .. "/" .. (post.capacity or ns:GetGroupCapacity(post.key)), S().textBody))
    elseif post.need then
        row.members:SetText(colorize("+" .. post.need, S().textBody))
    else
        row.members:SetText(colorize("-", S().disabled))
    end
    row.level:SetText(post.level and ("Lv" .. post.level) or "")

    local wish = (post.kind == "lfm") and ns.GetPostWishlist and ns.GetPostWishlist(post) or nil
    local hasBis = (wish and #wish > 0) and true or false
    row.hasBis = hasBis
    local titleMax = COL.roles - COL.dungeon - 8 - (hasBis and 64 or 0)
    local title = postTitle(post)
    local dungeon = ns.DungeonByKey[post.key]
    if dungeon and #post.keys == 1 then
        title = title .. colorize("  " .. ns:GetDungeonLevels(post.key), ns:DungeonFitsLevel(post.key) and S().accent or S().textMuted)
    end
    ns.FitText(row.title, title, math.max(60, titleMax), 13, 9)
    row.title:SetTextColor(rgba(S().textBody))
    if hasBis then
        row.bis:SetText(string.format("|cffffd140★ BiS (%d)|r", #wish))
        row.bis:ClearAllPoints()
        row.bis:SetPoint("LEFT", row.title, "RIGHT", 6, 0)
        row.bis:Show()
    else
        row.bis:SetText("")
        row.bis:Hide()
    end

    local r, g, b = ns.ClassColor(post.class)
    local nameColor = r and { r, g, b } or S().textBody
    local name = colorize(post.shortName .. (post.mine and (" " .. ns:L("me")) or ""), nameColor)
    local showButtons = not post.mine
    row.whisper:SetShown(showButtons)
    row.invite:SetShown(showButtons and post.kind == "lfg")
    row.copyBtn:SetShown(true)
    local guideMode = getDungeonGuideLauncher(post.key)
    row.guideBtn:SetShown(guideMode ~= nil)

    local anchorBtn = nil
    local buttonsWidth = 0
    local function placeActionBtn(btn, labelText, minW)
        btn:SetWidth(90)
        btn:SetLabel(labelText)
        local w = math.max(minW or 40, math.min(68, math.floor((btn.label:GetStringWidth() or 20) + 12)))
        btn:SetWidth(w)
        btn:SetLabel(labelText)
        btn:ClearAllPoints()
        if not anchorBtn then
            btn:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 5)
        else
            btn:SetPoint("RIGHT", anchorBtn, "LEFT", -4, 0)
        end
        anchorBtn = btn
        buttonsWidth = buttonsWidth + w + 4
    end

    if showButtons and post.kind == "lfg" then
        placeActionBtn(row.invite, ns:L("invite"), 44)
    end
    if showButtons then
        placeActionBtn(row.whisper, ns:L("whisper"), 44)
    end

    local myRoles = ns.MyClassRoles()
    local asks = type(post.roles) == "table" and (post.roles.tank or post.roles.healer or post.roles.dps)
    local roleLabel = { tank = "roleTank", healer = "roleHeal", dps = "roleDps" }
    for _, role in ipairs({ "dps", "healer", "tank" }) do
        local b = row.joinBtns[role]
        local show = showButtons and post.kind == "lfm" and not post.boost and myRoles[role]
            and (not asks or post.roles[role]) and true or false
        b:SetShown(show)
        if show then
            placeActionBtn(b, ns:L(roleLabel[role]), 32)
        end
    end
    if guideMode then
        placeActionBtn(row.guideBtn, ns:L("guideBtn"), 40)
    end
    placeActionBtn(row.copyBtn, ns:L("copyBtn"), 40)
    local trans, srcLang, dstLang = ns.GetPostTranslation(post)
    if trans and trans ~= "" then
        row.body:ClearAllPoints()
        row.body:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -22)
        ns.FitText(row.body, name .. colorize(": " .. (post.display or post.text), S().textMuted), math.max(120, width - 24), 11, 10)
        local tag = "[" .. langShortTag(srcLang) .. "→" .. langShortTag(dstLang) .. "] "
        row.trans:ClearAllPoints()
        row.trans:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 12, 6)
        ns.FitText(row.trans, colorize(tag, S().transTag) .. colorize(trans, S().trans), math.max(80, width - 24 - buttonsWidth), 11, 9)
        row.trans:Show()
    else
        row.body:ClearAllPoints()
        row.body:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 12, 9)
        ns.FitText(row.body, name .. colorize(": " .. (post.display or post.text), S().textMuted), math.max(80, width - 24 - buttonsWidth), 11, 11)
        row.trans:SetText("")
        row.trans:Hide()
    end
    browse.paintPost(row)
end

function browse.ResetFilters()
    local db = ns.db
    db.selected = "all"
    db.sizeFilter = "all"
    db.showLFM = true
    db.showLFG = true
    db.hideBoost = false
    db.myLevelOnly = false
    db.myRoleOnly = false
    db.filterTank = false
    db.filterHealer = false
    db.filterDps = false
    if browse.search then browse.search:SetText("") end
    if browse.categories then browse.categories.offset = 0 end
    if browse.list then browse.list.offset = 0 end
    ns.RefreshMainWindow()
end

local function activeFilterCount()
    local db = ns.db
    local n = 0
    if db.selected and db.selected ~= "all" then n = n + 1 end
    if not db.showLFM then n = n + 1 end
    if not db.showLFG then n = n + 1 end
    if db.hideBoost then n = n + 1 end
    if db.myLevelOnly then n = n + 1 end
    if db.filterTank then n = n + 1 end
    if db.filterHealer then n = n + 1 end
    if db.filterDps then n = n + 1 end
    if browse.search and (browse.search:GetText() or "") ~= "" then n = n + 1 end
    return n
end

local function itemFloor(item, defaultMin)
    return math.min(item.minW or defaultMin or 34, 42)
end

local function measureChipWidths(items, maxTotal, gap, minW)
    local raw, sum = {}, 0
    for i, item in ipairs(items) do
        local btn = item.btn
        btn:SetWidth(160)
        btn:SetLabel(item.text)
        local textW = (btn.label and btn.label:GetStringWidth()) or 24
        local w = math.max(item.minW or minW or 38, math.min(item.maxW or 120, math.ceil(textW + 16)))
        raw[i] = w
        sum = sum + w
    end
    local gaps = math.max(0, #items - 1) * gap
    local budget = maxTotal - gaps
    if sum > budget and sum > 0 then
        local ratio = budget / sum
        local used = 0
        for i = 1, #items do
            local w = math.max(itemFloor(items[i], minW), math.floor(raw[i] * ratio))
            raw[i] = w
            used = used + w
        end
        if used > budget then
            for i = #items, 1, -1 do
                local excess = used - budget
                if excess <= 0 then break end
                local take = math.min(excess, math.max(0, raw[i] - 28))
                raw[i] = raw[i] - take
                used = used - take
            end
        end
    end
    return raw
end

local function createKpiPill(parent, width, height, clickable)
    if clickable then
        local b = UIKit:CreateButton(parent, width, height, "", false, "GameFontHighlightSmall")
        return b
    end
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(width, height)
    UIKit:ApplyBackdrop(box)
    box:SetBackdropColor(S().bgInput[1], S().bgInput[2], S().bgInput[3], 0.85)
    box:SetBackdropBorderColor(rgba(S().border))
    box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.label:SetPoint("CENTER")
    function box:SetLabel(txt, color)
        ns.FitText(self.label, txt or "", self:GetWidth() - 8, 11, 8)
        if color then self.label:SetTextColor(rgba(color)) end
    end
    box:EnableMouse(true)
    box:SetScript("OnEnter", function(self)
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(type(self.tooltip) == "function" and self.tooltip() or self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return box
end

local function buildKeywordInput(panel, anchorBtn)
    browse.keywordBox, browse.keywordEdit = UIKit:CreateEditBox(panel, 160, 22, function()
        return ns:L("optAlertKeywords") .. ": " .. ns:L("keywordPlaceholder")
    end)
    local box, edit = browse.keywordBox, browse.keywordEdit
    box:SetPoint("LEFT", anchorBtn, "RIGHT", 6, 0)
    box:SetPoint("RIGHT", panel, "RIGHT", -12, 0)

    edit:SetMaxLetters(255)
    edit:SetText(ns.SafeString(ns.db.alertKeywords) or "")
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    edit:HookScript("OnEditFocusLost", function(self)
        ns.db.alertKeywords = self:GetText() or ""
    end)
    edit:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(ns:L("optAlertKeywords"), rgba(S().accent))
        GameTooltip:AddLine(ns:L("keywordHint"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    edit:HookScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    panel:HookScript("OnHide", function()
        if edit:HasFocus() then edit:ClearFocus() end
    end)
end

local function buildBrowse(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, CONTENT_TOP)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, FOOTER_HEIGHT)
    browse.panel = panel

    local side = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    side:SetPoint("TOPLEFT", 12, 0)
    side:SetPoint("BOTTOMLEFT", 12, 0)
    side:SetWidth(SIDEBAR_WIDTH)
    UIKit:ApplyBackdrop(side)
    side:SetBackdropColor(S().bgInput[1], S().bgInput[2], S().bgInput[3], 0.7)
    side:SetBackdropBorderColor(rgba(S().border))
    if ns.Skin then ns.Skin.Card(side) end

    browse.sizeTabs = {}
    local tabGap = 2
    local tabW = math.floor((SIDEBAR_WIDTH - 8 - tabGap * (#SIZE_TABS - 1)) / #SIZE_TABS)
    for idx, tab in ipairs(SIZE_TABS) do
        local tb = UIKit:CreateButton(side, tabW, 20, "", false, "GameFontHighlightSmall")
        tb:SetPoint("TOPLEFT", side, "TOPLEFT", 4 + (idx - 1) * (tabW + tabGap), -4)
        tb.sizeKey = tab.key
        tb.sizeLoc = tab.loc
        tb.activeColor = tab.color
        tb:SetScript("OnClick", function()
            ns.db.sizeFilter = tab.key
            ns.db.selected = (tab.key == "all") and "all" or ("size:" .. tab.key)
            if browse.categories then browse.categories.offset = 0 end
            if browse.list then browse.list.offset = 0 end
            ns.RefreshMainWindow()
        end)
        browse.sizeTabs[idx] = tb
    end

    browse.categories = UIKit:CreateScrollList(side, 22, 0, 3, createCategoryRow, updateCategoryRow)
    browse.categories:SetPoint("TOPLEFT", 4, -27)
    browse.categories:SetPoint("BOTTOMRIGHT", -2, 4)

    local left = 12 + SIDEBAR_WIDTH + 10
    browse.leftOffset = left

    -- Row 0: Live KPI Status Strip (5 pills summing to 580px)
    browse.kpiShown = createKpiPill(panel, 96, 22, false)
    browse.kpiShown:SetPoint("TOPLEFT", left, 0)
    browse.kpiSplit = createKpiPill(panel, 126, 22, false)
    browse.kpiSplit:SetPoint("LEFT", browse.kpiShown, "RIGHT", 4, 0)
    browse.kpiFilter = createKpiPill(panel, 112, 22, true)
    browse.kpiFilter:SetPoint("LEFT", browse.kpiSplit, "RIGHT", 4, 0)
    browse.kpiFilter:SetScript("OnClick", function() browse.ResetFilters() end)
    browse.kpiFilter.tooltip = function()
        return activeFilterCount() > 0 and ns:L("kpiFilterClearTip") or ns:L("kpiNoFilter")
    end
    browse.kpiLayer = createKpiPill(panel, 128, 22, true)
    browse.kpiLayer:SetPoint("LEFT", browse.kpiFilter, "RIGHT", 4, 0)
    browse.kpiLayer:SetScript("OnClick", function() setTab("layer") end)
    browse.kpiLayer.tooltip = function() return ns:L("kpiLayerTip") end
    browse.kpiChan = createKpiPill(panel, 102, 22, true)
    browse.kpiChan:SetPoint("LEFT", browse.kpiLayer, "RIGHT", 4, 0)
    browse.kpiChan:SetScript("OnClick", function()
        if ns.GetJoinedLFGChannel() then return end
        ns.JoinLFGChannelNow()
        for _, wait in ipairs({ 1, 3, 6 }) do
            C_Timer.After(wait, function() ns.RefreshMainWindow() end)
        end
    end)
    browse.kpiChan.tooltip = function()
        local lfg = ns.GetJoinedLFGChannel()
        return lfg and string.format(ns:L("lfgInTip"), lfg.id) or ns:L("lfgJoinTip")
    end

    -- Row 1: Search + Type & Role filter chips (dynamically laid out inside 580px)
    local searchBox, searchEdit = UIKit:CreateEditBox(panel, 140, 23, function() return ns:L("search") end)
    searchBox:SetPoint("TOPLEFT", left, -25)
    searchEdit:SetScript("OnTextChanged", function()
        browse.list.offset = 0
        ns.RefreshMainWindow()
    end)
    searchEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    browse.search = searchEdit
    browse.searchBox = searchBox

    local function chip(key, width, height)
        local b = UIKit:CreateButton(panel, width, height or 23, "", false, "GameFontHighlightSmall")
        b:SetScript("OnClick", function()
            ns.db[key] = not ns.db[key]
            browse.list.offset = 0
            ns.RefreshMainWindow()
        end)
        return b
    end
    browse.lfmChip = chip("showLFM", 52, 23)
    browse.lfgChip = chip("showLFG", 52, 23)
    browse.boostChip = chip("hideBoost", 84, 23)

    local function roleFilterChip(dbKey, roleKey, color)
        local b = UIKit:CreateButton(panel, 48, 23, "", false, "GameFontHighlightSmall")
        b.activeColor = color
        b:SetScript("OnClick", function()
            ns.db[dbKey] = not ns.db[dbKey]
            ns.db.myRoleOnly = false
            browse.list.offset = 0
            ns.RefreshMainWindow()
        end)
        b.tooltip = function() return string.format(ns:L("roleFilterTip"), ns:L(roleKey)) end
        return b
    end
    browse.tankChip = roleFilterChip("filterTank", "roleTank", S().tank)
    browse.healChip = roleFilterChip("filterHealer", "roleHeal", S().healer)
    browse.dpsChip = roleFilterChip("filterDps", "roleDps", S().dps)

    -- Row 2: 1-Click Quick Filter chips + compact keyword alert box
    browse.levelChip = chip("myLevelOnly", 74, 22)
    browse.levelChip:SetPoint("TOPLEFT", left, -51)

    local function catQuickChip(catKey, width)
        local b = UIKit:CreateButton(panel, width, 22, "", false, "GameFontHighlightSmall")
        b:SetScript("OnClick", function()
            ns.db.selected = (ns.db.selected == catKey) and "all" or catKey
            browse.list.offset = 0
            ns.RefreshMainWindow()
        end)
        return b
    end
    browse.raidChip = catQuickChip("raid", 62)
    browse.customChip = catQuickChip("custom", 78)
    browse.questChip = catQuickChip("quest", 58)
    browse.resetChip = UIKit:CreateButton(panel, 58, 22, "", false, "GameFontHighlightSmall")
    browse.resetChip:SetScript("OnClick", function() browse.ResetFilters() end)
    browse.resetChip.tooltip = function() return ns:L("kpiFilterClearTip") end

    buildKeywordInput(panel, browse.resetChip)

    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", left, -77)
    header:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
    header:SetHeight(16)
    browse.header = {}
    for _, col in ipairs({ { "kind", "colKind" }, { "dungeon", "colDungeon" }, { "roles", "colRoles" },
        { "members", "colMembers" }, { "level", "colLevel" } }) do
        local fs = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", header, "LEFT", COL[col[1]], 0)
        fs:SetTextColor(rgba(S().textMuted))
        browse.header[col[2]] = fs
    end
    local ageHead = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ageHead:SetPoint("RIGHT", header, "RIGHT", -10, 0)
    ageHead:SetTextColor(rgba(S().textMuted))
    browse.header.colAge = ageHead

    browse.list = UIKit:CreateScrollList(panel, 58, 4, 1, createPostRow, updatePostRow)
    browse.list:SetPoint("TOPLEFT", left, -94)
    browse.list:SetPoint("BOTTOMRIGHT", -12, 0)

    browse.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    browse.empty:SetPoint("CENTER", browse.list, "CENTER", 0, 20)
    browse.empty:SetWidth(440)
    browse.empty:SetJustifyH("CENTER")
    browse.empty:SetTextColor(rgba(S().textMuted))
end

function browse.Refresh()
    local db = ns.db
    local totalWidth = WIDTH - browse.leftOffset - 12
    browse.counts = ns.CountByCategory()
    local activeSize = db.sizeFilter or "all"
    for _, tb in ipairs(browse.sizeTabs or {}) do
        tb:SetLabel(ns:L(tb.sizeLoc))
        tb:SetActive(activeSize == tb.sizeKey)
    end
    browse.categories:SetData(categoryItems(), true)
    for key, fs in pairs(browse.header) do fs:SetText(ns:L(key)) end

    -- Row 1 dynamic layout so no translation overflows 580px
    local row1Chips = {
        { btn = browse.lfmChip, text = ns:L("kindLFM"), minW = 44, maxW = 68, active = db.showLFM },
        { btn = browse.lfgChip, text = ns:L("kindLFG"), minW = 44, maxW = 68, active = db.showLFG, color = S().lfg },
        { btn = browse.boostChip, text = ns:L("hideBoost"), minW = 64, maxW = 112, active = db.hideBoost },
        { btn = browse.tankChip, text = ns:L("roleTank"), minW = 40, maxW = 66, active = db.filterTank, color = S().tank },
        { btn = browse.healChip, text = ns:L("roleHeal"), minW = 40, maxW = 66, active = db.filterHealer, color = S().healer },
        { btn = browse.dpsChip, text = ns:L("roleDps"), minW = 38, maxW = 60, active = db.filterDps, color = S().dps },
    }
    local row1Widths = measureChipWidths(row1Chips, totalWidth - 116, 4, 38)
    local chipSum1 = 0
    for i = 1, #row1Widths do chipSum1 = chipSum1 + row1Widths[i] end
    local searchW = math.max(108, math.min(200, totalWidth - chipSum1 - (#row1Chips * 4) - 2))
    browse.searchBox:SetWidth(searchW)
    browse.searchBox:ClearAllPoints()
    browse.searchBox:SetPoint("TOPLEFT", browse.panel, "TOPLEFT", browse.leftOffset, -25)
    local prev = browse.searchBox
    for i, item in ipairs(row1Chips) do
        local btn = item.btn
        btn:SetWidth(row1Widths[i])
        btn:SetLabel(item.text)
        if item.color then btn.activeColor = item.color end
        btn:SetActive(item.active)
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", prev, "RIGHT", (i == 1 or i == 4) and 6 or 4, 0)
        prev = btn
    end

    -- Row 2 dynamic layout for Quick Filters (leaves >= 150px for keyword alert box)
    local raidCount = browse.counts.raid or 0
    local customCount = browse.counts.custom or 0
    local questCount = browse.counts.quest or 0
    local row2Chips = {
        { btn = browse.levelChip, text = ns:L("myLevelChip"), minW = 56, maxW = 92, active = db.myLevelOnly },
        { btn = browse.raidChip, text = raidCount > 0 and (ns:L("quickRaid") .. " " .. raidCount) or ns:L("quickRaid"), minW = 50, maxW = 86, active = db.selected == "raid" },
        { btn = browse.customChip, text = customCount > 0 and (ns:L("quickCustom") .. " " .. customCount) or ns:L("quickCustom"), minW = 56, maxW = 102, active = db.selected == "custom" },
        { btn = browse.questChip, text = questCount > 0 and (ns:L("quickQuest") .. " " .. questCount) or ns:L("quickQuest"), minW = 48, maxW = 84, active = db.selected == "quest" },
        { btn = browse.resetChip, text = ns:L("quickReset"), minW = 46, maxW = 82, active = false },
    }
    local row2Widths = measureChipWidths(row2Chips, totalWidth - 156, 4, 46)
    local prev2 = nil
    for i, item in ipairs(row2Chips) do
        local btn = item.btn
        btn:SetWidth(row2Widths[i])
        btn:SetLabel(item.text)
        btn:SetActive(item.active)
        btn:ClearAllPoints()
        if not prev2 then
            btn:SetPoint("TOPLEFT", browse.panel, "TOPLEFT", browse.leftOffset, -51)
        else
            btn:SetPoint("LEFT", prev2, "RIGHT", 4, 0)
        end
        prev2 = btn
    end
    browse.keywordBox:ClearAllPoints()
    browse.keywordBox:SetPoint("LEFT", browse.resetChip, "RIGHT", 6, 0)
    browse.keywordBox:SetPoint("RIGHT", browse.panel, "RIGHT", -12, 0)

    browse.searchBox.UpdatePlaceholder()
    browse.keywordBox.UpdatePlaceholder()

    local posts = ns.GetFilteredPosts(db.selected, browse.search:GetText())
    local totalAll = #ns.Posts
    local lfmN, lfgN = 0, 0
    for i = 1, #posts do
        if posts[i].kind == "lfg" then lfgN = lfgN + 1 else lfmN = lfmN + 1 end
    end

    -- KPI Strip values
    browse.kpiShown:SetLabel(string.format(ns:L("kpiShown"), #posts, totalAll), S().accent)
    browse.kpiSplit:SetLabel(
        colorize(ns:L("kindLFM") .. " " .. lfmN, S().accent)
        .. colorize(" · ", S().textMuted)
        .. colorize(ns:L("kindLFG") .. " " .. lfgN, S().lfg))
    local fCount = activeFilterCount()
    browse.kpiFilter:SetLabel(fCount > 0 and string.format(ns:L("kpiFilterActive"), fCount) or ns:L("kpiNoFilter"))
    browse.kpiFilter:SetActive(fCount > 0)
    browse.kpiFilter:SetEnabledState(fCount > 0)

    local lid = ns.CurrentLayerInfo and ns.CurrentLayerInfo() or nil
    local lst = ns.GetLayerSwapStatus and ns.GetLayerSwapStatus() or {}
    local peerN = lst.otherPeers or 0
    browse.kpiLayer:SetLabel(lid
        and string.format(ns:L("kpiLayer"), lid, peerN)
        or string.format(ns:L("kpiLayerOff"), peerN))
    browse.kpiLayer:SetActive(lid ~= nil)

    local lfgChan = ns.GetJoinedLFGChannel()
    browse.kpiChan:SetLabel(lfgChan and string.format(ns:L("kpiChanIn"), lfgChan.id) or ns:L("kpiChanOut"))
    browse.kpiChan.activeColor = lfgChan and S().accent or S().warning
    browse.kpiChan.accent = not lfgChan
    browse.kpiChan:SetActive(lfgChan ~= nil)

    browse.list:SetData(posts, true)
    if #posts == 0 then
        browse.empty:SetText(totalAll == 0 and ns:L("emptyList") or ns:L("emptyFilter"))
        browse.empty:Show()
    else
        browse.empty:Hide()
    end
end

local function composeState() return ns.db.compose end

local function regenerate(force)
    local c = composeState()
    if force or not compose.dirty then
        compose.dirty = false
        compose.messageEdit.programmatic = true
        compose.messageEdit:SetText(ns.BuildPostText(c))
        compose.messageEdit.programmatic = false

        if compose.cursor then compose.cursor.message = nil end
    end
end

compose.cursor = {}
function compose.InsertLink(link)
    if type(link) ~= "string" or link == "" or not compose.messageEdit then return false end
    local which
    if compose.messageEdit:HasFocus() then which = "message"
    elseif compose.noteEdit:HasFocus() then which = "note"
    elseif compose.lastBox then which = compose.lastBox
    elseif compose.dirty then which = "message"
    else which = "note" end
    local edit = which == "message" and compose.messageEdit or compose.noteEdit
    local limit = which == "message" and POST_BYTES or NOTE_BYTES
    local text = edit:GetText() or ""

    if #text + #link > limit - 1 then
        ns.Print(ns:L("linkTooLong"))
        return true
    end
    if not edit:HasFocus() then
        local pos = tonumber(compose.cursor[which]) or #text
        edit:SetFocus()
        pcall(edit.SetCursorPosition, edit, math.max(0, math.min(pos, #text)))
    end
    edit:Insert(link)
    if which == "message" then
        compose.dirty = true
    else
        composeState().note = edit:GetText() or ""
        regenerate(false)
    end
    compose.UpdateByteCount()
    return true
end

do
    local LINK_NAME = "BayzUI-GroupFinder"
    local function chatBoxOpen()
        local fn = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
        if type(fn) ~= "function" then return false end
        local ok, box = pcall(fn)
        return ok and box ~= nil
    end
    local function linkBoxes()
        local reg = _G.BayzUI_LinkBoxes
        if type(reg) ~= "table" then
            reg = { api = 1, boxes = {} }
            _G.BayzUI_LinkBoxes = reg
        end
        if type(reg.boxes) ~= "table" then reg.boxes = {} end
        return reg
    end
    local function askBox(box, fn)
        if type(box) ~= "table" or type(box[fn]) ~= "function" then return nil end
        local ok, v = pcall(box[fn])
        if ok and not ns.IsSecret(v) then return v end
        return nil
    end

    local function otherBoxFirst()
        local mine = compose.typedAt or 0
        for name, box in pairs(linkBoxes().boxes) do
            if name ~= LINK_NAME then
                if askBox(box, "Focused") == true then return true end
                if askBox(box, "Open") == true then
                    local at = tonumber(askBox(box, "TypedAt")) or 0
                    if at > mine or (at == mine and name < LINK_NAME) then return true end
                end
            end
        end
        return false
    end

    function compose.NoteTyped()
        local reg = linkBoxes()
        reg.seq = (tonumber(reg.seq) or 0) + 1
        compose.typedAt = reg.seq
    end
    linkBoxes().boxes[LINK_NAME] = {
        Open = function() return (compose.panel and compose.panel:IsVisible() and compose.messageEdit) and true or false end,
        Focused = function()
            return (compose.messageEdit and (compose.messageEdit:HasFocus() or compose.noteEdit:HasFocus())) and true or false
        end,
        TypedAt = function() return compose.typedAt or 0 end,
    }
    local function postWantsLink()
        if not (compose.panel and compose.panel:IsVisible() and compose.messageEdit) then return false end
        if compose.messageEdit:HasFocus() or compose.noteEdit:HasFocus() then return true end
        if chatBoxOpen() then return false end
        return not otherBoxFirst()
    end
    local function shiftClick()
        return type(IsModifiedClick) == "function" and IsModifiedClick("CHATLINK") and true or false
    end

    local lastLink, lastAt = nil, 0
    local function take(link)

        if lastLink == link and GetTime() - lastAt < 0.3 then return true end
        lastLink, lastAt = link, GetTime()
        return compose.InsertLink(link)
    end

    local function onInsertLink(link)
        if type(link) ~= "string" or ns.IsSecret(link) or not link:find("|H", 1, true) then return end
        if not postWantsLink() then return end

        if not (compose.messageEdit:HasFocus() or compose.noteEdit:HasFocus()) and not shiftClick() then return end
        take(link)
    end

    local function watched(questID)
        if type(QuestUtils_IsQuestWatched) == "function" then
            local ok, value = pcall(QuestUtils_IsQuestWatched, questID)
            if ok and not ns.IsSecret(value) then return value and true or false end
        end
        if C_QuestLog and type(C_QuestLog.GetQuestWatchType) == "function" then
            local ok, value = pcall(C_QuestLog.GetQuestWatchType, questID)
            if ok and not ns.IsSecret(value) then return value ~= nil end
        end
        return nil
    end
    local function keepTracking(questID)
        local before = watched(questID)
        if before == nil or not (C_Timer and C_Timer.After and C_QuestLog) then return end
        C_Timer.After(0, function()
            local now = watched(questID)
            if now == nil or now == before then return end
            local fn = before and C_QuestLog.AddQuestWatch or C_QuestLog.RemoveQuestWatch
            if type(fn) == "function" then pcall(fn, questID) end
        end)
    end

    local function onQuestClick(questID)
        if type(questID) ~= "number" or ns.IsSecret(questID) or not shiftClick() then return end
        if not postWantsLink() then return end
        local open = chatBoxOpen()
        local link = ns.QuestLink(questID)
        if link and take(link) and not open then keepTracking(questID) end
    end

    _G.BayzUI_GroupFinderTakeLink = function(link)
        if type(link) ~= "string" or link == "" or not postWantsLink() then return false end
        return take(link) and true or false
    end
    local hooks = {
        { _G, "ChatEdit_InsertLink", onInsertLink },
        { ChatFrameUtil, "InsertLink", onInsertLink },
        { _G, "ChatEdit_TryInsertQuestLinkForQuestID", onQuestClick },
        { ChatFrameUtil, "TryInsertQuestLinkForQuestID", onQuestClick },
    }
    for _, h in ipairs(hooks) do
        local owner, name, fn = h[1], h[2], h[3]
        if type(owner) == "table" and type(owner[name]) == "function" then
            hooksecurefunc(owner, name, function(arg) pcall(fn, arg) end)
        end
    end
end

local function dungeonMenuItems()
    local items = {}
    for _, sec in ipairs(SIZE_SECTIONS) do
        local bucket = {}
        for _, dungeon in ipairs(ns.Dungeons) do
            if (dungeon.raidSize or 5) == sec.sizeNum then
                bucket[#bucket + 1] = dungeon
            end
        end
        if #bucket > 0 then
            items[#items + 1] = {
                header = true,
                text = function() return string.format("%s (%d)", ns:L(sec.secLoc), #bucket) end,
                color = sec.color,
            }
            for _, dungeon in ipairs(bucket) do
                local subText, subCol = dungeonLevelBadge(dungeon)
                items[#items + 1] = {
                    value = dungeon.key,
                    text = function() return ns:GetDungeonName(dungeon.key) end,
                    sub = subText,
                    subColor = subCol,
                    color = ns:DungeonFitsLevel(dungeon.key) and S().accent or nil,
                }
            end
        end
    end
    items[#items + 1] = { value = "quest", text = function() return ns:L("catQuest") end }
    items[#items + 1] = { value = "other", text = function() return ns:L("noDungeon") end }
    return items
end

local reminder, updateReminderPost

local function composeCooldownOnUpdate(self, elapsed)
    self.tick = (self.tick or 0) + elapsed
    if self.tick < 0.5 then return end
    self.tick = 0
    compose.UpdateSendButton()
end

local function buildCompose(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, CONTENT_TOP)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, FOOTER_HEIGHT)
    compose.panel = panel

    local x1, x2 = 24, 430
    local function onChange()
        compose.Refresh()
        regenerate(false)
    end

    compose.modeLabel = UIKit:CreateSectionLabel(panel, x1, -6)
    compose.lfmBtn = UIKit:CreateButton(panel, 180, 28, "")
    compose.lfmBtn:SetPoint("TOPLEFT", x1, -28)
    compose.lfmBtn:SetScript("OnClick", function() composeState().mode = "lfm"; onChange() end)
    compose.lfgBtn = UIKit:CreateButton(panel, 180, 28, "")
    compose.lfgBtn:SetPoint("LEFT", compose.lfmBtn, "RIGHT", 6, 0)
    compose.lfgBtn.activeColor = S().lfg
    compose.lfgBtn:SetScript("OnClick", function() composeState().mode = "lfg"; onChange() end)

    compose.dungeonLabel = UIKit:CreateSectionLabel(panel, x1, -72)
    compose.dungeonBtn = UIKit:CreateButton(panel, 366, 28, "")
    compose.dungeonBtn:SetPoint("TOPLEFT", x1, -94)
    compose.dungeonBtn:SetScript("OnClick", function(self)
        UIKit:ShowMenu(self, dungeonMenuItems(), {
            columns = 2, width = 220, current = composeState().dungeon,
            onSelect = function(value) composeState().dungeon = value; onChange() end,
        })
    end)
    compose.suggest = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    compose.suggest:SetPoint("TOPLEFT", compose.dungeonBtn, "BOTTOMLEFT", 2, -5)
    compose.suggest:SetTextColor(rgba(S().textMuted))

    compose.rolesLabel = UIKit:CreateSectionLabel(panel, x1, -158)
    compose.roleBtns = {}
    local prev
    for _, role in ipairs({ "tank", "healer", "dps" }) do
        local b = UIKit:CreateButton(panel, 118, 28, "")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", x1, -180) end
        b.role = role
        b.activeColor = S()[role]
        b:SetScript("OnClick", function(self)
            local roles = composeState().roles
            roles[self.role] = not roles[self.role] or nil
            onChange()
        end)
        compose.roleBtns[role] = b
        prev = b
    end

    compose.sizeLabel = UIKit:CreateSectionLabel(panel, x1, -224)
    compose.minus = UIKit:CreateButton(panel, 28, 28, "-")
    compose.minus:SetPoint("TOPLEFT", x1, -246)
    compose.sizeValue = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    compose.sizeValue:SetPoint("LEFT", compose.minus, "RIGHT", 10, 0)
    compose.sizeValue:SetWidth(44)
    compose.plus = UIKit:CreateButton(panel, 28, 28, "+")
    compose.plus:SetPoint("LEFT", compose.minus, "RIGHT", 64, 0)
    compose.minus:SetScript("OnClick", function()
        composeState().size = math.max(1, composeState().size - 1); onChange()
    end)
    compose.plus:SetScript("OnClick", function()
        local c = composeState()
        c.size = math.min(ns:GetGroupCapacity(c.dungeon) - 1, c.size + 1); onChange()
    end)

    compose.noteLabel = UIKit:CreateSectionLabel(panel, x1, -290)
    local noteBox, noteEdit = UIKit:CreateEditBox(panel, 366, 28, function() return ns:L("notePlaceholder") end)
    noteBox:SetPoint("TOPLEFT", x1, -312)

    noteEdit:SetMaxBytes(NOTE_BYTES)
    noteEdit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            composeState().note = self:GetText()
            regenerate(false)
        end
    end)
    noteEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    compose.noteBox, compose.noteEdit = noteBox, noteEdit

    compose.channelLabel = UIKit:CreateSectionLabel(panel, x2, -6)
    compose.channelBtn = UIKit:CreateButton(panel, 366, 28, "")
    compose.channelBtn:SetPoint("TOPLEFT", x2, -28)
    compose.channelBtn:SetScript("OnClick", function(self)

        UIKit:ShowMenu(self, ns.TargetMenuItems(composeState()), {
            multi = true,
            isSelected = function(value) return ns.IsTargetPicked(composeState(), value) end,
            onToggle = function(value) ns.ToggleTarget(composeState(), value); compose.Refresh() end,
        })
    end)
    compose.channelBtn.tooltip = function() return ns:L("channelTip") end

    compose.messageLabel = UIKit:CreateSectionLabel(panel, x2, -72)
    compose.rebuildBtn = UIKit:CreateButton(panel, 110, 22, "", false, "GameFontHighlightSmall")
    compose.rebuildBtn:SetPoint("TOPRIGHT", panel, "TOPLEFT", x2 + 366, -68)
    compose.rebuildBtn:SetScript("OnClick", function() regenerate(true) end)

    compose.questBtn = UIKit:CreateButton(panel, 110, 22, "", false, "GameFontHighlightSmall")
    compose.questBtn:SetPoint("RIGHT", compose.rebuildBtn, "LEFT", -6, 0)
    compose.questBtn:SetScript("OnClick", function(self)
        local items = {}
        for _, quest in ipairs(ns.LogQuests()) do
            local questID, title = quest.questID, quest.title
            items[#items + 1] = { value = questID, text = title, sub = quest.level and ("[" .. quest.level .. "]") or nil }
        end
        if #items == 0 then
            items[1] = { text = ns:L("noQuests"), color = S().textMuted }
        end
        UIKit:ShowMenu(self, items, {
            columns = #items > 18 and 2 or 1, width = 260,
            onSelect = function(questID)
                for _, quest in ipairs(ns.LogQuests()) do
                    if quest.questID == questID then
                        compose.InsertLink(ns.QuestLink(questID, quest.title))
                        break
                    end
                end
            end,
        })
    end)
    compose.questBtn.tooltip = function() return ns:L("questLinkTip") end
    local msgBox, msgEdit = UIKit:CreateEditBox(panel, 366, 96, nil, true)
    msgBox:SetPoint("TOPLEFT", x2, -94)
    msgEdit:SetMaxBytes(255)
    msgEdit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and not self.programmatic then compose.dirty = true end
        compose.UpdateByteCount()
        if compose.sendBtn then compose.UpdateSendButton() end
    end)
    msgEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    msgEdit:HookScript("OnEditFocusGained", function() compose.lastBox = "message"; compose.NoteTyped() end)
    noteEdit:HookScript("OnEditFocusGained", function() compose.lastBox = "note"; compose.NoteTyped() end)
    msgEdit:HookScript("OnEditFocusLost", function(self) compose.cursor.message = self:GetCursorPosition() end)
    noteEdit:HookScript("OnEditFocusLost", function(self) compose.cursor.note = self:GetCursorPosition() end)
    compose.messageEdit = msgEdit
    compose.bytes = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    compose.bytes:SetPoint("TOPRIGHT", msgBox, "BOTTOMRIGHT", -2, -4)
    compose.bytes:SetTextColor(rgba(S().textMuted))

    compose.tip = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    compose.tip:SetPoint("TOPLEFT", msgBox, "BOTTOMLEFT", 2, -24)
    compose.tip:SetWidth(362)
    compose.tip:SetJustifyH("LEFT")
    compose.tip:SetTextColor(rgba(S().textMuted))

    compose.repeatBtn = UIKit:CreateButton(panel, 366, 24, "", false, "GameFontHighlightSmall")
    compose.repeatBtn:SetPoint("TOPLEFT", x2, -270)
    compose.repeatBtn:SetScript("OnClick", function()
        local c = composeState()
        local list, cur = ns.REPEAT_CHOICES, tonumber(c.repeatEvery) or 0
        local nextValue = list[1]
        for i, v in ipairs(list) do
            if v == cur then nextValue = list[i % #list + 1] break end
        end
        c.repeatEvery = nextValue
        if nextValue == 0 then ns.StopRepeat(true) end
        compose.Refresh()
    end)
    compose.repeatBtn.tooltip = function() return ns:L("repeatTip") end

    compose.sendBtn = UIKit:CreateButton(panel, 366, 36, "", true, "GameFontNormal")
    compose.sendBtn:SetPoint("TOPLEFT", x2, -312 + 8)
    compose.sendBtn:SetScript("OnClick", function()
        local c = composeState()
        local targets = ns.ComposeTargets(c)
        local text = compose.messageEdit:GetText()
        local ok, sent, tried = ns.SendPost(text, targets)
        if ok then
            compose.status = (tried or 1) > 1 and string.format(ns:L("sentCount"), sent, tried) or ns:L("sentMsg")
            ns.StartRepeat(text, targets, c.mode)
            if reminder and reminder:IsShown() and updateReminderPost then
                updateReminderPost(reminder)
            end
        end
        compose.Refresh()
    end)
    compose.statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    compose.statusText:SetPoint("TOP", compose.sendBtn, "BOTTOM", 0, -6)
    compose.statusText:SetTextColor(rgba(S().accent))

    panel:SetScript("OnShow", function()
        compose.UpdateSendButton()
    end)
end

function compose.UpdateByteCount()
    local text = compose.messageEdit:GetText() or ""
    compose.bytes:SetText(#text .. " / 255")
end

function compose.UpdateSendButton()
    local left = ns.SendCooldownLeft()
    local label, enabled
    if left > 0 then
        label = string.format(ns:L("sendWait"), left)
        enabled = false
    else
        label = ns:L("send")
        enabled = (compose.messageEdit:GetText() or "") ~= ""
        compose.status = nil
    end
    if compose.lastSendLabel ~= label then
        compose.lastSendLabel = label
        compose.sendBtn:SetLabel(label)
    end
    if compose.lastSendEnabled ~= enabled then
        compose.lastSendEnabled = enabled
        compose.sendBtn:SetEnabledState(enabled)
    end
    local status = compose.status or ""
    if compose.lastStatusText ~= status then
        compose.lastStatusText = status
        compose.statusText:SetText(status)
    end
    if compose.panel then
        if left > 0 then
            if not compose.cooldownTicking then
                compose.cooldownTicking = true
                compose.panel.tick = 0
                compose.panel:SetScript("OnUpdate", composeCooldownOnUpdate)
            end
        elseif compose.cooldownTicking then
            compose.cooldownTicking = false
            compose.panel.tick = 0
            compose.panel:SetScript("OnUpdate", nil)
        end
    end
end

function compose.Refresh()
    local c = composeState()
    if not c.dungeon then c.dungeon = ns:SuggestDungeon() end
    ns.ComposeTargets(c)
    local lfg = c.mode == "lfg"

    compose.modeLabel:SetText(ns:L("composeMode"))
    compose.lfmBtn:SetLabel(ns:L("modeLFM"))
    compose.lfmBtn:SetActive(not lfg)
    compose.lfgBtn:SetLabel(ns:L("modeLFG"))
    compose.lfgBtn:SetActive(lfg)

    compose.dungeonLabel:SetText(ns:L("dungeon"))
    local name = c.dungeon == "other" and ns:L("noDungeon") or ns:GetDungeonName(c.dungeon)
    local levels = ns:GetDungeonLevels(c.dungeon)
    compose.dungeonBtn:SetLabel(name .. (levels ~= "" and ("  (" .. levels .. ")") or "") .. "  ▼")
    local suggestKey = ns:SuggestDungeon()
    compose.suggest:SetText(string.format(ns:L("suggest"), ns.PlayerLevel(), ns:GetDungeonName(suggestKey)))

    compose.rolesLabel:SetText(ns:L(lfg and "rolesMine" or "rolesNeed"))
    for role, b in pairs(compose.roleBtns) do
        b:SetLabel(ns:L(role == "tank" and "roleTank" or role == "healer" and "roleHeal" or "roleDps"))
        b:SetActive(c.roles[role])
    end

    compose.sizeLabel:SetText(ns:L("members"))
    local capacity = ns:GetGroupCapacity(c.dungeon)
    c.size = math.max(1, math.min(capacity - 1, tonumber(c.size) or 1))
    compose.sizeValue:SetText(c.size .. " / " .. capacity)
    for _, w in ipairs({ compose.sizeLabel, compose.minus, compose.plus, compose.sizeValue }) do w:SetShown(not lfg) end

    compose.noteLabel:SetText(ns:L("note"))
    if not compose.noteEdit:HasFocus() then compose.noteEdit:SetText(c.note or "") end
    compose.noteBox.UpdatePlaceholder()

    compose.channelLabel:SetText(ns:L("channel"))
    compose.channelBtn:SetLabel(ns.TargetsLabel(c) .. "  ▼")
    compose.messageLabel:SetText(ns:L("message"))
    compose.rebuildBtn:SetLabel(ns:L("rebuild"))
    compose.questBtn:SetLabel(ns:L("questLink"))
    compose.tip:SetText(ns:L("spamTip"))
    local every = tonumber(c.repeatEvery) or 0
    local everyText = every > 0 and string.format(ns:L("repeatEvery"), every % 60 == 0 and string.format(ns:L("repeatMin"), every / 60)
        or string.format(ns:L("repeatMinSec"), math.floor(every / 60), every % 60)) or ns:L("repeatOff")
    compose.repeatBtn:SetLabel(string.format(ns:L("repeatLabel"), everyText))
    compose.repeatBtn:SetActive(every > 0)
    compose.UpdateByteCount()
    compose.UpdateSendButton()
end

local function reminderCooldownOnUpdate(self, elapsed)
    self.tick = (self.tick or 0) + elapsed
    if self.tick < 0.5 then return end
    self.tick = 0
    updateReminderPost(self)
end

updateReminderPost = function(self)
    local left = ns.SendCooldownLeft()
    local label = left > 0 and string.format(ns:L("sendWait"), left) or ns:L("repostBtn")
    local enabled = left <= 0
    if self.lastPostLabel ~= label then
        self.lastPostLabel = label
        self.post:SetLabel(label)
    end
    if self.lastPostEnabled ~= enabled then
        self.lastPostEnabled = enabled
        self.post:SetEnabledState(enabled)
    end
    if left > 0 then
        if not self.cooldownTicking then
            self.cooldownTicking = true
            self.tick = 0
            self:SetScript("OnUpdate", reminderCooldownOnUpdate)
        end
    elseif self.cooldownTicking then
        self.cooldownTicking = false
        self.tick = 0
        self:SetScript("OnUpdate", nil)
    end
end

local function buildReminder()
    local f = CreateFrame("Frame", "BayzUIGroupFinderRepost", UIParent, "BackdropTemplate")
    f:SetSize(304, 74)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    UIKit:ApplyBackdrop(f)
    f:SetBackdropColor(rgba(S().bgSecondary))
    f:SetBackdropBorderColor(rgba(S().accent))
    if ns.Skin then ns.Skin.Window(f) end
    if UISpecialFrames then table.insert(UISpecialFrames, "BayzUIGroupFinderRepost") end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint(1)
        ns.db.frames.repost = { point, relPoint, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
    end)
    local pos = ns.db.frames and ns.db.frames.repost
    if type(pos) == "table" and pos[1] then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -160)
    end

    local head = CreateFrame("Frame", nil, f, "BackdropTemplate")
    head:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    head:SetHeight(30)
    head:EnableMouse(false)
    head:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    head:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
    local accent = head:CreateTexture(nil, "ARTWORK")
    accent:SetColorTexture(rgba(S().accent))
    accent:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
    accent:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
    accent:SetHeight(2)
    if ns.Skin then ns.Skin.Header(head, accent) end

    f.title = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("LEFT", head, "LEFT", 10, 0)
    f.title:SetPoint("RIGHT", head, "RIGHT", -10, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetTextColor(rgba(S().accent))
    f.post = UIKit:CreateButton(f, 186, 26, "", true, "GameFontHighlightSmall")
    f.post:SetPoint("BOTTOMLEFT", 10, 9)
    f.post:SetScript("OnClick", function() ns.RepostNow() end)
    f.stop = UIKit:CreateButton(f, 88, 26, "", false, "GameFontHighlightSmall")
    f.stop:SetPoint("BOTTOMRIGHT", -10, 9)
    if ns.Skin then ns.Skin.Button(f.stop, "red") end
    f.stop:SetScript("OnClick", function() ns.StopRepeat() end)
    f:SetScript("OnHide", function(self)
        self.cooldownTicking = false
        self.tick = 0
        self:SetScript("OnUpdate", nil)
    end)
    f:Hide()
    return f
end

function ns.ShowRepostReminder(state)
    if not ns.db then return end
    reminder = reminder or buildReminder()
    reminder.title:SetText(string.format(ns:L("repostTitle"), state.count, ns.REPEAT_MAX))
    reminder.stop:SetLabel(ns:L("repostStop"))
    updateReminderPost(reminder)
    reminder:Show()
end

function ns.HideRepostReminder()
    if reminder then reminder:Hide() end
    if compose.panel and compose.panel:IsShown() then
        compose.UpdateSendButton()
    end
end

local keywordPopup

local function buildKeywordPopup()
    local f = CreateFrame("Frame", "BayzUIGroupFinderKeywordPopup", UIParent, "BackdropTemplate")
    f:SetSize(420, 96)
    f:SetPoint("TOP", UIParent, "TOP", 0, -56)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    UIKit:ApplySurface(f, S().bgSecondary, S().accent)
    if ns.Skin then ns.Skin.Window(f) end
    if UISpecialFrames then table.insert(UISpecialFrames, "BayzUIGroupFinderKeywordPopup") end

    local accentTop = f:CreateTexture(nil, "ARTWORK")
    accentTop:SetColorTexture(rgba(S().accent))
    accentTop:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    accentTop:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    accentTop:SetHeight(2)
    f.accentTop = accentTop

    f.title = UIKit:CreateLabel(f, "GameFontNormal", "TOPLEFT", f, "TOPLEFT", 14, -12, S().accent)
    f.title:SetWidth(356)
    f.title:SetJustifyH("LEFT")

    f.message = UIKit:CreateLabel(f, "GameFontHighlightSmall", "TOPLEFT", 14, -37)
    f.message:SetPoint("BOTTOMRIGHT", -14, 11)
    f.message:SetJustifyH("LEFT")
    f.message:SetJustifyV("TOP")
    f.message:SetWordWrap(true)
    if f.message.SetMaxLines then f.message:SetMaxLines(3) end

    local close = UIKit:CreateCloseButton(f, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    f:SetScript("OnHide", function(self)
        if self.timer then
            self.timer:Cancel()
            self.timer = nil
        end
    end)
    return f
end

function ns.ShowKeywordAlert(title, message)
    keywordPopup = keywordPopup or buildKeywordPopup()
    local f = keywordPopup
    if f.timer then f.timer:Cancel() end
    ns.FitText(f.title, title, 356, 13, 10)
    f.message:SetText(message)
    f:Show()
    f:Raise()
    f.timer = C_Timer.NewTimer(8, function()
        f.timer = nil
        f:Hide()
    end)
end

local function savePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint(1)
    ns.db.frames.main = { point, relPoint, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
end

setTab = function(tab)
    ns.db.tab = tab
    UIKit.HideMenu()
    ns.RefreshMainWindow()
end

local function buildWindow()
    window = CreateFrame("Frame", "BayzUIGroupFinderMain", UIParent, "BackdropTemplate")
    window:SetSize(WIDTH, HEIGHT)
    local pos = ns.db.frames.main
    if type(pos) == "table" and pos[1] then
        window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetClampedToScreen(false)
    window:SetMovable(true)
    window:EnableMouse(true)
    UIKit:ApplyBackdrop(window, 1, 1)
    window:SetBackdropColor(rgba(S().bgPrimary))
    window:SetBackdropBorderColor(rgba(S().border))
    if ns.Skin then ns.Skin.Window(window) end
    window.OnMoved = savePosition
    if UISpecialFrames then tinsert(UISpecialFrames, "BayzUIGroupFinderMain") end

    local top = UIKit:CreateHeader(window, ns.TITLE)
    window.subtitle = top.subtitle
    window.subtitle:SetWidth(520)

    local close = UIKit:CreateCloseButton(top, function() window:Hide() end)
    close:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    local gear = UIKit:CreateButton(top, 64, 22, "", false, "GameFontHighlightSmall")
    gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
    gear:SetFrameLevel(top:GetFrameLevel() + 3)
    gear:SetScript("OnClick", function() ns:ToggleOptions() end)
    window.gear = gear

    window.browseTab = UIKit:CreateButton(window, 126, 26, "")
    window.browseTab:SetPoint("TOPLEFT", 12, -66)
    window.browseTab:SetScript("OnClick", function() setTab("browse") end)
    window.composeTab = UIKit:CreateButton(window, 126, 26, "")
    window.composeTab:SetPoint("LEFT", window.browseTab, "RIGHT", 6, 0)
    window.composeTab:SetScript("OnClick", function() setTab("compose") end)
    window.layerTab = UIKit:CreateButton(window, 126, 26, "")
    window.layerTab:SetPoint("LEFT", window.composeTab, "RIGHT", 6, 0)
    window.layerTab:SetScript("OnClick", function() setTab("layer") end)

    window.lfgBtn = UIKit:CreateButton(window, 170, 26, "", true, "GameFontHighlightSmall")
    window.lfgBtn:SetPoint("TOPRIGHT", -12, -66)
    window.lfgBtn:SetScript("OnClick", function()
        if ns.GetJoinedLFGChannel() then return end
        ns.JoinLFGChannelNow()

        for _, wait in ipairs({ 1, 3, 6 }) do
            C_Timer.After(wait, function() ns.RefreshMainWindow() end)
        end
    end)
    window.lfgBtn.tooltip = function()
        local lfg = ns.GetJoinedLFGChannel()
        return lfg and string.format(ns:L("lfgInTip"), lfg.id) or ns:L("lfgJoinTip")
    end

    buildBrowse(window)
    buildCompose(window)

    local lp = CreateFrame("Frame", nil, window)
    lp:SetPoint("TOPLEFT", 12, -100)
    lp:SetPoint("BOTTOMRIGHT", -12, 36)
    lp:Hide()
    window.layerPanel = lp

    local layerBox = CreateFrame("Frame", nil, lp, "BackdropTemplate")
    layerBox:SetPoint("TOPLEFT", 0, 0)
    layerBox:SetPoint("TOPRIGHT", 0, 0)
    layerBox:SetHeight(74)
    layerBox:EnableMouse(true)
    layerBox:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns:L("tabLayer"), 1, 0.92, 0.65, 1, true)
        GameTooltip:AddLine(ns:L("tipLayerStatus"), 0.90, 0.94, 0.98, true)
        GameTooltip:Show()
    end)
    layerBox:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    UIKit:ApplyBackdrop(layerBox, 1, 1)
    layerBox:SetBackdropColor(rgba(S().bgSecondary))
    layerBox:SetBackdropBorderColor(rgba(S().border))

    lp.swapBtn = UIKit:CreateButton(layerBox, 186, 26, "", true, "GameFontHighlightSmall")
    lp.swapBtn:SetPoint("TOPRIGHT", -10, -10)
    lp.swapBtn:SetScript("OnClick", function() if ns.RequestLayerSwap then ns.RequestLayerSwap() end end)
    lp.swapBtn.tooltip = function() return ns:L("tipLayerSwap") end

    lp.autoInvBtn = UIKit:CreateButton(layerBox, 186, 22, "", false, "GameFontHighlightSmall")
    lp.autoInvBtn:SetPoint("BOTTOMRIGHT", -10, 8)
    lp.autoInvBtn:SetScript("OnClick", function()
        ns.db.layerAutoHost = not (ns.db.layerAutoHost ~= false)
        ns.RefreshMainWindow()
    end)
    lp.autoInvBtn.tooltip = function() return ns:L("tipLayerAutoHost") end

    lp.layerInfo = layerBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lp.layerInfo:SetPoint("TOPLEFT", 12, -11)
    lp.layerInfo:SetPoint("RIGHT", lp.swapBtn, "LEFT", -12, 0)
    lp.layerInfo:SetJustifyH("LEFT")
    lp.layerInfo:SetWordWrap(false)
    lp.layerInfo:SetTextColor(rgba(S().accent))

    lp.layerHint = layerBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lp.layerHint:SetPoint("TOPLEFT", 12, -33)
    lp.layerHint:SetPoint("RIGHT", lp.autoInvBtn, "LEFT", -12, 0)
    lp.layerHint:SetPoint("BOTTOM", layerBox, "BOTTOM", 0, 8)
    lp.layerHint:SetJustifyH("LEFT")
    lp.layerHint:SetJustifyV("TOP")
    lp.layerHint:SetWordWrap(true)
    lp.layerHint:SetTextColor(rgba(S().textMuted))

    local noteBox = CreateFrame("Frame", nil, lp, "BackdropTemplate")
    noteBox:SetPoint("TOPLEFT", layerBox, "BOTTOMLEFT", 0, -8)
    noteBox:SetPoint("BOTTOMRIGHT", 0, 0)
    UIKit:ApplyBackdrop(noteBox, 1, 1)
    noteBox:SetBackdropColor(rgba(S().bgSecondary))
    noteBox:SetBackdropBorderColor(rgba(S().border))

    lp.noteTitle = noteBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lp.noteTitle:SetPoint("TOPLEFT", 12, -10)
    lp.noteTitle:SetTextColor(rgba(S().accent))

    lp.noteSub = noteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lp.noteSub:SetPoint("TOPRIGHT", -12, -12)
    lp.noteSub:SetJustifyH("RIGHT")
    lp.noteSub:SetTextColor(rgba(S().textMuted))

    local nameBox, nameEdit = UIKit:CreateEditBox(noteBox, 156, 24, function()
        return ns:L("noteNamePlaceholder")
    end)
    nameBox:SetPoint("TOPLEFT", 10, -34)
    lp.nameBox, lp.nameEdit = nameBox, nameEdit

    local reasonBox, reasonEdit = UIKit:CreateEditBox(noteBox, 260, 24, function()
        return ns:L("noteReasonPlaceholder")
    end)
    reasonBox:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
    lp.reasonBox, lp.reasonEdit = reasonBox, reasonEdit

    local function submitNote(kind)
        local n = (nameEdit:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if n == "" or not ns.SetPlayerNote then return end
        local r = (reasonEdit:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        ns.SetPlayerNote(n, kind, nil, r, n)
        nameEdit:SetText("")
        reasonEdit:SetText("")
        nameBox.UpdatePlaceholder()
        reasonBox.UpdatePlaceholder()
        nameEdit:ClearFocus()
        reasonEdit:ClearFocus()
        if lp.noteList then lp.noteList.offset = 0 end
        ns.RefreshMainWindow()
    end

    nameEdit:SetScript("OnEnterPressed", function()
        reasonEdit:SetFocus()
    end)
    reasonEdit:SetScript("OnEnterPressed", function()
        submitNote(IsShiftKeyDown() and "ignore" or "watch")
    end)

    local addIgnore = UIKit:CreateButton(noteBox, 88, 24, "", false, "GameFontHighlightSmall")
    addIgnore:SetPoint("TOPRIGHT", -10, -34)
    if ns.Skin then ns.Skin.Button(addIgnore, "red") end
    addIgnore:SetScript("OnClick", function() submitNote("ignore") end)
    addIgnore.tooltip = function() return ns:L("tipNoteIgnore") end
    lp.addIgnore = addIgnore

    local addWatch = UIKit:CreateButton(noteBox, 88, 24, "", false, "GameFontHighlightSmall")
    addWatch:SetPoint("RIGHT", addIgnore, "LEFT", -4, 0)
    addWatch:SetScript("OnClick", function() submitNote("watch") end)
    addWatch.tooltip = function() return ns:L("tipNoteWatch") end
    lp.addWatch = addWatch

    reasonBox:SetPoint("RIGHT", addWatch, "LEFT", -6, 0)

    local function createNoteRow(list)
        local row = CreateFrame("Frame", nil, list)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.del = UIKit:CreateButton(row, 54, 20, "", false, "GameFontHighlightSmall")
        row.del:SetPoint("RIGHT", -4, 0)
        if ns.Skin then ns.Skin.Button(row.del, "red") end
        row.del:SetScript("OnClick", function(self)
            if self._key and ns.RemovePlayerNote then
                ns.RemovePlayerNote(self._key)
                ns.RefreshMainWindow()
            end
        end)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", row.del, "LEFT", -8, 0)
        row.text:SetJustifyH("LEFT")
        return row
    end

    local function updateNoteRow(row, rec, idx)
        row.bg:SetColorTexture(0.06, 0.09, 0.13, idx % 2 == 0 and 0.65 or 0.35)
        local tag = rec.kind == "ignore"
            and ("|cffff5555" .. ns:L("noteTagIgnore") .. "|r ")
            or ("|cffffc244" .. ns:L("noteTagWatch") .. "|r ")
        local labelTxt = tag .. (rec.name or "?") .. (rec.reason and rec.reason ~= "" and ("  |cff9fb0c2— " .. rec.reason .. "|r") or "")
        local rowW = (row:GetWidth() or 700) - 74
        ns.FitText(row.text, labelTxt, math.max(120, rowW), 11, 9)
        row.del._key = rec.key
        row.del:SetLabel(ns:L("noteDelete"))
    end

    lp.noteList = UIKit:CreateScrollList(noteBox, 26, 2, 2, createNoteRow, updateNoteRow)
    lp.noteList:SetPoint("TOPLEFT", 10, -66)
    lp.noteList:SetPoint("BOTTOMRIGHT", -10, 8)

    lp.noteEmpty = noteBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lp.noteEmpty:SetPoint("CENTER", lp.noteList, "CENTER", 0, 0)
    lp.noteEmpty:SetTextColor(rgba(S().textMuted))

    lp.Refresh = function()
        if ns.PingLayerPeers then ns.PingLayerPeers(false) end
        local lid, capWait, _, zoneUsed, zoneCap, evictLeft
        if ns.CurrentLayerInfo then
            lid, capWait, _, zoneUsed, zoneCap, evictLeft = ns.CurrentLayerInfo()
        end
        capWait = capWait or 0
        zoneUsed = zoneUsed or 0
        zoneCap = zoneCap or 10
        evictLeft = evictLeft or 0
        local st = ns.GetLayerSwapStatus and ns.GetLayerSwapStatus() or {}
        local zoneSuffix = string.format(ns:L("layerZoneCountSuffix"), zoneUsed, zoneCap)
        local peerSuffix = string.format(ns:L("layerPeerSuffix"), st.otherPeers or 0)
        local infoStr = (lid and string.format(ns:L("layerInfoId"), tostring(lid)) or ns:L("layerInfoUnknown"))
            .. zoneSuffix .. peerSuffix
        lp.layerInfo:SetText(infoStr)
        if st.active and st.statusText then
            lp.layerHint:SetText(st.statusText)
        elseif evictLeft > 0 then
            lp.layerHint:SetText(string.format(ns:L("layerHintEvict"), evictLeft))
        elseif capWait > 0 then
            lp.layerHint:SetText(string.format(ns:L("layerHintZoneCap"), capWait))
        elseif not st.connected then
            lp.layerHint:SetText(ns:L("layerHintNoChan"))
        else
            lp.layerHint:SetText(ns:L("layerHintReady"))
        end
        lp.swapBtn:SetLabel(st.active and ns:L("layerSwapCancel") or ns:L("layerSwapAuto"))
        local hostOn, hostReady, hostReason = (ns.db.layerAutoHost ~= false), true, nil
        if ns.GetLayerHostStatus then
            hostOn, hostReady, hostReason = ns.GetLayerHostStatus()
        end
        local hostStateText
        if not hostOn then
            hostStateText = ns:L("stateOff")
        elseif hostReady then
            hostStateText = ns:L("stateOn")
        elseif hostReason == "group" then
            hostStateText = ns:L("hostPauseGroup")
        elseif hostReason == "instance" then
            hostStateText = ns:L("hostPauseInstance")
        elseif hostReason == "combat" then
            hostStateText = ns:L("hostPauseCombat")
        elseif hostReason == "taxi" then
            hostStateText = ns:L("hostPauseTaxi")
        elseif hostReason == "camp" then
            hostStateText = ns:L("hostPauseCamp")
        elseif hostReason == "evict" then
            hostStateText = ns:L("hostPauseEvict")
        elseif hostReason == "lfg" then
            hostStateText = ns:L("hostPauseLfg")
        elseif hostReason == "trade" then
            hostStateText = ns:L("hostPauseTrade")
        elseif hostReason == "dead" then
            hostStateText = ns:L("hostPauseDead")
        elseif hostReason == "afk" then
            hostStateText = ns:L("hostPauseAfk")
        elseif hostReason == "ratecap" then
            hostStateText = ns:L("hostPauseRate")
        else
            hostStateText = ns:L("hostPauseStandby")
        end
        lp.autoInvBtn:SetLabel(string.format(ns:L("layerAutoHost"), hostStateText))
        lp.autoInvBtn:SetActive(hostOn and hostReady)
        lp._cdActive = (evictLeft > 0 or capWait > 0) and not st.active

        local list = ns.ListPlayerNotes and ns.ListPlayerNotes("") or {}
        lp.noteTitle:SetText(string.format(ns:L("noteTitle"), #list))
        lp.noteSub:SetText(ns:L("noteTitleTip"))
        lp.nameBox.UpdatePlaceholder()
        lp.reasonBox.UpdatePlaceholder()
        lp.addWatch:SetLabel(ns:L("noteAddWatch"))
        lp.addIgnore:SetLabel(ns:L("noteAddIgnore"))
        lp.noteList:SetData(list, true)
        lp.noteEmpty:SetText(ns:L("noteEmpty"))
        lp.noteEmpty:SetShown(#list == 0)
    end
    lp._cdTick = 0
    lp:SetScript("OnUpdate", function(self, elapsed)
        if not self._cdActive then return end
        self._cdTick = (self._cdTick or 0) + (elapsed or 0)
        if self._cdTick < 1.0 then return end
        self._cdTick = 0
        local _, capWait, _, _, _, evictLeft
        if ns.CurrentLayerInfo then _, capWait, _, _, _, evictLeft = ns.CurrentLayerInfo() end
        capWait = capWait or 0
        evictLeft = evictLeft or 0
        if evictLeft > 0 then
            self.layerHint:SetText(string.format(ns:L("layerHintEvict"), evictLeft))
        elseif capWait > 0 then
            self.layerHint:SetText(string.format(ns:L("layerHintZoneCap"), capWait))
        else
            self._cdActive = false
            self.Refresh()
        end
    end)

    window.footer = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.footer:SetPoint("BOTTOMLEFT", 16, 12)
    window.footer:SetTextColor(rgba(S().textMuted))
    window.clearBtn = UIKit:CreateButton(window, 110, 22, "", false, "GameFontHighlightSmall")
    window.clearBtn:SetPoint("BOTTOMRIGHT", -20, 7)
    window.clearBtn:SetScript("OnClick", function()
        if ns.IsBrowsePaused() then ns.ToggleBrowsePause() end
        ns.ClearPosts()
    end)
    window.clearBtn.tooltip = function() return ns:L("tipClearPosts") end
    local function footerButton(width, previous, action)
        local b = UIKit:CreateButton(window, width, 22, "", false, "GameFontHighlightSmall")
        b:SetPoint("RIGHT", previous, "LEFT", -4, 0)
        b:SetScript("OnClick", function() action(); ns.RefreshMainWindow() end)
        return b
    end
    window.restore = footerButton(98, window.clearBtn, function() ns.RestoreBrowsePosts(true) end)
    window.restore.tooltip = function() return ns:L("tipRestorePosts") end
    window.pause = footerButton(142, window.restore, ns.ToggleBrowsePause)
    window.pause.tooltip = function() return ns:L("tipPauseFeed") end
    window.sort = footerButton(100, window.pause, function() ns.db.sortBySender = not ns.db.sortBySender end)
    window.sort.tooltip = function() return ns:L("tipSortSender") end
    window.version = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    window.version:SetPoint("RIGHT", window.clearBtn, "LEFT", -12, 0)

    window:SetScript("OnShow", function() ns.RefreshMainWindow() end)
    window:SetScript("OnHide", function()
        UIKit.HideMenu()
        if ns.IsBrowsePaused() then ns.ToggleBrowsePause() end
        if ns.RefreshLauncher then ns.RefreshLauncher() end
    end)

    browse.panel.ticker = 0
    browse.panel:SetScript("OnUpdate", function(self, elapsed)
        self.ticker = self.ticker + elapsed
        if self.ticker >= 20 then
            self.ticker = 0
            browse.list:Refresh()
        end
    end)

    window:Hide()
end

function ns.RefreshMainWindow()
    if ns.RefreshLauncher then ns.RefreshLauncher() end
    if not window or not window:IsShown() then return end
    local db = ns.db
    local isCompose = db.tab == "compose"
    local isLayer = db.tab == "layer"
    local isBrowse = not isCompose and not isLayer

    local total = #ns.Posts
    window.subtitle:SetText(string.format(ns:L("subtitle"), total))
    window.gear:SetLabel(ns:L("settings"))
    window.browseTab:SetLabel(ns:L("tabBrowse"))
    window.browseTab:SetActive(isBrowse)
    window.composeTab:SetLabel(ns:L("tabCompose"))
    window.composeTab:SetActive(isCompose)
    if window.layerTab then
        window.layerTab:SetLabel(ns:L("tabLayer"))
        window.layerTab:SetActive(isLayer)
    end
    local lfg = ns.GetJoinedLFGChannel()
    window.lfgBtn:SetLabel(lfg and string.format(ns:L("lfgInBtn"), lfg.id) or ns:L("lfgJoinBtn"))
    window.lfgBtn.accent = not lfg
    window.lfgBtn:SetEnabledState(not lfg)

    browse.panel:SetShown(isBrowse)
    compose.panel:SetShown(isCompose)
    if window.layerPanel then window.layerPanel:SetShown(isLayer) end
    local new = ns.BrowsePausedCount(db.selected, browse.search:GetText())
    window.pause:SetShown(isBrowse)
    window.restore:SetShown(isBrowse)
    window.sort:SetShown(isBrowse)
    window.version:SetShown(not isBrowse)
    window.pause:SetLabel(new and ns:L("resumeFeed"):format(new) or ns:L("pauseFeed"))
    window.pause:SetActive(new ~= nil)
    window.sort:SetLabel(ns:L("senderOrder"))
    window.sort:SetActive(db.sortBySender == true)
    local hidden = ns.RestoreBrowsePosts(false)
    window.restore:SetLabel(ns:L("restorePosts"):format(hidden))
    window.restore:SetEnabledState(hidden > 0)
    window.clearBtn:SetShown(isBrowse)
    window.clearBtn:SetLabel(ns:L("clear"))
    window.footer:SetText(string.format(ns:L("footer"), total, db.expireMinutes))
    local ver = ns.GetVersion()
    window.version:SetText(ver ~= "" and ("v" .. ver .. "  ·  /bzgf") or "/bzgf")

    if isCompose then
        compose.Refresh()
        regenerate((compose.messageEdit:GetText() or "") == "")
    elseif isLayer then
        if window.layerPanel and window.layerPanel.Refresh then window.layerPanel.Refresh() end
    else
        browse.Refresh()
    end
end

function ns.MainWindowShown()
    return window and window:IsShown() or false
end

local DUNGEON_KEY_ALIASES = {
    kroldok = "krol",
    dmeast  = "dme",
    dmwest  = "dmw",
    dmnorth = "dmn",
}

local function resolveDungeonKey(dungeonKey, dungeonName)
    if type(dungeonKey) == "string" and dungeonKey ~= "" then
        local mapped = DUNGEON_KEY_ALIASES[dungeonKey] or dungeonKey
        if ns.DungeonByKey[mapped] then return mapped end
        local lowerKey = ns.LowerText(mapped)
        if ns.DungeonByKey[lowerKey] then return lowerKey end
    end
    if type(dungeonName) == "string" and dungeonName ~= "" then
        local needle = ns.LowerText(dungeonName)
        for _, dungeon in ipairs(ns.Dungeons) do
            if type(dungeon.name) == "table" then
                for _, locName in pairs(dungeon.name) do
                    if type(locName) == "string" and ns.LowerText(locName) == needle then
                        return dungeon.key
                    end
                end
            end
        end
    end
    return nil
end

function ns.OpenForDungeon(dungeonKey, dungeonName)
    if not ns.db then return false end
    if not window then buildWindow() end
    local resolved = resolveDungeonKey(dungeonKey, dungeonName)
    ns.db.tab = "browse"
    if browse.list then browse.list.offset = 0 end
    if resolved then
        ns.db.selected = resolved
        if browse.search and (browse.search:GetText() or "") ~= "" then
            browse.search:SetText("")
        end
        if ns.db.myLevelOnly and not ns:DungeonFitsLevel(resolved) then
            ns.db.myLevelOnly = false
        end
    else
        ns.db.selected = "all"
        if browse.search then
            browse.search:SetText(type(dungeonName) == "string" and dungeonName or "")
        end
    end
    window:Show()
    window:Raise()
    ns.RefreshMainWindow()
    if resolved and browse.categories and browse.categories.data then
        local visible = browse.categories:VisibleCount()
        for idx, item in ipairs(browse.categories.data) do
            if item.key == resolved then
                local cur = browse.categories.offset or 0
                if idx <= cur or idx > cur + visible then
                    local maxOff = math.max(0, #browse.categories.data - visible)
                    browse.categories.offset = math.max(0, math.min(maxOff, idx - math.floor(visible / 2)))
                    browse.categories:Refresh()
                end
                break
            end
        end
    end
    return true
end

function ns.OpenForQuest(questID, questTitle, questLink)
    if not ns.db then return false end
    if not window then buildWindow() end
    local qid = (not ns.IsSecret(questID)) and tonumber(questID) or nil
    local title = ns.SafeString(questTitle)
    local link = ns.SafeString(questLink)

    local linkText
    if link and link ~= "" then
        linkText = link
    elseif qid and qid > 0 then
        linkText = ns.QuestLink(qid, title)
    elseif title and title ~= "" then
        linkText = "[" .. title .. "]"
    else
        linkText = ""
    end

    local matchedDungeon
    if title and title ~= "" then
        local lowerTitle = ns.LowerText(title)
        for _, dungeon in ipairs(ns.Dungeons or {}) do
            if type(dungeon.name) == "table" then
                for _, locName in pairs(dungeon.name) do
                    if type(locName) == "string" and locName ~= "" and lowerTitle:find(ns.LowerText(locName), 1, true) then
                        matchedDungeon = dungeon.key
                        break
                    end
                end
            end
            if matchedDungeon then break end
        end
    end

    local c = composeState()
    c.mode = "lfg"
    c.dungeon = matchedDungeon or "quest"
    local role = ns.db.myRole
    if role ~= "tank" and role ~= "healer" and role ~= "dps" then
        local myRoles = ns.MyClassRoles and ns.MyClassRoles() or { dps = true }
        if myRoles.tank then role = "tank"
        elseif myRoles.healer then role = "healer"
        else role = "dps" end
    end
    c.roles = { [role] = true }
    c.note = linkText

    ns.db.tab = "compose"
    compose.dirty = false
    window:Show()
    window:Raise()
    ns.RefreshMainWindow()
    if compose.noteEdit then
        compose.noteEdit:SetText(linkText)
    end
    regenerate(true)
    if compose.messageEdit then
        local currentMsg = compose.messageEdit:GetText() or ""
        if linkText ~= "" and not currentMsg:find(linkText, 1, true) then
            local combined = ns.ClampChat((currentMsg ~= "" and (currentMsg .. " ") or "") .. linkText, POST_BYTES)
            compose.messageEdit.programmatic = true
            compose.messageEdit:SetText(combined)
            compose.messageEdit.programmatic = false
        end
        compose.UpdateByteCount()
        compose.UpdateSendButton()
    end
    return true
end

function ns.ToggleMainWindow(tab)
    if not ns.db then return end
    if not window then buildWindow() end
    if tab then ns.db.tab = tab end
    if window:IsShown() and not tab then
        window:Hide()
    else
        window:Show()
        window:Raise()
        ns.RefreshMainWindow()
    end
end

function ns.ResetMainWindowPosition()
    ns.db.frames.main = nil
    if window then
        window:ClearAllPoints()
        window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
end

ns.OnPostsChanged(function() ns.RefreshMainWindow() end)

local GroupFinderAPI = _G.BayzUI_GroupFinderAPI or {}
_G.BayzUI_GroupFinderAPI = GroupFinderAPI
GroupFinderAPI.OpenForQuest = ns.OpenForQuest
GroupFinderAPI.OpenForDungeon = ns.OpenForDungeon
GroupFinderAPI.GetPostTranslation = ns.GetPostTranslation
GroupFinderAPI.GetDungeonWishlist = ns.GetDungeonWishlist
