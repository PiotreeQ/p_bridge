if (Config.Inventory == 'auto' and not checkResource('one_inventory')) or (Config.Inventory ~= 'auto' and Config.Inventory ~= 'one_inventory') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Inventory] Loaded: one_inventory')
end

Bridge.Inventory = {}

Bridge.Inventory.openInventory = function(invType, data)
    if invType == 'stash' then
        if type(data) ~= 'table' then data = { id = data } end
        -- opens the shared 'stash:<id>' inventory the server exports use, with
        -- the bigger of the caller's and the registered size
        local stashId, slots, maxWeight, label = Bridge.Utils.resolveStash(data)
        exports['one_inventory']:OpenInventory('stash', {
            id = stashId,
            label = label,
            slots = slots,
            maxWeight = maxWeight,
        })
        return
    end
    -- shops open by name, players by server id (callers pass ox's { type = shop } / { id = player })
    if type(data) == 'table' then
        if invType == 'shop' then
            data = data.type or data.id
        elseif invType == 'player' then
            data = tonumber(data.id or data.owner)
        end
    end
    exports['one_inventory']:OpenInventory(invType, data)
end

-- every key of filter must equal the same key in metadata
local function metaMatches(metadata, filter)
    if type(metadata) ~= 'table' then return next(filter) == nil end
    for k, v in pairs(filter) do
        local m = metadata[k]
        if type(v) == 'table' then
            if type(m) ~= 'table' or not lib.table.matches(m, v) then return false end
        elseif m ~= v then
            return false
        end
    end
    return true
end

-- one_inventory has no client GetItemCount export, so the items are counted here
-- (metadata like ox: a table is a partial match, a plain value is metadata.type)
Bridge.Inventory.getItemCount = function(itemName, metadata)
    local filter = metadata or nil
    if filter and type(filter) ~= 'table' then filter = { type = filter } end

    local count = 0
    for _, item in pairs(exports['one_inventory']:GetInventoryItems() or {}) do
        if item and item.name == itemName and (not filter or metaMatches(item.metadata, filter)) then
            count = count + (tonumber(item.count) or 0)
        end
    end
    return count
end

local itemWarned = false

-- one_inventory's own export first, then the ox_inventory one it provides
local function findItem(itemName)
    local ok, item = pcall(function() return exports['one_inventory']:GetItemDefinition(itemName) end)
    if ok and type(item) == 'table' then return item end
    local okOx, oxItem = pcall(function() return exports['ox_inventory']:Items(itemName) end)
    if okOx and type(oxItem) == 'table' then return oxItem end
    if not ok and not okOx and not itemWarned then
        itemWarned = true
        lib.print.warn(('[Inventory] one_inventory: could not read item definitions (%s) - one_inventory GetItemDefinition: %s | ox_inventory Items: %s'):format(
            tostring(itemName), tostring(item), tostring(oxItem)))
    end
end

Bridge.Inventory.getItemData = function(itemName)
    local info = findItem(itemName)
    if not info then
        return
    end

    local image = info.image or ('%s.png'):format(itemName)
    if not image:find('^https?://') then
        if not image:find('%.') then
            image = ('%s.png'):format(image)
        end
        image = ('https://cfx-nui-one_inventory/web/images/%s'):format(image)
    end

    return {name = itemName, label = info.label, description = info.description, image = image}
end

Bridge.Inventory.getPlayerItems = function()
    return exports['one_inventory']:GetInventoryItems()
end

---@return weapon: table|nil [currently equipped weapon { name, label, metadata, slot, ... } or nil]
Bridge.Inventory.getCurrentWeapon = function()
    return exports['one_inventory']:GetEquippedWeapon()
end

---@param state: boolean [true to force-holster/disarm the equipped weapon]
Bridge.Inventory.disarm = function(state)
    exports['one_inventory']:DisarmPlayer()
end
