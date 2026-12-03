local EHG = EbonholdGather

-- Plain data only: imports are never executed as Lua.
EHG.ShareMaxBytes = 2000000
local MAX_NODES = 25000

local function realmName()
    return GetRealmName and GetRealmName() or "Unknown realm"
end

local function hex(text)
    return (text:gsub(".", function(c) return string.format("%02X", string.byte(c)) end))
end

local function checksum(text)
    local a, b = 1, 0
    for i = 1, #text do
        a = (a + string.byte(text, i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%08X", b * 65536 + a)
end

function EHG.ExportNodes()
    local rows = {}
    for _, node in ipairs(EHG.db.nodes) do
        rows[#rows + 1] = string.format("%d,%s,%d,%d,%d,%d", node.itemID, node.mapKey,
            node.continent or 0, node.zoneIndex or 0,
            math.floor(node.x * 1000000 + 0.5), math.floor(node.y * 1000000 + 0.5))
    end
    if #rows == 0 then return nil, "There are no locations to export." end
    if #rows > MAX_NODES then return nil, "Too many locations for one export (limit: 25,000)." end
    table.sort(rows)
    local body = hex(realmName()) .. "|" .. #rows .. "|" .. table.concat(rows, ";")
    local result = "EHG1|" .. checksum(body) .. "|" .. body
    if #result > EHG.ShareMaxBytes then return nil, "The export is too large." end
    return result, #rows
end

function EHG.ImportNodes(text)
    if type(text) ~= "string" or #text > EHG.ShareMaxBytes then
        return nil, "The import is too large."
    end
    text = text:gsub("%s", "")
    local sum, realm, countText, data = text:match("^EHG1|(%x+)|(%x+)|(%d+)|(.+)$")
    if not sum then return nil, "Invalid data. Paste the complete EbonholdGather export." end
    local body = realm .. "|" .. countText .. "|" .. data
    if checksum(body) ~= sum then return nil, "Incomplete or damaged data. Copy the export again." end
    if realm ~= hex(realmName()) then return nil, "These locations belong to a different realm." end
    local expected = tonumber(countText)
    if not expected or expected < 1 or expected > MAX_NODES then return nil, "Invalid location count." end

    -- Validate the entire payload before touching saved data.
    local incoming = {}
    for row in (data .. ";"):gmatch("(.-);") do
        local id, map, continent, zone, x, y = row:match("^(%d+),([%w_]+),(%d+),(%d+),(%d+),(%d+)$")
        id, continent, zone, x, y = tonumber(id), tonumber(continent), tonumber(zone), tonumber(x), tonumber(y)
        local resource = id and EHG.Resources[id]
        if not resource or not map or #map > 80 or not continent or continent > 5
            or not zone or zone > 200 or not x or x > 1000000 or not y or y > 1000000
            or (x == 0 and y == 0) then
            return nil, "Invalid location data. Nothing was imported."
        end
        incoming[#incoming + 1] = {
            itemID = id, name = resource.name, type = resource.type,
            texture = resource.texture, icon = resource.icon,
            mapKey = map, zoneName = EHG.MapLabel(map), continent = continent, zoneIndex = zone,
            x = x / 1000000, y = y / 1000000, count = 0,
            firstSeen = 0, lastSeen = 0, imported = true,
        }
        if #incoming > expected then return nil, "Invalid location count. Nothing was imported." end
    end
    if #incoming ~= expected then return nil, "Invalid location count. Nothing was imported." end

    -- Spatial buckets keep large imports from comparing every point to every other point.
    local buckets = {}
    local function cell(node)
        local size = EHG.ZoneSizes[node.mapKey]
        local sx, sy = 0.002, 0.002
        if size then sx, sy = 18 / size[1], 18 / size[2] end
        return node.mapKey .. ":" .. node.itemID .. ":", math.floor(node.x / sx), math.floor(node.y / sy)
    end
    local function index(node)
        local prefix, x, y = cell(node)
        local key = prefix .. x .. ":" .. y
        buckets[key] = buckets[key] or {}
        table.insert(buckets[key], node)
    end
    for _, node in ipairs(EHG.db.nodes) do index(node) end
    local added, duplicates = 0, 0
    for _, node in ipairs(incoming) do
        local prefix, x, y = cell(node)
        local found = false
        for dx = -1, 1 do
            for dy = -1, 1 do
                for _, saved in ipairs(buckets[prefix .. (x + dx) .. ":" .. (y + dy)] or {}) do
                    if EHG.SameNode(node, saved) then found = true; break end
                end
            end
        end
        if found then
            duplicates = duplicates + 1
        else
            EHG.db.nodes[#EHG.db.nodes + 1] = node
            index(node)
            added = added + 1
        end
    end
    EHG.RefreshMaps()
    if EHG.RefreshUI then EHG.RefreshUI() end
    return added, duplicates
end
