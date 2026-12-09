if (Config.Framework == 'auto' and not checkResource('ox_core')) or (Config.Framework ~= 'auto' and Config.Framework ~= 'ox') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Framework] Loaded: OX')
end

-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)

local Ox = require '@ox_core.lib.init'

RegisterNetEvent('ox:playerLoaded', function(playerId)
    TriggerEvent('p_bridge/server/playerLoaded', playerId) -- DONT TOUCH IT!
end)

Bridge.Framework = {}

Bridge.Framework.frameworkUniqueId = function()
    return Config.FrameworkUniqueId['ox']
end

--@param playerId: number [player id]
--@return boolean [has a loaded character; no error log when not, e.g. still on the loading screen]
Bridge.Framework.isPlayerLoaded = function(playerId)
    return playerId ~= nil and Ox.GetPlayerFromFilter({ source = playerId }) ~= nil
end

--@param playerId: number [existing player id]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerById = function(playerId)
    if not playerId then
        lib.print.error('Player ID is required to fetch player data.')
        return nil
    end

    local player = Ox.GetPlayerFromFilter({ source = playerId })
    if not player then
        lib.print.error(('No player found with ID: %s'):format(playerId))
        return nil
    end

    return player
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return playerId: number [player ID]
Bridge.Framework.getPlayerId = function(uniqueId)
    if not uniqueId then
        lib.print.error('Unique ID is required to fetch player ID.')
        return nil
    end

    local player = Ox.GetPlayerFromFilter({ identifier = uniqueId })
    if not player then
        lib.print.error(('No player found with unique ID: %s'):format(uniqueId))
        return nil
    end

    return player.source
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerByUniqueId = function(uniqueId)
    if not uniqueId then
        lib.print.error('Unique ID is required to fetch player data.')
        return nil
    end

    local player = Ox.GetPlayerFromFilter({ identifier = uniqueId })
    if not player then
        lib.print.error(('No player found with unique ID: %s'):format(uniqueId))
        return nil
    end

    return player
end

--@param playerId: number|string [existing player id or unique identifier]
--@return uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
Bridge.Framework.getUniqueId = function(playerId, isCitizenId)
    if not playerId then
        lib.print.error('Player ID is required to fetch unique ID.')
        return nil
    end

    local player = Ox.GetPlayerFromFilter({ source = playerId })
    if not player then
        lib.print.error(('No player found with ID: %s'):format(playerId))
        return nil
    end

    return isCitizenId and player[Config.FrameworkUniqueId['ox']] or player.identifier
end

--@param plate: string [vehicle plate]
--@return { owner: string, props: string, plate: string, model: string|number }|nil
-- Normalized owned-vehicle data, framework agnostic. Returns nil when the plate is not owned.
-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)
Bridge.Framework.getOwnedVehicle = function(plate)
    if not plate then return nil end

    local row = MySQL.single.await('SELECT owner, data, plate, model FROM vehicles WHERE plate = ?', {plate})
    if not row then return nil end

    return {
        owner = row.owner,
        props = row.data,
        plate = row.plate,
        model = row.model
    }
end

--@param plate: string [vehicle plate]
--@param impounded: boolean [true to mark as impounded, false to release back to the owner]
--@return boolean [true if a row was updated]
-- ox_core `stored` holds the garage name (or NULL when out). NOT BEEN ABLE TO TEST IT.
Bridge.Framework.setVehicleImpounded = function(plate, impounded)
    if not plate then return false end

    local affected
    if impounded then
        affected = MySQL.update.await('UPDATE vehicles SET stored = ? WHERE plate = ?', {'impound', plate})
    else
        -- released vehicles are spawned out at the impound lot, so `stored` goes back to NULL
        affected = MySQL.update.await('UPDATE vehicles SET stored = NULL WHERE plate = ?', {plate})
    end
    return (affected or 0) > 0
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { name: string, label: string, grade: number, grade_name: string, grade_label: string }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getPlayerJob = function(playerId)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s'):format(playerId))
        return nil
    end

    local jobName = xPlayer.activeGroup
    local jobGrade = jobName and xPlayer.getGroup(jobName) or nil
    local labels = jobName and Bridge.Framework.getJobLabels and Bridge.Framework.getJobLabels() or {}
    return {
        name = jobName or 'unemployed',
        label = jobName and (labels[jobName] or jobName) or 'Unemployed',
        grade = jobGrade or 0,
        grade_name = jobName or 'unemployed',
        grade_label = jobName or 'Unemployed'
    }
