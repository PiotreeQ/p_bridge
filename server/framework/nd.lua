if (Config.Framework == 'auto' and not checkResource('ND_Core')) or (Config.Framework ~= 'auto' and Config.Framework ~= 'nd') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Framework] Loaded: ND_Core')
end

-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)

RegisterNetEvent('ND:characterLoaded', function(player)
    TriggerEvent('p_bridge/server/playerLoaded', player.source) -- DONT TOUCH IT!
end)

Bridge.Framework = {}

Bridge.Framework.frameworkUniqueId = function()
    return Config.FrameworkUniqueId['nd']
end

--@param playerId: number [player id]
--@return boolean [has a loaded character; no error log when not, e.g. still on the loading screen]
Bridge.Framework.isPlayerLoaded = function(playerId)
    return playerId ~= nil and exports["ND_Core"]:getPlayer(playerId) ~= nil
end

--@param playerId: number [existing player id]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerById = function(playerId)
    if not playerId then
        lib.print.error('Player ID is required to fetch player data.')
        return nil
    end

    local xPlayer = exports["ND_Core"]:getPlayer(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s'):format(playerId))
        return nil
    end

    return xPlayer
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return playerId: number [player ID]
Bridge.Framework.getPlayerId = function(uniqueId)
    if not uniqueId then
        lib.print.error('Unique ID is required to fetch player ID.')
        return nil
    end

    -- if you have better solution, please contact us on discord [discord.gg/piotreqscripts]
    local playerData = nil
    local players = exports["ND_Core"]:getPlayers()
    for id, data in pairs(players) do
        if data.identifier == uniqueId then
            playerData = data
            break
        end
    end

    return playerData?.source or nil
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerByUniqueId = function(uniqueId)
    if not uniqueId then
        lib.print.error('Unique ID is required to fetch player data.')
        return nil
    end

    local playerData = nil
    local players = exports["ND_Core"]:getPlayers()
    for id, data in pairs(players) do
        if data.identifier == uniqueId then
            playerData = data
            break
        end
    end

    if not playerData then
        lib.print.error(('No player found with Unique ID: %s'):format(uniqueId))
        return nil
    end

    return playerData
end

--@param playerId: number|string [existing player id or unique identifier]
--@return uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
Bridge.Framework.getUniqueId = function(playerId, isCitizenId)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return nil
    end

    return isCitizenId and xPlayer[Config.FrameworkUniqueId['nd']] or xPlayer.identifier
end

--@param plate: string [vehicle plate]
--@return { owner: string, props: string, plate: string, model: string|number }|nil
-- Normalized owned-vehicle data, framework agnostic. Returns nil when the plate is not owned.
-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)
Bridge.Framework.getOwnedVehicle = function(plate)
    if not plate then return nil end

    local row = MySQL.single.await('SELECT owner, properties, plate FROM nd_vehicles WHERE plate = ?', {plate})
    if not row then return nil end

    return {
        owner = row.owner,
        props = row.properties,
        plate = row.plate,
        model = nil
    }
end

--@param plate: string [vehicle plate]
--@param impounded: boolean [true to mark as impounded, false to release back to the owner]
--@return boolean [true if a row was updated]
-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)
Bridge.Framework.setVehicleImpounded = function(plate, impounded)
    if not plate then return false end

    local affected = MySQL.update.await('UPDATE nd_vehicles SET stored = ? WHERE plate = ?', {impounded and 0 or 1, plate})
    return (affected or 0) > 0
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { name: string, label: string, grade: number, grade_name: string, grade_label: string }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getPlayerJob = function(playerId)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s'):format(playerId))
        return nil
    end

    return {
        name = xPlayer.job or 'unemployed',
        label = xPlayer.jobInfo?.label or 'Unemployed',
        grade = xPlayer.jobInfo?.rank or 0,
        grade_name = xPlayer.jobInfo?.rankName or 'unemployed',
        grade_label = xPlayer.jobInfo?.rankName or 'Unemployed'
    }
end

--@param playerId: number|string [existing player id or unique identifier]
--@param separate: boolean [if true, returns firstname and lastname separately]
--@return name: string [example 'John Doe'] or firstname, lastname: string
Bridge.Framework.getPlayerName = function(playerId, separate)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return nil
    end

    if separate then
        return xPlayer.firstname, xPlayer.lastname
    end

    return ('%s %s'):format(xPlayer.firstname, xPlayer.lastname)
end

