local EHG = EbonholdGather

local THEME = {
    background = { 0.012, 0.050, 0.080, 0.98 },
    panel = { 0.020, 0.080, 0.120, 0.84 },
    panelAlt = { 0.028, 0.105, 0.150, 0.76 },
    border = { 0.12, 0.39, 0.52, 0.95 },
    borderSoft = { 0.08, 0.28, 0.38, 0.75 },
    cyan = { 0.10, 0.78, 0.91, 1 },
    text = { 0.91, 0.96, 1, 1 },
    muted = { 0.63, 0.77, 0.85, 1 },
}

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local BACKGROUND_TEXTURE = "Interface\\AddOns\\EbonholdGather\\Artwork\\BackdropDetail.tga"

local function setBackdrop(frame, color, borderColor)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = WHITE_TEXTURE,
        edgeFile = WHITE_TEXTURE,
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(unpack(color or THEME.panel))
    frame:SetBackdropBorderColor(unpack(borderColor or THEME.borderSoft))
end

local function makeButton(parent, label, x, y, width, height, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetWidth(width)
    button:SetHeight(height)
    setBackdrop(button, THEME.panel, THEME.border)
    button.label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.label:SetText(label)
    button.label:SetTextColor(unpack(THEME.text))
    button.isSelected = false
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture(WHITE_TEXTURE)
    highlight:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.16)
    highlight:SetAllPoints(button)
    button:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 1)
    end)
    button:SetScript("OnLeave", function(self)
        local border = self.isSelected and THEME.cyan or THEME.border
        self:SetBackdropBorderColor(unpack(border))
    end)
    button:SetScript("OnClick", onClick)
    return button
end

function EHG.ShowShareDialog(mode)
    local dialog = EHG.shareDialog
    if not dialog then
        dialog = CreateFrame("Frame", "EbonholdGatherShareDialog", EHG.frame)
        EHG.shareDialog = dialog
        dialog:SetWidth(390)
        dialog:SetHeight(350)
        dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        dialog:SetFrameStrata("DIALOG")
        dialog:SetFrameLevel(EHG.frame:GetFrameLevel() + 50)
        dialog:SetClampedToScreen(true)
        dialog:EnableMouse(true)
        dialog:SetMovable(true)
        dialog:RegisterForDrag("LeftButton")
        dialog:SetScript("OnDragStart", function(self) self:StartMoving() end)
        dialog:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        setBackdrop(dialog, THEME.background, THEME.border)
        local function label(y, height, font)
            local text = dialog:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
            text:SetPoint("TOPLEFT", dialog, "TOPLEFT", 16, y)
            text:SetWidth(358)
            text:SetHeight(height)
            text:SetJustifyH("LEFT")
            text:SetTextColor(unpack(THEME.text))
            return text
        end
        dialog.title = label(-16, 24, "GameFontNormalLarge")
        dialog.help = label(-48, 48)
        local panel = CreateFrame("Frame", nil, dialog)
        panel:SetPoint("TOPLEFT", dialog, "TOPLEFT", 16, -102)
        panel:SetWidth(358)
        panel:SetHeight(158)
        setBackdrop(panel, THEME.panel, THEME.borderSoft)
        local scroll = CreateFrame("ScrollFrame", nil, panel)
        scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 7, -7)
        scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -7, 7)
        scroll:EnableMouseWheel(true)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetWidth(344)
        edit:SetHeight(144)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject("GameFontHighlightSmall")
        edit:SetMaxLetters(EHG.ShareMaxBytes + 1)
        scroll:SetScrollChild(edit)
        dialog.edit, dialog.scroll = edit, scroll
        local function moveScroll(value)
            scroll:SetVerticalScroll(math.max(0, math.min(value, math.max(0, edit:GetHeight() - scroll:GetHeight()))))
        end
        scroll:SetScript("OnMouseWheel", function(self, delta)
            moveScroll((self:GetVerticalScroll() or 0) - delta * 36)
        end)
        edit:SetScript("OnTextChanged", function(self)
            scroll:UpdateScrollChildRect()
            if dialog.mode == "import" then dialog.status:SetText("") end
        end)
        edit:SetScript("OnCursorChanged", function(self, x, y, width, height)
            local top = scroll:GetVerticalScroll() or 0
            if -y < top then moveScroll(-y)
            elseif -y + height > top + scroll:GetHeight() then moveScroll(-y + height - scroll:GetHeight()) end
        end)
        edit:SetScript("OnEscapePressed", function() dialog:Hide() end)
        dialog.status = label(-268, 38)
        dialog.importButton = makeButton(dialog, "Import", 16, -312, 90, 24, function()
            local added, duplicates = EHG.ImportNodes(edit:GetText())
            if added == nil then
                dialog.status:SetText(duplicates)
            else
                dialog.status:SetText(string.format("Added: %d. Already known: %d.", added, duplicates))
            end
        end)
        makeButton(dialog, "Close", 284, -312, 90, 24, function() dialog:Hide() end)
        dialog:SetScript("OnHide", function() edit:ClearFocus() end)
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, "EbonholdGatherShareDialog")
    end
    dialog.mode = mode
    dialog.status:SetText("")
    if mode == "export" then
        dialog.title:SetText("Export Locations")
        dialog.help:SetText("All saved locations on this realm. Press Ctrl+A, Ctrl+C and send the text to another player.")
        dialog.importButton:Hide()
        local data, count = EHG.ExportNodes()
        dialog.edit:SetText(data or "")
        dialog.status:SetText(data and string.format("%d location(s). Personal gather counts are not shared.", count) or count)
    else
        dialog.title:SetText("Import Locations")
        dialog.help:SetText("Paste an EbonholdGather export (Ctrl+V), then press Import. Existing points and personal counts are kept.")
        dialog.importButton:Show()
        dialog.edit:SetText("")
    end
    dialog:Show()
    dialog.edit:SetFocus()
    dialog.edit:HighlightText()
    dialog.scroll:SetVerticalScroll(0)