end

--@param playerId: number|string [existing player id or unique identifier]
--@param separate: boolean [if true, returns firstname and lastname separately]
--@return name: string [example 'John Doe'] or firstname, lastname: string
Bridge.Framework.getPlayerName = function(playerId, separate)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return nil
    end

    if separate then
        return xPlayer.get('firstName'), xPlayer.get('lastName')
    end

    return ('%s %s'):format(xPlayer.get('firstName'), xPlayer.get('lastName'))
end

--@param playerId: number|string [existing player id or unique identifier]
--@return dob: string|nil [the player's date of birth]
Bridge.Framework.getPlayerDob = function(playerId)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then return nil end
    return xPlayer.get('dateOfBirth')
end

--@param playerId: number|string [existing player id or unique identifier]
--@return gender: 'male'|'female'|nil [the player's gender from character data]
Bridge.Framework.getPlayerGender = function(playerId)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then return nil end

    local gender = xPlayer.get('gender')
    if gender == nil then return nil end

    gender = tostring(gender):lower()
    return (gender == 'female' or gender == 'f' or gender == '1') and 'female' or 'male'
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { money: number, bank: number, black_money: number }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getMoney = function(playerId)
     local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return nil
    end

    local account = xPlayer.getAccount()
    return {
        money = exports['ox_inventory']:Search(playerId, 'count', 'money') or 0,
        bank = account.balance or 0,
        black_money = 0
    }
end

lib.callback.register('p_bridge/server/framework/getMoney', Bridge.Framework.getMoney)

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.removeMoney = function(playerId, account, amount)
     local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    if account == 'black_money' then
        lib.print.error('Black money removal is not supported in OX Framework.')
        return false
    elseif account == 'money' then
        return exports['ox_inventory']:RemoveItem(playerId, 'money', amount) ~= false
    elseif account == 'bank' then
        local account = xPlayer.getAccount()
        local result = account.removeBalance({ amount = amount, message = 'No reason', overdraw = false })
        if type(result) == 'table' then return result.success ~= false end
        return result ~= false
    end

    return false
end

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.addMoney = function(playerId, account, amount)
     local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    if account == 'black_money' then
        lib.print.error('Black money add is not supported in OX Framework.')
        return false
    elseif account == 'money' then
        exports['ox_inventory']:AddItem(playerId, 'money', amount)
    elseif account == 'bank' then
        local account = xPlayer.getAccount()
        account.addBalance({ amount = amount, message = 'No reason' })
    end
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if player has the license, false otherwise]
Bridge.Framework.checkPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    return xPlayer.getLicense(license)
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been added, false if not]
Bridge.Framework.addPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.addLicense(license)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been removed, false if not]
Bridge.Framework.removePlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.removeLicense(license)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param key: string [metadata key, e.g., 'callsign']
--@param value: any [metadata value]
--@return boolean [true if metadata has been set, false if not]
Bridge.Framework.setPlayerMetadata = function(playerId, key, value)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.set(key, value, true)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param requiredGroups: table [list of required groups]
Bridge.Framework.checkPermissions = function(playerId, requiredGroups)
    local xPlayer = type(playerId) == 'number' and Ox.GetPlayerFromFilter({ source = playerId }) or Ox.GetPlayerFromFilter({ identifier = playerId })
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    for group, _ in pairs(requiredGroups) do
        if xPlayer.getGroup(group) then
            return true
        end
    end

    return false
end

lib.callback.register('p_bridge/server/framework/checkPermissions', Bridge.Framework.checkPermissions)



--@param playerId: number|string [existing player id or unique identifier]
--@return licenses: { name: string, label: string }[] [every license the player holds]
Bridge.Framework.getPlayerLicenses = function(playerId)
    return {}
end


-- Characters (multicharacter): this framework manages its own characters; p_charactersystem's
-- multicharacter is not supported here, these keep callers safe.

--@param playerId: number [player server id]
--@return characters: table[] [always empty]
Bridge.Framework.getCharacters = function(playerId)
    return {}
end

--@return boolean [always false]
Bridge.Framework.loginCharacter = function(playerId, charId)
    return false
end

--@return charId: nil
Bridge.Framework.createCharacter = function(playerId, slot, data)
    return nil
end

