-- Loaded after every adapter: what an inventory adapter does not have, built from what all of them have.

if not Bridge.Inventory then return end

-- searchPlayerItems: the player's stacks of one item, { name, label, count, amount, metadata, slot }
if not Bridge.Inventory.searchPlayerItems and Bridge.Inventory.getPlayerItems then
    Bridge.Inventory.searchPlayerItems = function(playerId, itemName)
        local ok, items = pcall(Bridge.Inventory.getPlayerItems, playerId)
        return InvUtils.filterByName(InvUtils.normalizeList(ok and items or nil), itemName)
    end
end

-- canCarryItem: an inventory that cannot tell lets addItem decide
if not Bridge.Inventory.canCarryItem then
    Bridge.Inventory.canCarryItem = function() return true end
end
