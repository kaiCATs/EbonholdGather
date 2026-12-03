local EHG = EbonholdGather

EHG.version = "0.2.8"
EHG.filter = "all"
EHG.zoneFilter = nil
EHG.currentTab = "nodes"
EHG.mapPins = {}
EHG.miniPins = {}
EHG.route = nil
EHG.selectedResourceID = nil

local ADDON_NAME = "EbonholdGather"
local ICON_ROOT = "Interface\\AddOns\\EbonholdGather\\Artwork\\"
local SKIN_ICON_FALLBACK = "Interface\\Icons\\INV_Misc_LeatherScrap_03"
local MINIMAP_RING_COLOR = { 0.10, 0.78, 0.91, 1 }
local minimapNodeCache = {}
local minimapCacheMapKey
local minimapCacheUntil = 0
local pendingGather
local eventFrame

local function now()
    if GetTime then return GetTime() end
    return 0
end

function EHG.GetTexturePath(resource)
    if not resource then return nil end
    if resource.type == "skin" then
        local iconData = resource.itemID and EHG.Resources[resource.itemID]
        if iconData and iconData.icon and iconData.icon ~= SKIN_ICON_FALLBACK then return iconData.icon end
        if resource.icon and resource.icon ~= SKIN_ICON_FALLBACK then return resource.icon end
        if resource.itemID and GetItemInfo then
            local _, _, _, _, _, _, _, _, _, icon = GetItemInfo(resource.itemID)
            if icon then
                resource.icon = icon
                return icon
            end
        end
        return SKIN_ICON_FALLBACK
    end
    if resource.icon then return resource.icon end
    local folder = resource.type == "herb" and "Herb\\" or "Mine\\"
    return ICON_ROOT .. folder .. resource.texture
end

function EHG.MapLabel(mapKey)
    if not mapKey or mapKey == "" then return "Unknown zone" end
    if EHG.MapLabels[mapKey] then return EHG.MapLabels[mapKey] end
    local spaced = mapKey:gsub("([a-z])([A-Z])", "%1 %2")
    spaced = spaced:gsub("(%a)(%d)", "%1 %2")
    return spaced
end

function EHG.GetCurrentMapKey()
    if GetMapInfo then return GetMapInfo() end
    return nil
end

local function capturePosition()
    if not GetPlayerMapPosition then return nil end

    local mapWasShown = WorldMapFrame and WorldMapFrame:IsShown()
    local oldContinent, oldZone
    if GetCurrentMapContinent and GetCurrentMapZone then
        oldContinent, oldZone = GetCurrentMapContinent(), GetCurrentMapZone()
    end

    if SetMapToCurrentZone then SetMapToCurrentZone() end
    local x, y = GetPlayerMapPosition("player")
    local mapKey = GetMapInfo and GetMapInfo() or nil
    local continent = GetCurrentMapContinent and GetCurrentMapContinent() or nil
    local zoneIndex = GetCurrentMapZone and GetCurrentMapZone() or nil
    local zoneName = GetRealZoneText and GetRealZoneText() or GetZoneText and GetZoneText() or mapKey

    -- Do not leave the world map on a different zone if it was already open.
    if mapWasShown and oldContinent and oldZone and (oldContinent ~= continent or oldZone ~= zoneIndex) and SetMapZoom then
        SetMapZoom(oldContinent, oldZone)
    end

    if not x or not y or (x == 0 and y == 0) or not mapKey or mapKey == "" then return nil end
    return {
        x = x,
        y = y,
        mapKey = mapKey,
        zoneName = zoneName,
        continent = continent,
        zoneIndex = zoneIndex,
        time = now(),
    }
end