--@param playerId: number|string [existing player id or unique identifier]
--@return dob: string|nil [the player's date of birth]
Bridge.Framework.getPlayerDob = function(playerId)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then return nil end
    return xPlayer.dob
end

--@param playerId: number|string [existing player id or unique identifier]
--@return gender: 'male'|'female'|nil [the player's gender from character data]
Bridge.Framework.getPlayerGender = function(playerId)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then return nil end

    local gender = xPlayer.gender
    if gender == nil then return nil end

    gender = tostring(gender):lower()
    return (gender == 'female' or gender == 'f' or gender == '1') and 'female' or 'male'
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { money: number, bank: number, black_money: number }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getMoney = function(playerId)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return nil
    end

    return {
        money = xPlayer.cash or 0,
        bank = xPlayer.bank or 0,
        black_money = 0
    }
end

lib.callback.register('p_bridge/server/framework/getMoney', Bridge.Framework.getMoney)

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.removeMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    local accounts = {
        ['money'] = 'cash',
        ['bank'] = 'bank',
    }

    xPlayer.deductMoney(accounts[account], amount, "")
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.addMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    local accounts = {
        ['money'] = 'cash',
        ['bank'] = 'bank',
    }
    xPlayer.addMoney(accounts[account], amount, "")
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if player has the license, false otherwise]
Bridge.Framework.checkPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    local licenses = xPlayer.getMetadata("licenses")
    if not licenses or type(licenses) ~= 'table' then
        lib.print.error(('Player %s does not have any licenses or metadata is not a table.'):format(playerId))
        return false
    end


    for i=1, #licenses do
        if licenses[i].type == license then
            return true
        end
    end

    return false
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been added, false if not]
Bridge.Framework.addPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.createLicense(license, os.time() + 99999999)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been removed, false if not]
Bridge.Framework.removePlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    local licenses = xPlayer.getMetadata('licenses')
    if type(licenses) ~= 'table' then
        return false
    end

    for i = #licenses, 1, -1 do
        if licenses[i].type == license then
            table.remove(licenses, i)
        end
    end

    xPlayer.setMetadata('licenses', licenses)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param key: string [metadata key, e.g., 'callsign']
--@param value: any [metadata value]
--@return boolean [true if metadata has been set, false if not]
Bridge.Framework.setPlayerMetadata = function(playerId, key, value)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.setMetadata(key, value)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param requiredGroups: table [list of required groups]
Bridge.Framework.checkPermissions = function(playerId, requiredGroups)
    local xPlayer = type(playerId) == 'number' and exports["ND_Core"]:getPlayer(playerId) or Bridge.Framework.getPlayerByUniqueId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end
    if type(requiredGroups) ~= 'table' then return false end

    local source = type(playerId) == 'number' and playerId or xPlayer.source
    for group, _ in pairs(requiredGroups) do
        if type(group) == 'string' then
            if type(xPlayer.groups) == 'table' and xPlayer.groups[group] then return true end
            if xPlayer.getGroup and xPlayer.getGroup(group) then return true end
            -- ND admins are usually ACE groups (add_principal identifier.x group.admin)
            if source and IsPlayerAceAllowed(tostring(source), ('group.%s'):format(group)) then return true end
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

-- Usable items: ND_Core has no usable-item registry of its own, items live in ox_inventory.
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
    -- ND_Core keeps its groups in its config
    local ok, groups = pcall(function() return exports['ND_Core']:getConfig('groups') end)
    if not ok or type(groups) ~= 'table' then
        ok, groups = pcall(function()
            local config = exports['ND_Core']:getConfig()
            return type(config) == 'table' and config.groups or nil
        end)
    end
    if ok and type(groups) == 'table' then
        for name, group in pairs(groups) do
            labels[name] = type(group) == 'table' and group.label or name
        end
    end
    jobLabelsCache, jobLabelsAt = labels, GetGameTimer()
    return labels
end

--@param playerId: number [player id]
--@return boolean [ND_Core has no duty system: always on duty]
Bridge.Framework.CheckJobDuty = function(playerId)
    if GetResourceState('piotreq_jobcore') == 'started' then
        local identifier = Bridge.Framework.getUniqueId(playerId)
        return identifier and exports['piotreq_jobcore']:isPlayerOnDuty(identifier) or false
    end
    return true
end

-- Offline players. Rows carry identifier / firstname / lastname like the other frameworks.
local OFFLINE_QUERY = 'SELECT charid, identifier, firstname, lastname FROM nd_characters'

--@param citizenId: string|number [charid]
--@return playerData: table|nil [offline character data]
Bridge.Framework.getOfflinePlayerByCitizenId = function(citizenId)
    local charId = tonumber(citizenId)
    if not charId then return nil end
    return MySQL.single.await(OFFLINE_QUERY .. ' WHERE charid = ? LIMIT 1', { charId })
end

