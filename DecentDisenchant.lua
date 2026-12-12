-- DecentDisenchant: Auction House green-item value finder for WoW 3.3.5 clients.
local TAB_INDEX
local RESULT_ROWS = {}
local results = {}
local filterTier = "all"
local queryPending = false
local queryText = ""
local shown = false
local currentPage = 0
local totalPages = 0
local resultCount = 0
local searchClass = 2 -- Armor first; then weapon.
local searchPhase = 1
local totalByClass = {}
local searchesComplete = false
local pagingPhase = 0
local eventFrame
local createUI
local initWait = 0

local ROW_COUNT = 12
local ROW_HEIGHT = 24
local MATERIALS = {
    [10938] = { "Lesser Magic Essence", "other" }, [10939] = { "Greater Magic Essence", "other" },
    [10940] = { "Strange Dust", "other" }, [10978] = { "Small Glimmering Shard", "other" },
    [10998] = { "Lesser Astral Essence", "other" }, [11082] = { "Greater Astral Essence", "other" },
    [11083] = { "Soul Dust", "other" }, [11084] = { "Large Glimmering Shard", "other" },
    [11134] = { "Lesser Mystic Essence", "other" }, [11135] = { "Greater Mystic Essence", "other" },
    [11137] = { "Vision Dust", "other" }, [11138] = { "Small Glowing Shard", "other" },
    [11139] = { "Large Glowing Shard", "other" }, [11174] = { "Lesser Nether Essence", "dream" },
    [11175] = { "Greater Nether Essence", "dream" }, [11176] = { "Dream Dust", "dream" },
    [11177] = { "Small Radiant Shard", "dream" }, [11178] = { "Large Radiant Shard", "dream" },
    [14343] = { "Small Brilliant Shard", "illusion" }, [14344] = { "Large Brilliant Shard", "illusion" },
    [16202] = { "Lesser Eternal Essence", "illusion" }, [16203] = { "Greater Eternal Essence", "illusion" },
    [16204] = { "Illusion Dust", "illusion" }, [20725] = { "Nexus Crystal", "illusion" },
    [22445] = { "Arcane Dust", "other" }, [22446] = { "Greater Planar Essence", "other" },
    [22447] = { "Lesser Planar Essence", "other" }, [22448] = { "Small Prismatic Shard", "other" },
    [22449] = { "Large Prismatic Shard", "other" }, [22450] = { "Void Crystal", "other" },
    [34052] = { "Dream Shard", "other" }, [34053] = { "Small Dream Shard", "other" },
    [34054] = { "Infinite Dust", "other" }, [34055] = { "Greater Cosmic Essence", "other" },
    [34056] = { "Lesser Cosmic Essence", "other" }, [34057] = { "Abyss Crystal", "other" },
}

-- Expected yield tables for uncommon armor and weapons. Each output is
-- { probability percent, average quantity, material item ID }.
local DUST = 10940
local SOUL = 11083
local VISION = 11137
local DREAM = 11176
local ILLUSION = 16204
local ARCANE = 22445
local INFINITE = 34054
local LMAG, GMAG, SMALL_GLIM = 10938, 10939, 10978
local LASTRAL, GASTRAL = 10998, 11082
local LMYSTIC, GMYSTIC = 11134, 11135
local LNET, GNET, SRAD, LRAD = 11174, 11175, 11177, 11178
local LETERNAL, GETERNAL, SBRILL, LBRILL = 16202, 16203, 14343, 14344
local LPLANAR, GPLANAR, SPRISM, LPRISM = 22447, 22446, 22448, 22449
local LCOSMIC, GCOSMIC, SDREAM, DS = 34056, 34055, 34053, 34052

local function out(probability, quantity, itemID)
    return { probability, quantity, itemID }
end

local function tier(level)
    if level <= 45 then return { out(75, 3.5, VISION), out(20, 1.5, LNET), out(5, 1, SRAD) } end
    if level <= 50 then return { out(75, 1.5, DREAM), out(20, 1.5, GNET), out(5, 1, LRAD) } end
    if level <= 55 then return { out(75, 3.5, DREAM), out(20, 1.5, LETERNAL), out(5, 1, SBRILL) } end
    if level <= 65 then return { out(75, 2.5, ILLUSION), out(20, 2, GETERNAL), out(5, 1, LBRILL) } end
    if level <= 80 then return { out(75, 2, ARCANE), out(22, 2, LPLANAR), out(3, 1, SPRISM) } end
    if level <= 99 then return { out(75, 2.5, ARCANE), out(22, 2.5, LPLANAR), out(3, 1, SPRISM) } end
    if level <= 120 then return { out(75, 3.5, ARCANE), out(22, 1.5, GPLANAR), out(3, 1, LPRISM) } end
    if level <= 151 then return { out(75, 2, INFINITE), out(22, 1.5, LCOSMIC), out(3, 1, SDREAM) } end
    return { out(75, 5.5, INFINITE), out(22, 1.5, GCOSMIC), out(3, 1, DS) }