end

local function makeTabButton(parent, label, x, y, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetWidth(width)
    button:SetHeight(28)
    button.text = button:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    button.text:SetPoint("CENTER", button, "CENTER", 0, 1)
    button.text:SetText(label)
    button.text:SetTextColor(unpack(THEME.muted))
    button.underline = button:CreateTexture(nil, "ARTWORK")
    button.underline:SetTexture(WHITE_TEXTURE)
    button.underline:SetVertexColor(unpack(THEME.cyan))
    button.underline:SetHeight(2)
    button.underline:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 8, 1)
    button.underline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -8, 1)
    button.underline:Hide()
    button:SetScript("OnClick", onClick)
    return button
end

local function updateTabAppearance(frame, activeTab)
    local tabs = {
        nodes = frame.tabNodes,
        herbalism = frame.tabHerbalism,
        mining = frame.tabMining,
        skinning = frame.tabSkinning,
    }
    for name, button in pairs(tabs) do
        local selected = name == activeTab
        if selected then
            button.underline:Show()
            button.text:SetTextColor(unpack(THEME.text))
        else
            button.underline:Hide()
            button.text:SetTextColor(unpack(THEME.muted))
        end
    end
end

local function makeLabel(parent, text, x, y, width, height, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetWidth(width)
    if height then label:SetHeight(height) end
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    label:SetText(text or "")
    return label
end

local function setupScroll(frame)
    local scroll = CreateFrame("ScrollFrame", "EbonholdGatherMainFrameScroll", frame)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -170)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -32, 43)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetWidth(342)
    child:SetHeight(1)
    scroll:SetScrollChild(child)

    local scrollBar = CreateFrame("Slider", "EbonholdGatherMainFrameScrollBar", frame)
    scrollBar:SetOrientation("VERTICAL")
    scrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 0)
    scrollBar:SetWidth(10)
    scrollBar:SetMinMaxValues(0, 0)
    scrollBar:SetValue(0)
    scrollBar:SetValueStep(30)
    scrollBar:SetHitRectInsets(-5, -5, 0, 0)
    setBackdrop(scrollBar, THEME.panel, THEME.borderSoft)
    scrollBar:SetThumbTexture(WHITE_TEXTURE)
    local thumb = scrollBar:GetThumbTexture()
    thumb:SetWidth(8)
    thumb:SetHeight(38)
    thumb:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.70)
    scrollBar:Hide()

    local syncing = false
    scrollBar:SetScript("OnValueChanged", function(self, value)
        if syncing then return end
        syncing = true
        scroll:SetVerticalScroll(value)
        syncing = false
    end)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        if syncing then return end
        syncing = true
        scrollBar:SetValue(offset)
        syncing = false
    end)
    scroll:SetScript("OnScrollRangeChanged", function(self, _, range)
        range = math.max(0, range or 0)
        scrollBar:SetMinMaxValues(0, range)
        if range > 0 then scrollBar:Show() else scrollBar:Hide() end
        scrollBar:SetValue(math.min(scrollBar:GetValue() or 0, range))
    end)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = scrollBar:GetValue() or 0
        local step = IsShiftKeyDown and IsShiftKeyDown() and 90 or 45
        local minimum, maximum = scrollBar:GetMinMaxValues()
        local nextValue = current + (delta > 0 and -step or step)
        scrollBar:SetValue(math.max(minimum, math.min(nextValue, maximum)))
    end)
    frame.scroll, frame.scrollChild = scroll, child
    frame.scrollBar = scrollBar
end

local function clearRows(child)
    child.rowPools = child.rowPools or { nodes = {}, guide = {}, resources = {} }
    for _, pool in pairs(child.rowPools) do
        for _, row in ipairs(pool) do row:Hide() end
    end
    if child.guideIntro then child.guideIntro:Hide() end
    if child.emptyLabel then child.emptyLabel:Hide() end
    if child.detailTitle then child.detailTitle:Hide() end
    child.rows = {}
end