function EHG.Initialize()
    EbonholdGatherDB = EbonholdGatherDB or {}
    EbonholdGatherDB.realms = EbonholdGatherDB.realms or {}
    local realm = GetRealmName and GetRealmName() or "Unknown realm"
    EbonholdGatherDB.realms[realm] = EbonholdGatherDB.realms[realm] or {}
    EHG.db = EbonholdGatherDB.realms[realm]
    EHG.db.nodes = EHG.db.nodes or {}
    EHG.db.options = EHG.db.options or { showHerbs = true, showOre = true, showSkinning = true, showMinimap = true }
    EHG.db.options.showHerbs = EHG.db.options.showHerbs ~= false
    EHG.db.options.showOre = EHG.db.options.showOre ~= false
    EHG.db.options.showSkinning = EHG.db.options.showSkinning ~= false
    EHG.db.options.showMinimap = EHG.db.options.showMinimap ~= false

    if EHG.CreateUI then EHG.CreateUI() end
    if EHG.CreateMinimapButton then EHG.CreateMinimapButton() end
    EHG.RefreshMaps()
end

local function closeEnough(a, b)
    if a.mapKey ~= b.mapKey or a.itemID ~= b.itemID then return false end
    local size = EHG.ZoneSizes[a.mapKey]
    if size then
        local dx = (a.x - b.x) * size[1]
        local dy = (a.y - b.y) * size[2]
        return dx * dx + dy * dy <= 18 * 18
    end
    local dx, dy = a.x - b.x, a.y - b.y
    return dx * dx + dy * dy <= 0.000004
end

EHG.SameNode = closeEnough