end

local function money(copper)
    if not copper then return "-" end
    copper = math.floor(copper + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return string.format("%dg %02ds", g, s) end
    if s > 0 then return string.format("%ds %02dc", s, c) end
    return string.format("%dc", c)
end

local function materialValue(itemID)
    local info = MATERIALS[itemID]
    if not info then return nil end
    if Atr_GetAuctionPrice then
        local price = Atr_GetAuctionPrice(info[1])
        if price and price > 0 then return price end
    end
    return nil
end

local function disenchantValue(itemType, level, quality)
    if quality ~= 2 or (itemType ~= "Armor" and itemType ~= "Weapon") then return nil end
    local outputs = tier(math.max(1, math.floor(level or 1)))
    local total, complete = 0, true
    for _, output in ipairs(outputs) do
        local price = materialValue(output[3])
        if price then total = total + price * output[1] / 100 * output[2]
        else complete = false end
    end
    if complete then return math.floor(total + 0.5) end
    return nil
end

local function sortResults()
    table.sort(results, function(a, b)
        if a.profit == nil and b.profit ~= nil then return false end
        if a.profit ~= nil and b.profit == nil then return true end
        if a.profit ~= b.profit then return a.profit > b.profit end
        if a.value == nil and b.value ~= nil then return false end
        if a.value ~= nil and b.value == nil then return true end
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
end

local function updateRows()
    if not shown then return end
    sortResults()
    FauxScrollFrame_Update(DecentDisenchantScroll, #results, ROW_COUNT, ROW_HEIGHT)
    local offset = FauxScrollFrame_GetOffset(DecentDisenchantScroll)
    for i = 1, ROW_COUNT do
        local row = RESULT_ROWS[i]
        local item = results[offset + i]
        if item then
            row.item = item
            row.icon:SetTexture(item.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.name:SetText(item.link or item.name)
            row.price:SetText(money(item.cost))
            row.value:SetText(item.value and money(item.value) or "Need mat prices")
            local profit = item.profit
            if profit then
                row.profit:SetText((profit >= 0 and "|cff40ff40+" or "|cffff4040") .. money(profit) .. "|r")
            else
                row.profit:SetText("|cffaaaaaaUnknown|r")
            end
            row:Show()
        else
            row.item = nil
            row:Hide()
        end
    end
    DecentDisenchantCount:SetText(string.format("%d auctions on this page  |  %d search matches", #results, resultCount))
end

local function addAuction(itemIndex)
    local name, texture, count, quality, _, level, _, _, buyout, _, _, _, _, _, itemID = GetAuctionItemInfo("list", itemIndex)
    if not name or quality ~= 2 then return end
    local itemLink = GetAuctionItemLink("list", itemIndex)
    local itemName, _, itemQuality, itemLevel, _, itemType = GetItemInfo(itemLink or itemID or name)
    if not itemName or itemQuality ~= 2 or (itemType ~= "Armor" and itemType ~= "Weapon") then return end

    local outputs = tier(math.max(1, math.floor(itemLevel or level or 1)))
    local accepted = filterTier == "all"
    for _, output in ipairs(outputs) do
        local outputTier = MATERIALS[output[3]] and MATERIALS[output[3]][2]
        if (filterTier == "dream" and outputTier == "dream")
            or (filterTier == "illusion" and outputTier == "illusion") then
            accepted = true
        end
    end
    if not accepted then return end

    count = math.max(1, count or 1)
    local cost = buyout and buyout > 0 and math.floor(buyout / count) or nil
    local value = disenchantValue(itemType, itemLevel or level, itemQuality)
    local key = tostring(itemIndex) .. ":" .. tostring(itemLink or itemName)
    local current = { key = key, name = itemName, link = itemLink, texture = texture, cost = cost, value = value,
        level = itemLevel or level, profit = value and cost and (value - cost) or nil, itemIndex = itemIndex }
    results[#results + 1] = current
end

local function scanCurrentPage()
    if not shown then return end
    local total, grandTotal = GetNumAuctionItems("list")
    totalByClass[searchClass] = grandTotal or total or 0
    for index = 1, total do addAuction(index) end
    if currentPage == 0 and searchPhase == 1 then
        totalByClass[2] = grandTotal or total or 0
        searchClass = 1
        searchPhase = 2
        queryPending = true
        if CanSendAuctionQuery() then
            QueryAuctionItems(queryText, nil, nil, nil, searchClass, 0, 0, nil, nil)
            DecentDisenchantStatus:SetText("Searching weapons...")
        end
        updateRows()
        return
    end
    if pagingPhase == 1 then
        pagingPhase = 2
        searchClass = 1
        queryPending = true
        if CanSendAuctionQuery() then
            QueryAuctionItems(queryText, nil, nil, nil, searchClass, 0, currentPage, nil, nil)
        end
        updateRows()
        return
    end
    pagingPhase = 0
    searchesComplete = true
    resultCount = (totalByClass[1] or 0) + (totalByClass[2] or 0)
    totalPages = math.max(math.ceil((totalByClass[1] or 0) / 50), math.ceil((totalByClass[2] or 0) / 50))
    updateRows()
end

local function setTab()
    if not AuctionFrame or not AuctionFrameTab1 or not AuctionFrame.numTabs then return end
    if TAB_INDEX then return end
    TAB_INDEX = AuctionFrame.numTabs + 1
    local tab = CreateFrame("Button", "AuctionFrameTab" .. TAB_INDEX, AuctionFrame, "AuctionTabTemplate")
    tab:SetID(TAB_INDEX)
    tab:SetText("Disenchant")
    if AuctionFrameTab1:GetNormalFontObject() then
        tab:SetNormalFontObject(AuctionFrameTab1:GetNormalFontObject())
    end
    tab:SetPoint("LEFT", _G["AuctionFrameTab" .. (TAB_INDEX - 1)], "RIGHT", -8, 0)
    tab:SetScript("OnClick", function(self)
        PanelTemplates_SetTab(AuctionFrame, self:GetID())
        shown = true
        AuctionFrameBrowse:Hide()
        AuctionFrameAuctions:Hide()
        if AuctionFrameBid then AuctionFrameBid:Hide() end
        DecentDisenchantPanel:Show()
        queryPending = false
        updateRows()
    end)
    PanelTemplates_SetNumTabs(AuctionFrame, TAB_INDEX)
    PanelTemplates_EnableTab(AuctionFrame, TAB_INDEX)
    tab:Show()
end

local function tryInitialize()
    if not AuctionFrame or not AuctionFrameTab1 then
        initWait = 0
        eventFrame:SetScript("OnUpdate", function(self)
            initWait = initWait + 1
            if AuctionFrame and AuctionFrameTab1 then
                self:SetScript("OnUpdate", nil)
                if not DecentDisenchantPanel then createUI() end
                setTab()
            elseif initWait > 10 then
                self:SetScript("OnUpdate", nil)
            end
        end)
        return
    end
    eventFrame:SetScript("OnUpdate", nil)
    if not DecentDisenchantPanel then createUI() end
    setTab()
end

local function search()
    if not CanSendAuctionQuery() then
        DecentDisenchantStatus:SetText("Auction House is busy. Try again in a moment.")
        return
    end
    queryText = DecentDisenchantSearch:GetText() or ""
    results = {}
    currentPage = 0
    resultCount = 0
    searchPhase = 1
    searchClass = 2
    totalByClass = {}
    searchesComplete = false
    queryPending = true
    DecentDisenchantStatus:SetText("Searching armor...")
    QueryAuctionItems(queryText, nil, nil, nil, searchClass, 0, currentPage, nil, nil)
end

createUI = function()
    local panel = CreateFrame("Frame", "DecentDisenchantPanel", AuctionFrame)
    panel:SetAllPoints(AuctionFrameBrowse)
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -22)
    title:SetText("DecentDisenchant")

    local searchBox = CreateFrame("EditBox", "DecentDisenchantSearch", panel, "InputBoxTemplate")
    searchBox:SetSize(240, 24)
    searchBox:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus(); search() end)

    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(90, 22)
    button:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    button:SetText("Search")
    button:SetScript("OnClick", search)

    local tierLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tierLabel:SetPoint("LEFT", button, "RIGHT", 18, 0)
    tierLabel:SetText("Disenchant tier:")
    local tierBox = CreateFrame("Frame", "DecentDisenchantTier", panel, "UIDropDownMenuTemplate")
    tierBox:SetPoint("LEFT", tierLabel, "RIGHT", -10, -2)
    UIDropDownMenu_SetWidth(tierBox, 205)
    UIDropDownMenu_Initialize(tierBox, function(self, level)
        local options = { { "All tiers", "all" }, { "Dream Dust / Nether Essence", "dream" }, { "Illusion Dust / Eternal Essence", "illusion" } }
        for _, option in ipairs(options) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = option[1]
            info.checked = filterTier == option[2]
            info.func = function()
                filterTier = option[2]
                UIDropDownMenu_SetSelectedName(tierBox, option[1])
                local previous = results
                results = {}
                for _, item in ipairs(previous) do
                    local outputs = tier(math.max(1, math.floor(item.level or 1)))
                    local accepted = filterTier == "all"
                    for _, output in ipairs(outputs) do
                        local outputTier = MATERIALS[output[3]] and MATERIALS[output[3]][2]
                        if (filterTier == "dream" and outputTier == "dream")
                            or (filterTier == "illusion" and outputTier == "illusion") then
                            accepted = true
                        end
                    end
                    if accepted then results[#results + 1] = item end
                end
                updateRows()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    UIDropDownMenu_SetSelectedName(tierBox, "All tiers")

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -6)
    hint:SetText("Search green armor and weapons. Use the tier filter to narrow expected materials.")

    local status = panel:CreateFontString("DecentDisenchantStatus", "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -8)
    status:SetText("Search the Auction House to begin.")

    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -14)
    header:SetSize(690, 20)
    local function headerText(text, x)
        local fs = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("LEFT", header, "LEFT", x, 0)
        fs:SetText(text)
    end
    headerText("Item", 4)
    headerText("AH each", 320)
    headerText("Expected DE", 410)
    headerText("Profit", 545)

    local scroll = CreateFrame("ScrollFrame", "DecentDisenchantScroll", panel, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
    scroll:SetSize(690, ROW_COUNT * ROW_HEIGHT)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, updateRows)
    end)

    for i = 1, ROW_COUNT do
        local row = CreateFrame("Button", nil, panel)
        RESULT_ROWS[i] = row
        row:SetSize(690, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -((i - 1) * ROW_HEIGHT))
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.name:SetWidth(280)
        row.name:SetJustifyH("LEFT")
        row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.price:SetPoint("LEFT", row, "LEFT", 320, 0)
        row.price:SetWidth(82)
        row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.value:SetPoint("LEFT", row, "LEFT", 410, 0)
        row.value:SetWidth(120)
        row.profit = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.profit:SetPoint("LEFT", row, "LEFT", 545, 0)
        row.profit:SetWidth(120)
        row:SetScript("OnEnter", function(self)
            if self.item and self.item.link then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.item.link)
                GameTooltip:AddLine("Expected disenchant value uses average green-item yields and cached material prices.", 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            if self.item and self.item.itemIndex then
                AuctionFrameBrowse:Show()
                if BrowseAuctionItems then BrowseAuctionItems(self.item.itemIndex) end
            end
        end)
        row:Hide()
    end

    local count = panel:CreateFontString("DecentDisenchantCount", "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 4, -8)
    count:SetText("0 items")
    local prev = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    prev:SetSize(75, 20)
    prev:SetPoint("LEFT", count, "RIGHT", 15, 0)
    prev:SetText("Previous")
    prev:SetScript("OnClick", function()
        if currentPage > 0 and CanSendAuctionQuery() then
            currentPage = currentPage - 1
            searchPhase = 1
            searchClass = 2
            pagingPhase = 1
            searchesComplete = false
            results = {}
            queryPending = true
            QueryAuctionItems(queryText, nil, nil, nil, searchClass, 0, currentPage, nil, nil)
        end
    end)
    local nextButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    nextButton:SetSize(75, 20)
    nextButton:SetPoint("LEFT", prev, "RIGHT", 5, 0)
    nextButton:SetText("Next")
    nextButton:SetScript("OnClick", function()
        if currentPage + 1 < totalPages and CanSendAuctionQuery() then
            currentPage = currentPage + 1
            searchPhase = 1
            searchClass = 2
            pagingPhase = 1
            searchesComplete = false
            results = {}
            queryPending = true
            QueryAuctionItems(queryText, nil, nil, nil, searchClass, 0, currentPage, nil, nil)
        end
    end)
    DecentDisenchantSearch = searchBox
    DecentDisenchantTier = tierBox
    DecentDisenchantStatus = status
end

eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and string.lower(tostring(arg1)) == "blizzard_auctionui" then
        tryInitialize()
    elseif event == "AUCTION_HOUSE_SHOW" then
        tryInitialize()
    elseif event == "AUCTION_ITEM_LIST_UPDATE" then
        if queryPending then
            queryPending = false
            scanCurrentPage()
            if searchesComplete then
                DecentDisenchantStatus:SetText("Auction listings loaded.")
            end
        elseif shown then
            scanCurrentPage()
        end
    end
end)

