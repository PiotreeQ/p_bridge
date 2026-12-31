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

local INV_PREFIXES = { player = true, stash = true, trunk = true, glovebox = true, container = true, drop = true, dumpster = true }

local ITEMS_WAIT = 15000 -- ms, longest wait for the item list after a start (once, shared by all lookups)
local itemsSettled, itemsDeadline = false, nil

-- one_inventory's own export first, then the ox_inventory one it provides
--@return item: table|nil, reason: string|nil [what both exports answered]
local function findItem(itemName)
    local ok, item = pcall(function() return exports['one_inventory']:GetItemDefinition(itemName) end)
    if ok and type(item) == 'table' then return item end
    local okOx, oxItem = pcall(function() return exports['ox_inventory']:Items(itemName) end)
    if okOx and type(oxItem) == 'table' then return oxItem end
    return nil, ('one_inventory GetItemDefinition: %s | ox_inventory Items: %s'):format(
        ok and 'returned ' .. type(item) or tostring(item), okOx and 'returned ' .. type(oxItem) or tostring(oxItem))
end

local function itemsLoaded()
    local ok, items = pcall(function() return exports['ox_inventory']:Items() end)
    return ok and type(items) == 'table' and next(items) ~= nil
end

-- server-side id of a shared stash opened as { id = stashId }
local function stashInv(stashId)
    return ('stash:%s'):format(stashId)
end

-- player ids and one_inventory ids ('trunk:<plate>', ...) stay, a plain stash id gets its 'stash:' prefix
local function toInv(invId)
    if tonumber(invId) then return tonumber(invId) end
    local prefix = tostring(invId):match('^(%a+):')
    return prefix and INV_PREFIXES[prefix] and invId or stashInv(invId)
end

--@param playerId: number [existing player id]
--@return items: table [{name: string, count: number, metadata: table, slot: number}]
Bridge.Inventory.getPlayerItems = function(playerId)
    return exports['one_inventory']:GetInventoryItems(playerId)
end

--@param prefix: string [prefix for the drop, unused in one_inventory]
--@param items: table [name: string, count: number, metadata: table]
--@param coords: vector3 [drop coordinates]
Bridge.Inventory.CustomDrop = function(prefix, items, coords)
    exports['one_inventory']:CreateDrop(coords, InvUtils.dropEntries(items))
end

--@param playerId: number [existing player id]
--@param itemName: string [item name]
--@param itemCount: number [amount of items to add]
--@param itemMetadata: table [item metadata, optional]
--@param itemSlot: number [item slot, optional]
--@return success: boolean
Bridge.Inventory.addItem = function(playerId, itemName, itemCount, itemMetadata, itemSlot)
    return exports['one_inventory']:AddItem(toInv(playerId), itemName, itemCount, itemMetadata, itemSlot) and true or false
end

--@param playerId: number [existing player id]
--@param itemName: string [item name]
--@param itemCount: number [amount of items to remove]
--@param itemMetadata: table [item metadata, optional]
--@param itemSlot: number [item slot, optional]
Bridge.Inventory.removeItem = function(playerId, itemName, itemCount, itemMetadata, itemSlot)
    local ok, result = pcall(function()
        return exports['one_inventory']:RemoveItem(playerId, itemName, itemCount, itemMetadata, itemSlot)
    end)
    return ok and result and true or false
end

--@param playerId: number [existing player id]
--@param itemName: string [item name]
--@param itemMetadata: table [item metadata, optional]
--@return count: number [amount of items in inventory]
Bridge.Inventory.getItemCount = function(playerId, itemName, itemMetadata)
    return exports['one_inventory']:GetItemCount(playerId, itemName, itemMetadata)
end

---@param playerId: number [existing player id]
---@param slot: number [inventory slot]
Bridge.Inventory.getItemSlot = function(playerId, slot)
    return exports['one_inventory']:GetSlot(playerId, slot)
end