--@return boolean [always false]
Bridge.Framework.deleteCharacter = function(playerId, charId)
    return false
end

--@return boolean [always true]
Bridge.Framework.logoutCharacter = function(playerId)
    return true
end

--@return position: nil
Bridge.Framework.getLastPosition = function(playerId)
    return nil
end

-- Usable items: ox_core has no usable-item registry of its own, items live in ox_inventory.
-- One 'usingItem' hook per item. Registering the same item again (the script restarted)
-- only swaps the callback, so hooks never stack up.
local usableItems, usableHooks = {}, {}

--@param itemName: string [name of the item to register]
--@param itemFunction: function [called as itemFunction(playerId, item) when the item is used; item has name, slot, metadata]
Bridge.Framework.registerItem = function(itemName, itemFunction)
    if type(itemName) ~= 'string' or itemFunction == nil then return false end
    usableItems[itemName] = itemFunction
    if usableHooks[itemName] then return true end

    if GetResourceState('ox_inventory') ~= 'started' then
        lib.print.error(('registerItem(%s): ox_inventory is not started, the item can not be made usable'):format(itemName))
        return false
    end

    usableHooks[itemName] = exports['ox_inventory']:registerHook('usingItem', function(payload)
        local callback = usableItems[itemName]
        if not callback or type(payload) ~= 'table' then return end
        local ok, err = pcall(callback, payload.source, payload.item, payload)
        if not ok then
            lib.print.error(('Usable item %s failed: %s'):format(itemName, err))
        end
        -- handled here: ox_inventory doesn't consume the item or run anything else for it
        return false
    end, { itemFilter = { [itemName] = true } })

    return true
end

-- Job / group labels, cached for a minute
local jobLabelsCache, jobLabelsAt = nil, 0

--@return labels: table [{ [jobName] = label }]
Bridge.Framework.getJobLabels = function()
    if jobLabelsCache and GetGameTimer() - jobLabelsAt < 60000 then return jobLabelsCache end
    local labels = {}
    local ok, rows = pcall(MySQL.query.await, 'SELECT name, label FROM ox_groups')
    if ok and type(rows) == 'table' then
        for i = 1, #rows do
            labels[rows[i].name] = rows[i].label or rows[i].name
        end
    end
    jobLabelsCache, jobLabelsAt = labels, GetGameTimer()
    return labels
end

--@param playerId: number [player id]
--@return boolean [ox_core has no duty system: always on duty]
Bridge.Framework.CheckJobDuty = function(playerId)
    if GetResourceState('piotreq_jobcore') == 'started' then
        local identifier = Bridge.Framework.getUniqueId(playerId)
        return identifier and exports['piotreq_jobcore']:isPlayerOnDuty(identifier) or false
    end
    return true
end

-- Offline players. Rows carry identifier / firstname / lastname like the other frameworks:
-- identifier matches getUniqueId (the primary identifier ox_core keeps in `users`).
local OX_IDENTIFIERS = { license2 = true, license = true, steam = true, fivem = true, discord = true }
local primaryIdentifier = GetConvar('ox:primaryIdentifier', 'license2')
if not OX_IDENTIFIERS[primaryIdentifier] then primaryIdentifier = 'license2' end
local OFFLINE_QUERY = ('SELECT c.charId, c.stateId, c.firstName AS firstname, c.lastName AS lastname, u.%s AS identifier FROM characters c JOIN users u ON u.userId = c.userId'):format(primaryIdentifier)

--@param citizenId: string|number [charId, or the stateId players see in game]
--@return playerData: table|nil [offline character data]
Bridge.Framework.getOfflinePlayerByCitizenId = function(citizenId)
    if citizenId == nil then return nil end
    return MySQL.single.await(OFFLINE_QUERY .. ' WHERE c.charId = ? OR c.stateId = ? LIMIT 1', { tonumber(citizenId) or -1, tostring(citizenId) })
end

--@param identifier: string [primary identifier, as getUniqueId returns it]
--@return playerData: table|nil [the most recent character of that player]
Bridge.Framework.getOfflinePlayerByUniqueId = function(identifier)
    if type(identifier) ~= 'string' then return nil end
    return MySQL.single.await(OFFLINE_QUERY .. (' WHERE u.%s = ? ORDER BY c.charId DESC LIMIT 1'):format(primaryIdentifier), { identifier })
end

Bridge.Framework.name = 'ox'