local function newRow(child, index, y, height, poolName)
    child.rowPools = child.rowPools or { nodes = {}, guide = {}, resources = {} }
    local pool = child.rowPools[poolName]
    local row = pool[index]
    if not row then
        row = CreateFrame("Button", nil, child)
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetTexture(WHITE_TEXTURE)
        row.background:SetAllPoints(row)
        row.separator = row:CreateTexture(nil, "BORDER")
        row.separator:SetTexture(WHITE_TEXTURE)
        row.separator:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 0)
        row.separator:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 0)
        row.separator:SetHeight(1)
        row.separator:SetVertexColor(THEME.borderSoft[1], THEME.borderSoft[2], THEME.borderSoft[3], 0.9)
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetTexture(WHITE_TEXTURE)
        highlight:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.11)
        highlight:SetAllPoints(row)
        row.highlight = highlight
        pool[index] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
    row:SetWidth(child:GetWidth() or 348)
    row:SetHeight(height)
    local color = index % 2 == 0 and THEME.panelAlt or THEME.panel
    row.background:SetVertexColor(unpack(color))
    row:Show()
    child.rows[#child.rows + 1] = row
    return row
end

local function setScrollContent(frame, height)
    frame.scrollChild:SetHeight(math.max(1, height))
    local range = math.max(0, frame.scrollChild:GetHeight() - frame.scroll:GetHeight())
    frame.scrollBar:SetMinMaxValues(0, range)
    if range > 0 then frame.scrollBar:Show() else frame.scrollBar:Hide() end
    frame.scrollBar:SetValue(0)
    frame.scroll:SetVerticalScroll(0)
end

local function setFilter(frame, filter)
    EHG.filter = filter
    EHG.selectedResourceID = nil
    EHG.route = nil
    local buttons = {
        { frame.btnAll, "all" },
        { frame.btnHerbs, "herb" },
        { frame.btnOre, "ore" },
        { frame.btnSkins, "skin" },
    }
    for _, entry in ipairs(buttons) do
        local button, selected = entry[1], entry[2] == filter
        if button then
            button.isSelected = selected
            local color = selected and THEME.panelAlt or THEME.panel
            local border = selected and THEME.cyan or THEME.border
            button:SetBackdropColor(unpack(color))
            button:SetBackdropBorderColor(unpack(border))
            button.label:SetTextColor(unpack(selected and THEME.cyan or THEME.text))
        end
    end
    if frame.typeDropdown then
        local labels = { all = "All Types", herb = "Herbs", ore = "Ore", skin = "Skins" }
        frame.typeDropdown:SetValue(filter, labels[filter] or "All Types")
    end
    EHG.RefreshUI()
    EHG.RefreshMaps()
end

local function resourceForName(name)
    if not name then return nil end
    for _, resource in pairs(EHG.Resources) do
        if resource.name == name then return resource end
    end
end

local function makeDropdown(parent, prefix, x, width, optionsProvider, onSelect, initialKey, initialLabel)
    local button = CreateFrame("Button", nil, parent)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -94)
    button:SetWidth(width)
    button:SetHeight(28)
    setBackdrop(button, THEME.panel, THEME.border)
    button.valueText = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    button.valueText:SetPoint("LEFT", button, "LEFT", 9, 0)
    button.valueText:SetWidth(width - 28)
    button.valueText:SetJustifyH("LEFT")
    button.valueText:SetTextColor(unpack(THEME.text))
    button.arrow = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    button.arrow:SetPoint("RIGHT", button, "RIGHT", -8, 0)
    button.arrow:SetText("v")
    button.arrow:SetTextColor(unpack(THEME.cyan))
    button.optionsProvider = optionsProvider
    button.onSelect = onSelect
    button.prefix = prefix or ""
    function button:SetValue(key, label)
        self.selectedKey = key
        self.valueText:SetText(self.prefix ~= "" and (self.prefix .. ": " .. (label or "")) or (label or ""))
    end
    button:SetValue(initialKey, initialLabel)

    button:SetScript("OnClick", function(self)
        if self.popup and self.popup:IsShown() then
            self.popup:Hide()
            if parent.activeDropdown == self then parent.activeDropdown = nil end
            return
        end
        if parent.activeDropdown and parent.activeDropdown.popup then parent.activeDropdown.popup:Hide() end
        parent.activeDropdown = self

        local popup = self.popup
        if not popup then
            popup = CreateFrame("Frame", nil, parent)
            popup:SetFrameStrata("DIALOG")
            popup:SetFrameLevel(parent:GetFrameLevel() + 30)
            setBackdrop(popup, THEME.panel, THEME.border)
            popup.scroll = CreateFrame("ScrollFrame", nil, popup)
            popup.scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 5, -5)
            popup.scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -5, 5)
            popup.scroll:EnableMouseWheel(true)
            popup.child = CreateFrame("Frame", nil, popup.scroll)
            popup.child:SetWidth((self.popupWidth or width) - 10)
            popup.child:SetHeight(1)
            popup.scroll:SetScrollChild(popup.child)
            popup.entries = {}
            popup.scroll:SetScript("OnMouseWheel", function(scroll, delta)
                local maxScroll = math.max(0, popup.child:GetHeight() - scroll:GetHeight())
                local nextValue = (scroll:GetVerticalScroll() or 0) + (delta > 0 and -36 or 36)
                scroll:SetVerticalScroll(math.max(0, math.min(nextValue, maxScroll)))
            end)
            self.popup = popup
        end
        popup:ClearAllPoints()
        popup:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        local popupWidth = self.popupWidth or width
        popup:SetWidth(popupWidth)
        popup.child:SetWidth(popupWidth - 10)
        if self.popupWidth then
            popup:ClearAllPoints()
            popup:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2)
        end

        local options = self.optionsProvider and self.optionsProvider() or {}
        local visibleRows = math.min(#options, 8)
        popup:SetHeight(math.max(1, visibleRows) * 24 + 10)
        popup.scroll:SetVerticalScroll(0)
        popup.child:SetHeight(math.max(1, #options * 24))
        for index, option in ipairs(options) do
            local entry = popup.entries[index]
            if not entry then
                entry = CreateFrame("Button", nil, popup.child)
                entry:SetHeight(24)
                entry.text = entry:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                entry.text:SetPoint("LEFT", entry, "LEFT", 7, 0)
                entry.text:SetJustifyH("LEFT")
                entry.text:SetTextColor(unpack(THEME.text))
                local highlight = entry:CreateTexture(nil, "HIGHLIGHT")
                highlight:SetTexture(WHITE_TEXTURE)
                highlight:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.14)
                highlight:SetAllPoints(entry)
                entry:SetScript("OnClick", function(selfEntry)
                    local owner = selfEntry.owner
                    owner:SetValue(selfEntry.optionKey, selfEntry.optionLabel)
                    owner.popup:Hide()
                    parent.activeDropdown = nil
                    owner.onSelect(selfEntry.optionKey, selfEntry.optionLabel)
                end)
                popup.entries[index] = entry
            end
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT", popup.child, "TOPLEFT", 0, -((index - 1) * 24))
            entry:SetWidth(popupWidth - 10)
            entry.optionKey = option.key
            entry.optionLabel = option.label
            entry.owner = self
            entry.text:SetText(option.label)
            entry:Show()
        end
        for index = #options + 1, #popup.entries do popup.entries[index]:Hide() end
        popup:Show()
    end)
    return button
end

local function getZoneOptions()
    local options = { { key = nil, label = "All Zones" } }
    local zones = {}
    for _, entry in ipairs((EHG.db and EHG.db.nodes) or {}) do
        if entry.mapKey and entry.mapKey ~= "" then zones[entry.mapKey] = EHG.MapLabel(entry.mapKey) end
    end
    local keys = {}
    for mapKey in pairs(zones) do keys[#keys + 1] = mapKey end
    table.sort(keys, function(a, b) return zones[a] < zones[b] end)
    for _, mapKey in ipairs(keys) do options[#options + 1] = { key = mapKey, label = zones[mapKey] } end
    return options
end

local function setCountText(fontString, count)
    local value = math.max(0, math.floor(tonumber(count) or 0))
    local fullText = tostring(value)
    fontString:SetText(fullText)

    local availableWidth = fontString:GetWidth() or 0
    if availableWidth <= 0 or fontString:GetStringWidth() <= availableWidth then return end

    local compactText
    if value >= 10000 then
        compactText = tostring(math.floor(value / 1000 + 0.5)) .. "k"
    elseif value >= 1000 then
        local tenths = math.floor(value / 100)
        local whole = math.floor(tenths / 10)
        local decimal = tenths % 10
        compactText = tostring(whole) .. (decimal > 0 and ("." .. tostring(decimal)) or "") .. "k"
    else
        compactText = fullText
    end
    fontString:SetText(compactText)
end

local function displayNodes(frame)
    local child = frame.scrollChild
    clearRows(child)

    local search = frame.search and frame.search:GetText() or ""
    search = (search or ""):lower()
    local function matchesSearch(entry)
        if EHG.zoneFilter and entry.mapKey ~= EHG.zoneFilter then return false end
        if search == "" then return true end
        local name = (entry.name or ""):lower()
        local zone = EHG.MapLabel(entry.mapKey):lower()
        local coords = string.format("%.1f %.1f", entry.x * 100, entry.y * 100)
        return name:find(search, 1, true) or zone:find(search, 1, true) or coords:find(search, 1, true)
    end
    local function showEmpty(message, y)
        if not child.emptyLabel then
            child.emptyLabel = makeLabel(child, message, 12, y, (child:GetWidth() or 348) - 24, 50, "GameFontHighlight")
            child.emptyLabel:SetTextColor(unpack(THEME.muted))
        else
            child.emptyLabel:ClearAllPoints()
            child.emptyLabel:SetPoint("TOPLEFT", child, "TOPLEFT", 12, y)
            child.emptyLabel:SetText(message)
        end
        child.emptyLabel:Show()
    end

    local y
    if EHG.selectedResourceID then
        frame.btnBack:Show()
        frame.refreshButton:Hide()
        frame.btnAll:Hide(); frame.btnHerbs:Hide(); frame.btnOre:Hide(); frame.btnSkins:Hide()
        local resource = EHG.Resources[EHG.selectedResourceID]
        if not resource then
            EHG.selectedResourceID = nil
            return displayNodes(frame)
        end

        if not child.detailTitle then
            child.detailTitle = makeLabel(child, "", 12, -8, (child:GetWidth() or 348) - 24, 26, "GameFontNormal")
            child.detailTitle:SetTextColor(unpack(THEME.text))
        end
        child.detailTitle:SetText(resource.name .. " — gathered locations")
        child.detailTitle:Show()

        local locations, zoneSet, gatherTotal = {}, {}, 0
        for _, entry in ipairs(EHG.db.nodes) do
            if entry.itemID == EHG.selectedResourceID and (EHG.filter == "all" or entry.type == EHG.filter) and matchesSearch(entry) then
                locations[#locations + 1] = entry
                zoneSet[entry.mapKey] = true
                gatherTotal = gatherTotal + (entry.count or 1)
            end
        end
        table.sort(locations, function(a, b)
            local aRoute = EHG.route and EHG.route.order[a]
            local bRoute = EHG.route and EHG.route.order[b]
            if aRoute and bRoute then return aRoute < bRoute end
            if aRoute then return true end
            if bRoute then return false end
            local az, bz = EHG.MapLabel(a.mapKey), EHG.MapLabel(b.mapKey)
            if az ~= bz then return az < bz end
            if a.y ~= b.y then return a.y < b.y end
            return a.x < b.x
        end)

        y = -40
        for index, entry in ipairs(locations) do
            local row = newRow(child, index, y, 54, "nodes")
            row.entry = entry
            if not row.icon then
                row.iconBorder = CreateFrame("Frame", nil, row)
                row.iconBorder:SetWidth(28)
                row.iconBorder:SetHeight(28)
                setBackdrop(row.iconBorder, { 0.025, 0.070, 0.100, 1 }, THEME.border)
                row.icon = row.iconBorder:CreateTexture(nil, "ARTWORK")
                row.icon:SetPoint("TOPLEFT", row.iconBorder, "TOPLEFT", 2, -2)
                row.icon:SetPoint("BOTTOMRIGHT", row.iconBorder, "BOTTOMRIGHT", -2, 2)
                row.title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
                row.title:SetPoint("LEFT", row, "LEFT", 48, 0)
                row.title:SetWidth((row:GetWidth() or 348) - 100)
                row.title:SetHeight(18)
                row.title:SetJustifyH("LEFT")
                row.title:SetTextColor(unpack(THEME.text))
                row.sub = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 48, -27)
                row.sub:SetWidth((row:GetWidth() or 348) - 60)
                row.sub:SetJustifyH("LEFT")
                row.sub:SetTextColor(unpack(THEME.muted))
            end
            row.title:ClearAllPoints()
            row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 48, -6)
            row.iconBorder:ClearAllPoints()
            row.iconBorder:SetPoint("LEFT", row, "LEFT", 8, 0)
            row.icon:SetTexture(EHG.GetTexturePath(resource))
            row.title:SetText(EHG.MapLabel(entry.mapKey))
            local prefix = EHG.route and EHG.route.order[entry] and ("Route " .. EHG.route.order[entry] .. "  |  ") or ""
            row.sub:SetText(prefix .. string.format("%.1f, %.1f  |  gathered %d time(s)", entry.x * 100, entry.y * 100, entry.count or 1))
            row:SetScript("OnClick", function(self) EHG.OpenEntryOnMap(self.entry) end)
            y = y - 58
        end

        if #locations == 0 then
            showEmpty("No locations match this search yet.", -45)
            y = -100
        end
        local zoneCount = 0
        for _ in pairs(zoneSet) do zoneCount = zoneCount + 1 end
        frame.status:SetText(string.format("%d location(s) in %d zone(s) | %d successful gather(s).", #locations, zoneCount, gatherTotal))
    else
        frame.btnBack:Hide()
        frame.refreshButton:Show()
        frame.btnAll:Hide(); frame.btnHerbs:Hide(); frame.btnOre:Hide(); frame.btnSkins:Hide()

        local groups = {}
        for _, entry in ipairs(EHG.db.nodes) do
            if (EHG.filter == "all" or entry.type == EHG.filter) and matchesSearch(entry) then
                local group = groups[entry.itemID]
                if not group then
                    group = { itemID = entry.itemID, name = entry.name, locations = 0, gathers = 0, zones = {} }
                    groups[entry.itemID] = group
                end
                group.locations = group.locations + 1
                group.gathers = group.gathers + (entry.count or 1)
                group.zones[entry.mapKey] = true
            end
        end
        local resources = {}
        for _, group in pairs(groups) do resources[#resources + 1] = group end
        table.sort(resources, function(a, b) return a.name < b.name end)

        local totalLocations = 0
        y = -8
        for index, group in ipairs(resources) do
            totalLocations = totalLocations + group.locations
            local row = newRow(child, index, y, 42, "resources")
            row.group = group
            if not row.iconBorder then
                row.iconBorder = CreateFrame("Frame", nil, row)
                row.iconBorder:SetWidth(28)
                row.iconBorder:SetHeight(28)
                setBackdrop(row.iconBorder, { 0.025, 0.070, 0.100, 1 }, THEME.border)
                row.icon = row.iconBorder:CreateTexture(nil, "ARTWORK")
                row.icon:SetPoint("TOPLEFT", row.iconBorder, "TOPLEFT", 2, -2)
                row.icon:SetPoint("BOTTOMRIGHT", row.iconBorder, "BOTTOMRIGHT", -2, 2)
                row.title = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
                row.title:SetPoint("LEFT", row, "LEFT", 48, 0)
                row.title:SetWidth((row:GetWidth() or 348) - 100)
                row.title:SetHeight(18)
                row.title:SetJustifyH("LEFT")
                row.title:SetTextColor(unpack(THEME.text))
                row.count = row:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
                row.count:SetPoint("RIGHT", row, "RIGHT", -10, 0)
                row.count:SetWidth(38)
                row.count:SetJustifyH("RIGHT")
                row.count:SetTextColor(unpack(THEME.text))
            end
            row.iconBorder:ClearAllPoints()
            row.iconBorder:SetPoint("LEFT", row, "LEFT", 8, 0)
            row.icon:SetTexture(EHG.GetTexturePath(EHG.Resources[group.itemID]))
            row.title:SetText(group.name)
            setCountText(row.count, group.gathers)
            row:SetScript("OnClick", function(self)
                EHG.selectedResourceID = self.group.itemID
                EHG.route = nil
                EHG.RefreshUI()
                EHG.RefreshMaps()
            end)
            y = y - 44
        end

        if #resources == 0 then
            showEmpty("No learned resources yet. Gather a herb or ore node successfully and it will appear here.", -15)
            y = -70
        end
        if EHG.route then
            frame.status:SetText(string.format("Total Nodes: %d  |  Route: %d in %s", totalLocations, #EHG.route.nodes, EHG.MapLabel(EHG.route.mapKey)))
        else
            frame.status:SetText(string.format("Total Nodes: %d", totalLocations))
        end
    end

    setScrollContent(frame, -y + 4)
end

local PROFESSION_SPELLS = { Herbalism = 2366, Mining = 2575, Skinning = 8613 }

local function professionSkill(profession)
    if not GetNumSkillLines or not GetSkillLineInfo then return nil end
    local localizedName = GetSpellInfo and GetSpellInfo(PROFESSION_SPELLS[profession])
    for index = 1, GetNumSkillLines() do
        local name, isHeader, _, rank = GetSkillLineInfo(index)
        if not isHeader and (name == localizedName or name == profession) then
            -- Use the learned rank, without temporary or equipment bonuses.
            return rank
        end
    end
    return nil
end

local function stageMatchesSkill(stage, skill, isLast)
    if not skill then return false end
    local low, high = stage.range:match("^(%d+)%-(%d+)$")
    low, high = tonumber(low), tonumber(high)
    -- A shared boundary belongs to the next stage; 450 stays in the final stage.
    return low and high and skill >= low and (skill < high or (isLast and skill == high))
end

local function guideStage(guide, skill)
    for index, stage in ipairs(guide) do
        if stageMatchesSkill(stage, skill, index == #guide) then return index end
    end
    return nil
end

local function displayGuide(frame, guide, profession, focusCurrent)
    local oldScroll = frame.scrollBar:GetValue() or 0
    local skill = professionSkill(profession)
    local activeStage = guideStage(guide, skill)
    local stageChanged = frame.guideProfession ~= profession or frame.guideStage ~= activeStage
    frame.guideProfession, frame.guideStage = profession, activeStage
    local child = frame.scrollChild
    clearRows(child)
    local introText = profession == "Skinning"
        and "Skinning 1-450. Keep a Skinning Knife. Train at 50/125/200/275/350. Required skill is usually mob level x 5. Hover icons for names."
        or "Suggested 1-450 path; skill ranges are approximate. Hover icons for names; notes show where nodes grow."
    if not frame.guideIntro then
        frame.guideIntro = makeLabel(frame, introText, 18, -86, 354, 68, "GameFontHighlight")
        frame.guideIntro:SetWordWrap(true)
        frame.guideIntro:SetJustifyH("LEFT")
        frame.guideIntro:SetTextColor(1, 1, 1, 1)
    else
        frame.guideIntro:SetText(introText)
    end
    frame.guideIntro:Show()
    local y = -8

    for index, stage in ipairs(guide) do
        local row = newRow(child, index, y, 138, "guide")
        if not row.range then
            row.range = row:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
            row.range:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -8)
            row.range:SetWidth(82)
            row.gather = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            row.gather:SetPoint("TOPLEFT", row, "TOPLEFT", 96, -8)
            row.gather:SetWidth((row:GetWidth() or 348) - 106)
            row.gather:SetHeight(34)
            row.gather:SetJustifyH("LEFT")
            row.gather:SetJustifyV("TOP")
            row.gather:SetWordWrap(true)
            row.gather:SetTextColor(unpack(THEME.text))
            row.zones = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            row.zones:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -72)
            row.zones:SetWidth((row:GetWidth() or 348) - 24)
            row.zones:SetHeight(24)
            row.zones:SetJustifyH("LEFT")
            row.zones:SetWordWrap(true)
            row.zones:SetTextColor(unpack(THEME.muted))
            row.sources = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            row.sources:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -98)
            row.sources:SetWidth((row:GetWidth() or 348) - 24)
            row.sources:SetHeight(38)
            row.sources:SetJustifyH("LEFT")
            row.sources:SetJustifyV("TOP")
            row.sources:SetWordWrap(true)
            row.sources:SetTextColor(unpack(THEME.muted))
        end
        row.range:SetText(stage.range)
        if stageMatchesSkill(stage, skill, index == #guide) then
            row.range:SetTextColor(unpack(THEME.cyan))
            row.background:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.16)
        else
            row.range:SetTextColor(unpack(THEME.text))
        end
        row.gather:SetText(stage.gather)
        row.zones:SetText("Zones: " .. stage.zones)

        row.resourceIcons = row.resourceIcons or {}
        local iconIndex = 0
        for _, itemID in ipairs(stage.itemIDs or {}) do
            local resource = EHG.Resources[itemID] or (EHG.GuideResources and EHG.GuideResources[itemID])
            if resource then
                iconIndex = iconIndex + 1
                local iconButton = row.resourceIcons[iconIndex]
                if not iconButton then
                    iconButton = CreateFrame("Button", nil, row)
                    iconButton:SetWidth(25)
                    iconButton:SetHeight(25)
                    iconButton.icon = iconButton:CreateTexture(nil, "ARTWORK")
                    iconButton.icon:SetPoint("TOPLEFT", iconButton, "TOPLEFT", 1, -1)
                    iconButton.icon:SetPoint("BOTTOMRIGHT", iconButton, "BOTTOMRIGHT", -1, 1)
                    iconButton:SetScript("OnEnter", function(self)
                        if not GameTooltip then return end
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(self.resourceName, 1, 1, 1)
                        GameTooltip:AddLine(self.resourceProfession, THEME.muted[1], THEME.muted[2], THEME.muted[3])
                        GameTooltip:Show()
                    end)
                    iconButton:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
                    row.resourceIcons[iconIndex] = iconButton
                end
                iconButton:ClearAllPoints()
                iconButton:SetPoint("TOPLEFT", row, "TOPLEFT", 12 + (iconIndex - 1) * 30, -43)
                iconButton.icon:SetTexture(EHG.GetTexturePath(resource))
                iconButton.resourceName = resource.name
                iconButton.resourceProfession = profession
                iconButton:Show()
            end
        end
        for extra = iconIndex + 1, #row.resourceIcons do
            row.resourceIcons[extra]:Hide()
        end
        row.sources:SetText((profession == "Skinning" and "Skinned from: " or "Spawn/terrain: ") .. (stage.sources or "See the listed zones."))
        y = y - 142
    end

    setScrollContent(frame, -y + 4)
    local _, maximum = frame.scrollBar:GetMinMaxValues()
    local offset = oldScroll
    if focusCurrent or stageChanged then
        offset = activeStage and ((activeStage - 1) * 142) or 0
    end
    frame.scrollBar:SetValue(math.max(0, math.min(offset, maximum)))
    frame.status:SetText(profession .. " guide | Wrath 3.3.5 | Faction-neutral zones")
end

local function setTab(tab)
    if not EHG.frame then return end
    EHG.currentTab = tab
    EHG.route = nil
    EHG.selectedResourceID = nil
    updateTabAppearance(EHG.frame, tab)
    local frame = EHG.frame
    if frame.activeDropdown and frame.activeDropdown.popup then frame.activeDropdown.popup:Hide() end
    frame.activeDropdown = nil
    if tab == "herbalism" or tab == "mining" or tab == "skinning" then
        frame.search:Hide()
        frame.searchPlaceholder:Hide()
        frame.zoneDropdown:Hide()
        frame.typeDropdown:Hide()
        frame.refreshButton:Hide()
        frame.actionsButton:Hide()
        frame.btnBack:Hide()
        frame.btnAll:Hide(); frame.btnHerbs:Hide(); frame.btnOre:Hide(); frame.btnSkins:Hide()
        frame.btnRoute:Hide(); frame.btnMap:Hide(); frame.btnClear:Hide()
        if tab == "herbalism" then
            displayGuide(frame, EHG.HerbalismGuide, "Herbalism", true)
        elseif tab == "mining" then
            displayGuide(frame, EHG.MiningGuide, "Mining", true)
        else
            displayGuide(frame, EHG.SkinningGuide, "Skinning", true)
        end
    else
        if frame.guideIntro then frame.guideIntro:Hide() end
        frame.zoneDropdown:Show()
        frame.typeDropdown:Show()
        frame.refreshButton:Show()
        frame.actionsButton:Show()
        EHG.frame.search:Show()
        if EHG.frame.search:GetText() == "" and not EHG.frame.search:HasFocus() then
            EHG.frame.searchPlaceholder:Show()
        else
            EHG.frame.searchPlaceholder:Hide()
        end
        frame.btnBack:Hide()
        frame.btnAll:Hide(); frame.btnHerbs:Hide(); frame.btnOre:Hide(); frame.btnSkins:Hide()
        frame.btnRoute:Hide(); frame.btnMap:Hide(); frame.btnClear:Hide()
        displayNodes(frame)
    end
    EHG.RefreshMaps()
end

function EHG.RefreshUI(focusCurrent)
    if not EHG.frame or not EHG.frame:IsShown() then return end
    if EHG.currentTab == "herbalism" then
        displayGuide(EHG.frame, EHG.HerbalismGuide, "Herbalism", focusCurrent)
    elseif EHG.currentTab == "mining" then
        displayGuide(EHG.frame, EHG.MiningGuide, "Mining", focusCurrent)
    elseif EHG.currentTab == "skinning" then
        displayGuide(EHG.frame, EHG.SkinningGuide, "Skinning", focusCurrent)
    else
        displayNodes(EHG.frame)
    end
end

function EHG.ToggleUI()
    if not EHG.frame then return end
    if EHG.frame:IsShown() then EHG.frame:Hide() else EHG.frame:Show(); EHG.RefreshUI(true) end
end

function EHG.CreateMinimapButton()
    if EHG.minimapButton or not Minimap then return end
    local button = CreateFrame("Button", "EbonholdGatherMinimapButton", Minimap)
    button:SetWidth(30)
    button:SetHeight(30)
    button:SetFrameStrata(Minimap:GetFrameStrata())
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    button:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", -6, -6)
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp")

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\AddOns\\EbonholdGather\\Artwork\\Icon.tga")
    icon:SetWidth(18)
    icon:SetHeight(18)
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetAllPoints(button)

    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    button:SetScript("OnClick", function() EHG.ToggleUI() end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Ebonhold Gather")
        GameTooltip:AddLine("Click to open the gathering window", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    EHG.minimapButton = button
end

function EHG.CreateUI()
    if EHG.frame then return end
    local frame = CreateFrame("Frame", "EbonholdGatherMainFrame", UIParent)
    frame:SetWidth(390)
    frame:SetHeight(450)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:SetScript("OnHide", function(self)
        if self.activeDropdown and self.activeDropdown.popup then
            self.activeDropdown.popup:Hide()
        end
        self.activeDropdown = nil
        if EHG.shareDialog then EHG.shareDialog:Hide() end
    end)
    frame:SetClampedToScreen(true)
    setBackdrop(frame, THEME.background, THEME.border)

    local artwork = frame:CreateTexture(nil, "ARTWORK")
    artwork:SetTexture(BACKGROUND_TEXTURE)
    artwork:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    artwork:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    artwork:SetAlpha(0.60)

    local header = frame:CreateTexture(nil, "ARTWORK")
    header:SetTexture(BACKGROUND_TEXTURE)
    header:SetTexCoord(0, 1, 0, 0.28)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    header:SetHeight(47)
    header:SetAlpha(0.78)
    local headerLine = frame:CreateTexture(nil, "BORDER")
    headerLine:SetTexture(WHITE_TEXTURE)
    headerLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -48)
    headerLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -48)
    headerLine:SetHeight(1)
    headerLine:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.62)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -12)
    title:SetText("Ebonhold Gather")
    title:SetFontObject("GameFontNormal")
    title:SetTextColor(unpack(THEME.text))
    local close = CreateFrame("Button", nil, frame)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -11, -10)
    close:SetWidth(22)
    close:SetHeight(22)
    close.text = close:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    close.text:SetPoint("CENTER", close, "CENTER", 0, 0)
    close.text:SetText("x")
    close.text:SetTextColor(unpack(THEME.muted))
    local closeHighlight = close:CreateTexture(nil, "HIGHLIGHT")
    closeHighlight:SetTexture(WHITE_TEXTURE)
    closeHighlight:SetVertexColor(THEME.cyan[1], THEME.cyan[2], THEME.cyan[3], 0.14)
    closeHighlight:SetAllPoints(close)
    close:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(THEME.text)) end)
    close:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(THEME.muted)) end)
    close:SetScript("OnClick", function() frame:Hide() end)

    frame.tabNodes = makeTabButton(frame, "Collected Nodes", 16, -48, 108, function() setTab("nodes") end)
    frame.tabHerbalism = makeTabButton(frame, "Herbalism", 124, -48, 82, function() setTab("herbalism") end)
    frame.tabMining = makeTabButton(frame, "Mining", 206, -48, 75, function() setTab("mining") end)
    frame.tabSkinning = makeTabButton(frame, "Skinning", 281, -48, 93, function() setTab("skinning") end)

    for _, x in ipairs({ 124, 206, 281 }) do
        local separator = frame:CreateTexture(nil, "BORDER")
        separator:SetTexture(WHITE_TEXTURE)
        separator:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -54)
        separator:SetHeight(21)
        separator:SetWidth(1)
        separator:SetVertexColor(THEME.borderSoft[1], THEME.borderSoft[2], THEME.borderSoft[3], 0.85)
    end

    local tabDivider = frame:CreateTexture(nil, "BORDER")
    tabDivider:SetTexture(WHITE_TEXTURE)
    tabDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -78)
    tabDivider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -78)
    tabDivider:SetHeight(1)
    tabDivider:SetVertexColor(THEME.borderSoft[1], THEME.borderSoft[2], THEME.borderSoft[3], 1)

    frame.btnBack = makeButton(frame, "Back", 234, -94, 50, 28, function()
        EHG.selectedResourceID = nil
        EHG.route = nil
        EHG.RefreshUI()
        EHG.RefreshMaps()
    end)
    frame.btnAll = makeButton(frame, "All", 16, -91, 50, 24, function() setFilter(frame, "all") end)
    frame.btnHerbs = makeButton(frame, "Herbs", 70, -91, 60, 24, function() setFilter(frame, "herb") end)
    frame.btnOre = makeButton(frame, "Ore", 134, -91, 52, 24, function() setFilter(frame, "ore") end)
    frame.btnSkins = makeButton(frame, "Skins", 190, -91, 58, 24, function() setFilter(frame, "skin") end)
    frame.btnRoute = makeButton(frame, "Build Route", 254, -91, 90, 24, function()
        EHG.BuildRoute()
    end)
    frame.btnMap = makeButton(frame, "Open Map", 350, -91, 78, 24, function()
        if WorldMapFrame then WorldMapFrame:Show() end
        if SetMapToCurrentZone then SetMapToCurrentZone() end
        EHG.RefreshMaps()
    end)
    frame.btnClear = makeButton(frame, "Clear Route", 434, -91, 70, 24, function() EHG.route = nil; EHG.RefreshUI(); EHG.RefreshMaps() end)

    frame.zoneDropdown = makeDropdown(frame, "Zone", 16, 100, getZoneOptions, function(mapKey)
        EHG.zoneFilter = mapKey
        EHG.RefreshUI()
    end, EHG.zoneFilter, "All Zones")
    frame.typeDropdown = makeDropdown(frame, "Type", 122, 106, function()
        return {
            { key = "all", label = "All Types" },
            { key = "herb", label = "Herbs" },
            { key = "ore", label = "Ore" },
            { key = "skin", label = "Skins" },
        }
    end, function(filter)
        setFilter(frame, filter)
    end, EHG.filter or "all", "All Types")
    frame.refreshButton = makeButton(frame, "Refresh", 234, -94, 50, 28, function()
        EHG.RefreshUI()
        EHG.RefreshMaps()
    end)
    frame.actionsButton = makeDropdown(frame, "", 290, 84, function()
        local options = {}
        if EHG.GetRouteMapKey() then
            options[#options + 1] = { key = "route", label = "Build Route" }
        end
        options[#options + 1] = { key = "map", label = "Open Map" }
        options[#options + 1] = { key = "clear", label = "Clear Route" }
        options[#options + 1] = { key = "export", label = "Export Locations" }
        options[#options + 1] = { key = "import", label = "Import Locations" }
        if EHG.selectedResourceID then
            options[#options + 1] = { key = "back", label = "Back to Resources" }
        end
        return options
    end, function(action)
        frame.actionsButton:SetValue("actions", "Actions")
        if action == "export" or action == "import" then
            EHG.ShowShareDialog(action)
        elseif action == "route" then
            EHG.BuildRoute()
        elseif action == "map" then
            if WorldMapFrame then WorldMapFrame:Show() end
            if SetMapToCurrentZone then SetMapToCurrentZone() end
            EHG.RefreshMaps()
        elseif action == "clear" then
            EHG.route = nil
            EHG.RefreshUI()
            EHG.RefreshMaps()
        elseif action == "back" then
            EHG.selectedResourceID = nil
            EHG.route = nil
            EHG.RefreshUI()
            EHG.RefreshMaps()
        end
    end, "actions", "Actions")
    frame.actionsButton.popupWidth = 160
    frame.search = CreateFrame("EditBox", nil, frame)
    frame.search:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -130)
    frame.search:SetWidth(358)
    frame.search:SetHeight(26)
    setBackdrop(frame.search, THEME.panel, THEME.border)
    frame.search:SetFontObject("GameFontHighlightSmall")
    frame.search:SetTextColor(unpack(THEME.text))
    frame.search:SetTextInsets(31, 8, 0, 0)
    frame.search:SetAutoFocus(false)
    frame.search.icon = frame.search:CreateTexture(nil, "ARTWORK")
    frame.search.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    frame.search.icon:SetWidth(16)
    frame.search.icon:SetHeight(16)
    frame.search.icon:SetPoint("LEFT", frame.search, "LEFT", 8, 0)
    frame.search:SetScript("OnTextChanged", function(self)
        if self:GetText() == "" then frame.searchPlaceholder:Show() else frame.searchPlaceholder:Hide() end
        if EHG.currentTab == "nodes" then displayNodes(frame) end
    end)
    frame.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    frame.search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    frame.search:SetScript("OnEditFocusGained", function() frame.searchPlaceholder:Hide() end)
    frame.search:SetScript("OnEditFocusLost", function(self)
        if self:GetText() == "" then frame.searchPlaceholder:Show() end
    end)
    frame.searchPlaceholder = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    frame.searchPlaceholder:SetPoint("LEFT", frame.search, "LEFT", 31, 0)
    frame.searchPlaceholder:SetText("Search resources, zones, or coordinates")
    frame.searchPlaceholder:SetTextColor(unpack(THEME.muted))
    frame.search:Hide()

    setupScroll(frame)
    local footerLine = frame:CreateTexture(nil, "BORDER")
    footerLine:SetTexture(WHITE_TEXTURE)
    footerLine:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 34)
    footerLine:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 34)
    footerLine:SetHeight(1)
    footerLine:SetVertexColor(THEME.borderSoft[1], THEME.borderSoft[2], THEME.borderSoft[3], 1)
    frame.status = makeLabel(frame, "", 16, -412, 358, 18, "GameFontHighlightSmall")
    frame.status:ClearAllPoints()
    frame.status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 11)
    frame.status:SetWidth(358)
    frame.status:SetHeight(18)
    frame.status:SetJustifyH("CENTER")
    frame.status:SetTextColor(unpack(THEME.muted))
    EHG.frame = frame
    frame:Hide()
    setTab("nodes")
    setFilter(frame, EHG.filter or "all")
end