---@param shopName: string [unique shop name]
---@param data: table
Bridge.Inventory.createShop = function(shopName, data)
    while GetResourceState('one_inventory') ~= 'started' do
        Citizen.Wait(100)
    end

    Citizen.Wait(100)

    -- ox shop items -> one_inventory: count 0 = infinite stock, a grade is a per-item jobs map
    local items = {}
    for _, item in pairs(data.inventory or {}) do
        local entry = table.clone(item)
        entry.count = item.count or 0
        entry.licenses = item.licenses or item.license
        if item.grade and type(data.groups) == 'table' and not item.jobs then
            entry.jobs = {}
            for job in pairs(data.groups) do
                entry.jobs[job] = type(item.grade) == 'table' and math.min(table.unpack(item.grade)) or item.grade
            end
        end
        items[#items + 1] = entry
    end

    local locations = data.locations
    local single = locations and #locations == 1
    exports['one_inventory']:RegisterShop({
        name = shopName,
        label = data.name or data.label or 'Shop',
        coords = data.coords or (single and locations[1]) or nil,
        locations = not single and locations or nil,
        jobs = data.groups,
        inventory = items
    })
end

---@param itemName: string [item name]
Bridge.Inventory.getItemData = function(itemName)
    local item, reason = findItem(itemName)
    -- right after a start the item list may not be loaded yet: until the first item is found,
    -- a miss waits for the list instead of reporting the item as missing
    while not item and not itemsSettled do
        if itemsLoaded() then
            itemsSettled = true
        else
            itemsDeadline = itemsDeadline or GetGameTimer() + ITEMS_WAIT
            if GetGameTimer() >= itemsDeadline then
                itemsSettled = true
                lib.print.warn(('[Inventory] one_inventory: could not read item definitions (%s) - %s'):format(tostring(itemName), reason))
                return nil
            end
            Citizen.Wait(500)
        end
        item, reason = findItem(itemName)
    end
    if item then itemsSettled = true end
    return item
end

---@param stashId: string [unique stash id]
---@param label: string [stash label]
---@param slots: number [number of slots]
---@param weight: number [max weight]
-- one_inventory has no stash-creation export: 'stash:<name>' inventories are
-- created on first open (OpenInventory 'stash' with id/slots/maxWeight/label) or
-- on the first AddItem (defaults 50 slots / 50 kg). The client opens with the
-- bigger of the caller's and the registered size (guard.lua getStashInfo).
Bridge.Inventory.registerStash = function(stashId, label, slots, weight)
    return
end

--@param stashId: string [stash id]
--@return items: table [{ name, count, metadata, slot }]
Bridge.Inventory.getStashItems = function(stashId)
    local ok, items = pcall(function() return exports['one_inventory']:GetInventoryItems(stashInv(stashId)) end)
    return InvUtils.normalizeList(ok and items or nil)
end

--@return success: boolean
Bridge.Inventory.addItemToStash = function(stashId, itemName, itemCount, itemMetadata)
    local ok, result = pcall(function()
        return exports['one_inventory']:AddItem(stashInv(stashId), itemName, itemCount, itemMetadata)
    end)
    return ok and result and true or false
end

--@return success: boolean
Bridge.Inventory.removeItemFromStash = function(stashId, itemName, itemCount, itemMetadata, itemSlot)
    local ok, result = pcall(function()
        return exports['one_inventory']:RemoveItem(stashInv(stashId), itemName, itemCount, itemMetadata, itemSlot)
    end)
    return ok and result and true or false
end

--@return canCarry: boolean
Bridge.Inventory.canCarryItem = function(playerId, itemName, itemCount)
    local ok, result = pcall(function()
        return exports['one_inventory']:CanCarryItem(playerId, itemName, itemCount or 1)
    end)
    if not ok then return true end
    return result and true or false
end

---@param playerId: number|string [player id or stash/inventory id]
---@param slot: number [slot index]
---@param metadata: table [new metadata to write to the slot]
Bridge.Inventory.setMetadata = function(playerId, slot, metadata)
    local ok, result = pcall(function()
        return exports['one_inventory']:SetItemMetadata(toInv(playerId), slot, metadata or {})
    end)
    return ok and result ~= false
end

---@param invId: number|string [player id or stash/inventory id]
---@return inventory: table|nil [{ items = { [slot] = { name, count, metadata, slot } }, weight, maxWeight, ... }]
Bridge.Inventory.getInventory = function(invId)
    invId = toInv(invId)
    local inventory = exports['one_inventory']:GetInventory(invId)
    if not inventory then return nil end

    -- one_inventory keeps the items under 'slots', callers read ox's 'items'
    local out = table.clone(inventory)
    out.items = {}
    for _, item in pairs(exports['one_inventory']:GetInventoryItems(invId) or {}) do
        out.items[item.slot] = item
    end
    return out
end

---@param invId: number|string [player id or stash/inventory id]
Bridge.Inventory.clearInventory = function(invId)
    exports['one_inventory']:ClearInventory(toInv(invId))
end

-- hook names of ox_inventory: one_inventory runs them with ox's payload and ids through its ox exports
local OX_HOOKS = {
    swapItems = true, buyItem = true, createItem = true, openInventory = true,
    openShop = true, usingItem = true, craftItem = true,
}

---@param event: string [ox_inventory hook name ('swapItems') or one_inventory hook name ('beforeItemAdd')]
---@param cb: function [hook callback, return false to cancel]
---@param options: table|nil [hook options, e.g. { itemFilter, inventoryFilter, typeFilter }]
---@return id: number|nil [hook id]
Bridge.Inventory.registerHook = function(event, cb, options)
    if OX_HOOKS[event] then
        return exports['ox_inventory']:registerHook(event, InvUtils.ownedCallback(cb), options)
    end
    return exports['one_inventory']:RegisterHook(event, InvUtils.ownedCallback(cb), options)
end