--@param identifier: string [player identifier, as getUniqueId returns it]
--@return playerData: table|nil [the most recent character of that player]
Bridge.Framework.getOfflinePlayerByUniqueId = function(identifier)
    if type(identifier) ~= 'string' then return nil end
    return MySQL.single.await(OFFLINE_QUERY .. ' WHERE identifier = ? ORDER BY charid DESC LIMIT 1', { identifier })
end

Bridge.Framework.name = 'nd'

-- ===== jobs and statuses (also used by p_restaurants) ==========================
-- ND_Core keeps the job as a group with isJob, ranks from its config (rank = position in `ranks`).
-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)

local function ndGroups()
    local ok, groups = pcall(function() return exports['ND_Core']:getConfig('groups') end)
    if not ok or type(groups) ~= 'table' then
        ok, groups = pcall(function()
            local config = exports['ND_Core']:getConfig()
            return type(config) == 'table' and config.groups or nil
        end)
    end
    return ok and type(groups) == 'table' and groups or {}
end

--@return jobs: table [{ [jobName] = { [grade] = { name, label, grade } } }]
Bridge.Framework.getJobs = function()
    local jobsData = {}
    for name, group in pairs(ndGroups()) do
        jobsData[name] = {}
        for rank, rankName in ipairs(type(group) == 'table' and group.ranks or {}) do
            local label = type(rankName) == 'table' and (rankName.label or rankName.name) or tostring(rankName)
            jobsData[name][rank] = { name = label, label = label, grade = rank }
        end
    end
    return jobsData
end

Bridge.Framework.SetJob = function(playerId, jobName, jobGrade)
    local player = exports['ND_Core']:getPlayer(playerId)
    if not player then return false end
    if jobName == 'unemployed' then
        if player.job and player.removeGroup then player.removeGroup(player.job) end
        return true
    end
    player.setJob(jobName, math.max(1, tonumber(jobGrade) or 1))
    return true
end

local function decodeJsonTable(value)
    if type(value) == 'table' then return value end
    local ok, result = pcall(json.decode, value or '')
    return ok and type(result) == 'table' and result or {}
end

--@param uniqueId: string|number [identifier (getUniqueId) or charid]
Bridge.Framework.SetOfflineJob = function(uniqueId, jobName, jobGrade)
    local row = tonumber(uniqueId) and MySQL.single.await('SELECT charid, `groups` FROM nd_characters WHERE charid = ?', { tonumber(uniqueId) })
        or MySQL.single.await('SELECT charid, `groups` FROM nd_characters WHERE identifier = ? ORDER BY charid DESC LIMIT 1', { uniqueId })
    if not row then return false end
    local groups = decodeJsonTable(row.groups)
    for name, group in pairs(groups) do
        if type(group) == 'table' and group.isJob then groups[name] = nil end
    end
    if jobName ~= 'unemployed' then
        local def = ndGroups()[jobName] or {}
        local rank = math.max(1, tonumber(jobGrade) or 1)
        local rankName = type(def.ranks) == 'table' and def.ranks[rank] or nil
        groups[jobName] = { label = def.label or jobName, rank = rank, rankName = type(rankName) == 'table' and rankName.label or rankName, isJob = true }
    end
    return MySQL.update.await('UPDATE nd_characters SET `groups` = ? WHERE charid = ?', { json.encode(groups), row.charid }) > 0
end

--@param jobName: string
--@return members: { { identifier: string, name: string, grade: number } }
Bridge.Framework.getJobMembers = function(jobName)
    local out = {}
    local ok, rows = pcall(MySQL.query.await, 'SELECT identifier, firstname, lastname, `groups` FROM nd_characters WHERE `groups` LIKE ?', { ('%%"%s"%%'):format(jobName) })
    for _, row in ipairs(ok and rows or {}) do
        local group = decodeJsonTable(row.groups)[jobName]
        if type(group) == 'table' and group.isJob then
            out[#out + 1] = { identifier = row.identifier, name = ('%s %s'):format(row.firstname or '', row.lastname or ''), grade = tonumber(group.rank) or 0 }
        end
    end
    return out
end

--@param playerId: number
--@param statuses: { [string]: number } [percent of a full bar to add; ND_Core keeps them as metadata]
Bridge.Framework.addStatus = function(playerId, statuses)
    local player = exports['ND_Core']:getPlayer(playerId)
    if not player or type(statuses) ~= 'table' then return false end
    for name, value in pairs(statuses) do
        if tonumber(value) and value > 0 then
            local now = tonumber(player.getMetadata and player.getMetadata(name)) or 0
            player.setMetadata(name, math.min(100, now + value))
        end
    end
    return true
end