function EHG.SaveGather(itemID, position)
    if not EHG.db or not position then return false end
    local resource = EHG.Resources[itemID]
    if not resource then return false end

    local entry = {
        itemID = itemID,
        name = resource.name,
        type = resource.type,
        texture = resource.texture,
        icon = resource.type == "skin" and EHG.GetTexturePath(resource) or nil,
        mapKey = position.mapKey,
        zoneName = position.zoneName,
        x = position.x,
        y = position.y,
        continent = position.continent,
        zoneIndex = position.zoneIndex,
        firstSeen = time and time() or 0,
        lastSeen = time and time() or 0,
        count = 1,
    }

    for _, saved in ipairs(EHG.db.nodes) do
        if closeEnough(entry, saved) then
            saved.count = (saved.count or 1) + 1
            saved.lastSeen = entry.lastSeen
            saved.zoneName = entry.zoneName or saved.zoneName
            saved.icon = entry.icon or saved.icon
            EHG.RefreshMaps()
            if EHG.RefreshUI then EHG.RefreshUI() end
            return true, saved
        end
    end

    EHG.db.nodes[#EHG.db.nodes + 1] = entry
    EHG.RefreshMaps()
    if EHG.RefreshUI then EHG.RefreshUI() end
    return true, entry
end

local function beginGather(unit, spell)
    if unit ~= "player" then return end
    local herbSpell = GetSpellInfo and GetSpellInfo(2366)
    local mineSpell = GetSpellInfo and GetSpellInfo(2575)
    local skinSpell = GetSpellInfo and GetSpellInfo(8613)
    local skinProfessionSpell = GetSpellInfo and GetSpellInfo(50305)
    local kind
    if spell == herbSpell or spell == "Herb Gathering" then
        kind = "herb"
    elseif spell == mineSpell or spell == "Mining" then
        kind = "ore"
    elseif spell == skinSpell or spell == skinProfessionSpell or spell == "Skinning" then
        kind = "skin"
    end
    if not kind then
        pendingGather = nil
        return
    end

    pendingGather = {
        kind = kind,
        position = capturePosition(),
        started = now(),
        captured = {},
    }
end

local function finishGather(unit)
    if unit ~= "player" or not pendingGather then return end
    -- A stop event is sent on success. Keep a short window for the loot message.
    pendingGather.stopped = now()
end

local function failGather(unit)
    if unit == "player" then pendingGather = nil end
end

local function itemIDFromMessage(message)
    if type(message) ~= "string" then return nil end
    local id = message:match("|Hitem:(%d+):") or message:match("|Hitem:(%d+)|h")
    return id and tonumber(id) or nil
end

local function receiveLoot(message)
    if not pendingGather then return end
    if now() - (pendingGather.started or now()) > 12 then
        pendingGather = nil
        return
    end

    local itemID = itemIDFromMessage(message)
    local resource = itemID and EHG.Resources[itemID]
    if not resource or resource.type ~= pendingGather.kind then return end
    pendingGather.captured = pendingGather.captured or {}
    if pendingGather.captured[itemID] then return end

    local pos = pendingGather.position or capturePosition()
    if EHG.SaveGather(itemID, pos) then
        pendingGather.captured[itemID] = true
    end
end

local function setWorldMapToEntry(entry)
    if not entry then return end
    -- Opening the map can reset its zone; select the saved zone after OnShow.
    if WorldMapFrame then WorldMapFrame:Show() end
    if entry.continent and entry.zoneIndex and entry.zoneIndex > 0 and SetMapZoom then
        SetMapZoom(entry.continent, entry.zoneIndex)
    else
        SetMapToCurrentZone()
    end
    EHG.RefreshMaps()
end
EHG.OpenEntryOnMap = setWorldMapToEntry

local function mapMatches(entry, mapKey)
    if not entry or entry.mapKey ~= mapKey then return false end
    if EHG.selectedResourceID and entry.itemID ~= EHG.selectedResourceID then return false end
    if EHG.filter == "herb" and entry.type ~= "herb" then return false end
    if EHG.filter == "ore" and entry.type ~= "ore" then return false end
    if EHG.filter == "skin" and entry.type ~= "skin" then return false end
    if EHG.db.options.showHerbs == false and entry.type == "herb" then return false end
    if EHG.db.options.showOre == false and entry.type == "ore" then return false end
    if EHG.db.options.showSkinning == false and entry.type == "skin" then return false end
    return true
end

local function hidePins(list)
    for _, pin in ipairs(list) do pin:Hide() end
end

local function createMapPin(parent, list, index)
    local pin = list[index]
    if pin then return pin end
    -- Minimap themes skin Buttons as addon launchers and add their own rings.
    local isMinimap = parent == Minimap
    pin = CreateFrame(isMinimap and "Frame" or "Button", nil, parent)
    if isMinimap then pin:EnableMouse(true) end
    local size = isMinimap and 12 or 14
    pin:SetWidth(size)
    pin:SetHeight(size)
    pin.texture = pin:CreateTexture(nil, "ARTWORK")
    pin.texture:SetAllPoints(pin)
    if parent == Minimap then
        pin.texture:SetTexture(ICON_ROOT .. "MinimapRing.tga")
        pin.texture:SetVertexColor(unpack(MINIMAP_RING_COLOR))
    end
    pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.label:SetPoint("TOPLEFT", pin, "TOPRIGHT", 0, 1)
    pin.label:SetTextColor(1, 1, 1, 1)
    pin:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.entry and self.entry.name or "Gathered resource")
        if self.entry then
            GameTooltip:AddLine(EHG.MapLabel(self.entry.mapKey), 0.85, 0.85, 0.85)
            GameTooltip:AddLine(string.format("%.1f, %.1f  |  gathered %d time(s)", self.entry.x * 100, self.entry.y * 100, self.entry.count or 1), 0.75, 0.85, 1)
        end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    list[index] = pin
    return pin
end

function EHG.RefreshWorldMap()
    if not EHG.db or not WorldMapButton then return end
    hidePins(EHG.mapPins)
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end

    local mapKey = GetMapInfo and GetMapInfo()
    if not mapKey then return end
    local width, height = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
    if not width or width <= 0 or not height or height <= 0 then return end

    local index = 0
    for _, entry in ipairs(EHG.db.nodes) do
        if mapMatches(entry, mapKey) then
            index = index + 1
            local pin = createMapPin(WorldMapButton, EHG.mapPins, index)
            pin.entry = entry
            pin.texture:SetTexture(EHG.GetTexturePath(entry))
            pin.label:SetText(EHG.route and EHG.route.mapKey == mapKey and EHG.route.order[entry] and tostring(EHG.route.order[entry]) or "")
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", WorldMapButton, "TOPLEFT", entry.x * width, -entry.y * height)
            pin:Show()
        end
    end
end

local function minimapRadius()
    local zoom = Minimap:GetZoom()
    local indoor = GetCVar("minimapZoom") ~= tostring(zoom)
    local scale = indoor and { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 }
        or { [0] = 466.6667, [1] = 400, [2] = 333.3333, [3] = 266.6667, [4] = 200, [5] = 133.3333 }
    return (scale[zoom] or 466.6667) / 2
end

function EHG.RefreshMinimap()
    if not EHG.db or not Minimap or not Minimap:IsShown() or (WorldMapFrame and WorldMapFrame:IsShown()) then
        hidePins(EHG.miniPins)
        return
    end

    local mapKey = GetMapInfo and GetMapInfo()
    local size = mapKey and EHG.ZoneSizes[mapKey]
    local playerX, playerY
    if GetPlayerMapPosition then playerX, playerY = GetPlayerMapPosition("player") end
    if not size or not playerX or not playerY or (playerX == 0 and playerY == 0) then
        hidePins(EHG.miniPins)
        return
    end

    -- Cache the filtered zone list; only project nearby pins on each frame.
    local currentTime = now()
    if minimapCacheMapKey ~= mapKey or currentTime >= minimapCacheUntil then
        minimapNodeCache = {}
        minimapCacheMapKey = mapKey
        minimapCacheUntil = currentTime + 0.5
        for _, entry in ipairs(EHG.db.nodes) do
            if mapMatches(entry, mapKey) then
                minimapNodeCache[#minimapNodeCache + 1] = entry
            end
        end
    end

    local radius = minimapRadius()
    local facing = 0
    local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
    if rotate and GetPlayerFacing then facing = GetPlayerFacing() or 0 end
    local sinFacing, cosFacing = math.sin(facing), math.cos(facing)
    local miniWidth, miniHeight = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
    local index = 0

    for _, entry in ipairs(minimapNodeCache) do
        if entry.mapKey == mapKey and mapMatches(entry, mapKey) then
            local dx = (entry.x - playerX) * size[1]
            local dy = (entry.y - playerY) * size[2]
            if rotate then
                local oldX, oldY = dx, dy
                dx = oldX * cosFacing - oldY * sinFacing
                dy = oldX * sinFacing + oldY * cosFacing
            end
            local distSquared = dx * dx + dy * dy
            if distSquared <= radius * radius then
                index = index + 1
                local pin = createMapPin(Minimap, EHG.miniPins, index)
                pin.entry = entry
                pin.label:SetText("")
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", Minimap, "CENTER", dx / radius * miniWidth, -dy / radius * miniHeight)
                pin:Show()
            end
        end
    end

    for i = index + 1, #EHG.miniPins do EHG.miniPins[i]:Hide() end
end

function EHG.RefreshMaps()
    minimapCacheUntil = 0
    if EHG.RefreshWorldMap then EHG.RefreshWorldMap() end
    if EHG.RefreshMinimap then EHG.RefreshMinimap() end
end

function EHG.GetRouteMapKey()
    if not EHG.db or not EHG.selectedResourceID then return nil end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return nil end
    local mapKey = GetMapInfo and GetMapInfo()
    if not mapKey or (EHG.zoneFilter and EHG.zoneFilter ~= mapKey) then return nil end
    for _, entry in ipairs(EHG.db.nodes) do
        if mapMatches(entry, mapKey) then return mapKey end
    end
    return nil
end

function EHG.BuildRoute(mapKey)
    local selectedMapKey = EHG.GetRouteMapKey()
    if not selectedMapKey or (mapKey and mapKey ~= selectedMapKey) then return end
    mapKey = selectedMapKey
    local remaining = {}
    for _, entry in ipairs(EHG.db.nodes) do
        if entry.mapKey == mapKey and mapMatches(entry, mapKey) then remaining[#remaining + 1] = entry end
    end
    if #remaining == 0 then
        EHG.route = nil
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff80d8ffEbonhold Gather:|r No learned nodes for this map yet.") end
        EHG.RefreshMaps()
        if EHG.RefreshUI then EHG.RefreshUI() end
        return
    end

    local order, sorted = {}, {}
    local currentX, currentY = remaining[1].x, remaining[1].y
    local playerPosition = capturePosition()
    if playerPosition and playerPosition.mapKey == mapKey then
        currentX, currentY = playerPosition.x, playerPosition.y
    end
    local size = EHG.ZoneSizes[mapKey] or { 1, 1 }
    while #remaining > 0 do
        local bestIndex, bestDistance
        for i, entry in ipairs(remaining) do
            local dx, dy = (entry.x - currentX) * size[1], (entry.y - currentY) * size[2]
            local distance = dx * dx + dy * dy
            if not bestDistance or distance < bestDistance then bestIndex, bestDistance = i, distance end
        end
        local nextEntry = table.remove(remaining, bestIndex)
        sorted[#sorted + 1] = nextEntry
        order[nextEntry] = #sorted
        currentX, currentY = nextEntry.x, nextEntry.y
    end
    EHG.route = { mapKey = mapKey, order = order, nodes = sorted }
    if EHG.RefreshMaps then EHG.RefreshMaps() end
    if EHG.RefreshUI then EHG.RefreshUI() end
end

local function handleEvent(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName == ADDON_NAME then
            EHG.Initialize()
            eventFrame:RegisterEvent("UNIT_SPELLCAST_SENT")
            eventFrame:RegisterEvent("UNIT_SPELLCAST_STOP")
            eventFrame:RegisterEvent("UNIT_SPELLCAST_FAILED")
            eventFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
            eventFrame:RegisterEvent("CHAT_MSG_LOOT")
            eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
            eventFrame:RegisterEvent("WORLD_MAP_UPDATE")
            eventFrame:RegisterEvent("ZONE_CHANGED")
            eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
            eventFrame:RegisterEvent("MINIMAP_ZONE_CHANGED")
            eventFrame:RegisterEvent("MINIMAP_UPDATE_ZOOM")
            eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
            -- Follow the player every rendered frame, without half-second jumps.
            eventFrame:SetScript("OnUpdate", function()
                EHG.RefreshMinimap()
            end)
            if WorldMapFrame and WorldMapFrame.HookScript then
                WorldMapFrame:HookScript("OnShow", EHG.RefreshWorldMap)
                WorldMapFrame:HookScript("OnHide", function()
                    if SetMapToCurrentZone then SetMapToCurrentZone() end
                    EHG.RefreshMaps()
                end)
            end
        end
    elseif event == "SKILL_LINES_CHANGED" then
        if EHG.currentTab ~= "nodes" and EHG.RefreshUI then EHG.RefreshUI() end
    elseif event == "UNIT_SPELLCAST_SENT" then
        beginGather(...)
    elseif event == "UNIT_SPELLCAST_STOP" then
        finishGather(...)
    elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        failGather(...)
    elseif event == "CHAT_MSG_LOOT" then
        receiveLoot(...)
    elseif event == "WORLD_MAP_UPDATE" then
        EHG.RefreshWorldMap()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" or event == "MINIMAP_ZONE_CHANGED" then
        if EHG.CreateMinimapButton then EHG.CreateMinimapButton() end
        if (not WorldMapFrame or not WorldMapFrame:IsShown()) and SetMapToCurrentZone then SetMapToCurrentZone() end
        EHG.RefreshMaps()
    elseif event == "MINIMAP_UPDATE_ZOOM" then
        EHG.RefreshMaps()
    end
end

eventFrame = CreateFrame("Frame", "EbonholdGatherEventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", handleEvent)

SLASH_EBONHOLDGATHER1 = "/ehg"
SLASH_EBONHOLDGATHER2 = "/ebonholdgather"
SlashCmdList["EBONHOLDGATHER"] = function(message)
    message = (message or ""):lower()
    if message == "map" then
        if WorldMapFrame then WorldMapFrame:Show() end
        SetMapToCurrentZone()
        EHG.RefreshMaps()
    end
    if EHG.ToggleUI then EHG.ToggleUI() end
end
