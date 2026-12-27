if (Config.Framework == 'auto' and not checkResource('qb-core') and not checkResource('qbx_core')) or (Config.Framework ~= 'auto' and Config.Framework ~= 'qb') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Framework] Loaded: QB')
end

QBCore = exports['qb-core']:GetCoreObject()

RegisterNetEvent('QBCore:Server:PlayerLoaded', function(player)
    local playerId = player
    if type(playerId) == 'table' then
        playerId = (playerId.PlayerData and playerId.PlayerData.source) or playerId.source
    end
    playerId = tonumber(playerId) or tonumber(source)
    if not playerId or playerId <= 0 then return end
    TriggerEvent('p_bridge/server/playerLoaded', playerId) -- DONT TOUCH IT!
end)

Bridge.Framework = {}

Bridge.Framework.SetOfflineJob = function(uniqueId, jobName, jobGrade)
    local row = MySQL.single.await('SELECT job FROM players WHERE citizenid = ?', { uniqueId })
    if not row then
        return false
    end

    row.job = json.decode(row.job)
    local newJob = {
        name = jobName,
        label = QBCore.Shared.Jobs[jobName]?.label or 'Unknown',
        onduty = row.job.onduty or false,
        type = QBCore.Shared.Jobs[jobName]?.type or 'none',
        grade = {
            name = QBCore.Shared.Jobs[jobName]?.grades[tostring(jobGrade)]?.name or 'No Grades',
            level = jobGrade,
            payment = QBCore.Shared.Jobs[jobName]?.grades[tostring(jobGrade)]?.payment or 0,
            isboss = QBCore.Shared.Jobs[jobName]?.grades[tostring(jobGrade)]?.isboss or false
        }
    }
    local result = MySQL.update.await('UPDATE players SET job = ? WHERE citizenid = ?', {
        json.encode(newJob),
        uniqueId
    })
    return result > 0
end

Bridge.Framework.SetJob = function(playerId, jobName, jobGrade)
    local xPlayer = QBCore.Functions.GetPlayer(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    xPlayer.Functions.SetJob(jobName, jobGrade)
    return true
end

Bridge.Framework.CheckJobDuty = function(playerId)
    local xPlayer = QBCore.Functions.GetPlayer(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    if GetResourceState('piotreq_jobcore') == 'started' then
        return exports['piotreq_jobcore']:isPlayerOnDuty(xPlayer.PlayerData.citizenid)
    end

    return xPlayer.PlayerData.job.onduty or false
end

Bridge.Framework.SetJobDuty = function(playerId, onDuty)
    local xPlayer = QBCore.Functions.GetPlayer(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    if GetResourceState('piotreq_jobcore') == 'started' then
        exports['piotreq_jobcore']:SwitchDuty(playerId, {duty = onDuty and 1 or 0})
        return true
    end

    xPlayer.Functions.SetJobDuty(onDuty)
    return true
end

Bridge.Framework.frameworkUniqueId = function()
    return Config.FrameworkUniqueId['qb']
end

Bridge.Framework.getJobLabels = function()
    local jobLabels = {}
    local jobs = QBCore.Shared.Jobs
    for k, v in pairs(jobs) do
        if not jobLabels[k] then
            jobLabels[k] = v.label
        end
    end
    return jobLabels
end

Bridge.Framework.getJobs = function()
    local jobsData = {}
    local jobs = QBCore.Shared.Jobs
    for k, v in pairs(jobs) do
        if not jobsData[k] then
            jobsData[k] = {}
        end
        for grade, gradeData in pairs(v.grades) do
            jobsData[k][tonumber(grade)] = {
                name = gradeData.isboss and 'boss' or gradeData.name,
                label = gradeData.name,
                grade = tonumber(grade),
                salary = gradeData.payment,
            }
        end
    end
    return jobsData
end

--@param playerId: number [player id]
--@return boolean [has a loaded character; no error log when not, e.g. still on the loading screen]
Bridge.Framework.isPlayerLoaded = function(playerId)
    return playerId ~= nil and QBCore.Functions.GetPlayer(playerId) ~= nil
end

--@param playerId: number [existing player id]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerById = function(playerId)
    if not playerId then
        if Config.Debug then
            lib.print.error('Player ID is required to fetch player data.')
        end
        return nil
    end

    local xPlayer = QBCore.Functions.GetPlayer(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s'):format(playerId))
        end
        return nil
    end

    xPlayer.source = xPlayer.PlayerData.source -- Ensure source is available
    xPlayer.identifier = xPlayer.PlayerData.citizenid -- Ensure identifier is available
    return xPlayer
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return playerId: number [player ID]
Bridge.Framework.getPlayerId = function(uniqueId)
    if not uniqueId then
        if Config.Debug then
            lib.print.error('Unique ID is required to fetch player ID.')
        end
        return nil
    end

    local xPlayer = QBCore.Functions.GetPlayerByCitizenId(uniqueId)
    if not xPlayer then
        return nil
    end

    return xPlayer.PlayerData.source
end

--@param uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
--@return xPlayer: table [player object]
Bridge.Framework.getPlayerByUniqueId = function(uniqueId)
    if not uniqueId then
        if Config.Debug then
            lib.print.error('Unique ID is required to fetch player data.')
        end
        return nil
    end

    local xPlayer = QBCore.Functions.GetPlayerByCitizenId(uniqueId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with Unique ID: %s'):format(uniqueId))
        end
        return nil
    end

    xPlayer.source = xPlayer.PlayerData.source -- Ensure source is available
    xPlayer.identifier = xPlayer.PlayerData.citizenid -- Ensure identifier is available
    return xPlayer
end

--@param citizenId: string [example '123456789']
--@return playerData: table [offline player data]
Bridge.Framework.getOfflinePlayerByCitizenId = function(citizenId)
    local row = MySQL.single.await('SELECT * FROM players WHERE '..Config.FrameworkUniqueId['qb']..' = ?', {citizenId})
    if not row then
        return nil
    end

    local jobData = json.decode(row.job)
    local charInfo = json.decode(row.charinfo)
    row.job = jobData.name
    row.job_grade = jobData.grade.level
    row.firstname = charInfo.firstname
    row.lastname = charInfo.lastname
    return row
end

--@param identifier: string [example 'steam:110000112345678']
--@return playerData: table [offline player data]
Bridge.Framework.getOfflinePlayerByUniqueId = function(identifier)
    local row = MySQL.single.await('SELECT * FROM players WHERE citizenid = ?', {identifier})
    if not row then
        return nil
    end

    local jobData = json.decode(row.job)
    local charInfo = json.decode(row.charinfo)
    row.job = jobData.name
    row.job_grade = jobData.grade.level
    row.firstname = charInfo.firstname
    row.lastname = charInfo.lastname
    return row
end

--@param playerId: number|string [existing player id or unique identifier]
--@return uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
Bridge.Framework.getUniqueId = function(playerId)
    if not playerId then
        if Config.Debug then
            lib.print.error('Player ID is required to fetch unique ID.')
        end
        return nil
    end

    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    return xPlayer.PlayerData.citizenid
end

--@param plate: string [vehicle plate]
--@return vehicleData: table [vehicle data from database]
Bridge.Framework.getVehicleByPlate = function(plate)
    local result = MySQL.single.await('SELECT * FROM player_vehicles WHERE plate = ?', {plate})
    return result
end

--@param plate: string [vehicle plate]
--@return { owner: string, props: string, plate: string, model: string|number }|nil
-- Normalized owned-vehicle data, framework agnostic. Returns nil when the plate is not owned.
-- `props` is the raw vehicle-properties JSON string (`mods`) as stored by QBCore.
Bridge.Framework.getOwnedVehicle = function(plate)
    if not plate then return nil end

    local row = MySQL.single.await('SELECT citizenid, mods, vehicle, plate FROM player_vehicles WHERE plate = ?', {plate})
    if not row then return nil end

    return {
        owner = row.citizenid,
        props = row.mods,
        plate = row.plate,
        model = row.vehicle
    }
end

--@param plate: string [vehicle plate]
--@param impounded: boolean [true to mark as impounded, false to release back to the owner]
--@return boolean [true if a row was updated]
-- QBCore player_vehicles `state`: 0 = out, 1 = garaged, 2 = impounded.
Bridge.Framework.setVehicleImpounded = function(plate, impounded)
    if not plate then return false end

    local affected = MySQL.update.await('UPDATE player_vehicles SET state = ? WHERE plate = ?', {impounded and 2 or 1, plate})
    return (affected or 0) > 0
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { name: string, label: string, grade: number, grade_name: string, grade_label: string }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getPlayerJob = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s'):format(playerId))
        end
        return nil
    end

    return {
        name = xPlayer.PlayerData.job?.name or 'unemployed',
        label = xPlayer.PlayerData.job?.label or 'Unemployed',
        grade = xPlayer.PlayerData.job?.grade?.level or 0,
        grade_name = xPlayer.PlayerData.job?.grade?.name or 'unemployed',
        grade_label = xPlayer.PlayerData.job?.grade?.name or 'Unemployed'
    }
end

--@param playerId: number|string [existing player id or unique identifier]
--@param separate: boolean [if true, returns firstname and lastname separately]
--@return name: string [example 'John Doe'] or firstname, lastname: string
Bridge.Framework.getPlayerName = function(playerId, separate)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    if separate then
        return xPlayer.PlayerData.charinfo.firstname, xPlayer.PlayerData.charinfo.lastname
    end

    return ('%s %s'):format(xPlayer.PlayerData.charinfo.firstname, xPlayer.PlayerData.charinfo.lastname)
end

--@param playerId: number|string [existing player id or unique identifier]
--@return dob: string|nil [the player's date of birth]
Bridge.Framework.getPlayerDob = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then return nil end
    return xPlayer.PlayerData.charinfo.birthdate
end

--@param playerId: number|string [existing player id or unique identifier]
--@return gender: 'male'|'female'|nil [the player's gender from character data]
Bridge.Framework.getPlayerGender = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then return nil end

    local gender = xPlayer.PlayerData.charinfo and xPlayer.PlayerData.charinfo.gender
    if gender == nil then return nil end

    gender = tostring(gender):lower()
    return (gender == '1' or gender == 'f' or gender == 'female') and 'female' or 'male'
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { money: number, bank: number, black_money: number }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getMoney = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    return {
        money = xPlayer.PlayerData.money['cash'] or 0,
        bank = xPlayer.PlayerData.money['bank'] or 0,
        black_money = Bridge.Inventory.getItemCount('markedbills') or Bridge.Inventory.getItemCount('black_money')
    }
end

lib.callback.register('p_bridge/server/framework/getMoney', Bridge.Framework.getMoney)

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.removeMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    local accounts = {
        ['money'] = 'cash',
        ['cash'] = 'cash',
        ['bank'] = 'bank',
        ['black_money'] = 'crypto',
        ['crypto'] = 'crypto',
    }
    -- Unknown account names would hand qb-core a nil moneytype and crash
    if not accounts[account] then
        lib.print.error(('Unknown account \'%s\' (invoker: %s)'):format(tostring(account), GetInvokingResource() or GetCurrentResourceName()))
        return false
    end
    xPlayer.Functions.RemoveMoney(accounts[account], amount)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.addMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    local accounts = {
        ['money'] = 'cash',
        ['cash'] = 'cash',
        ['bank'] = 'bank',
        ['black_money'] = 'crypto',
        ['crypto'] = 'crypto',
    }
    -- Unknown account names would hand qb-core a nil moneytype and crash
    if not accounts[account] then
        lib.print.error(('Unknown account \'%s\' (invoker: %s)'):format(tostring(account), GetInvokingResource() or GetCurrentResourceName()))
        return false
    end
    xPlayer.Functions.AddMoney(accounts[account], amount)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if player has the license, false otherwise]
Bridge.Framework.checkPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    return xPlayer.PlayerData.metadata.licences[license] or false
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been added, false if not]
Bridge.Framework.addPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.PlayerData.metadata.licences[license] = true
    xPlayer.Functions.SetMetaData('licences', xPlayer.PlayerData.metadata.licences)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been removed, false if not]
Bridge.Framework.removePlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.PlayerData.metadata.licences[license] = false
    xPlayer.Functions.SetMetaData('licences', xPlayer.PlayerData.metadata.licences)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param key: string [metadata key, e.g., 'callsign']
--@param value: any [metadata value]
--@return boolean [true if metadata has been set, false if not]
Bridge.Framework.setPlayerMetadata = function(playerId, key, value)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.Functions.SetMetaData(key, value)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param requiredGroups: table [list of required groups]
Bridge.Framework.checkPermissions = function(playerId, requiredGroups)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    for group, _ in pairs(requiredGroups) do
        if QBCore.Functions.HasPermission(playerId, group) then
            return true
        end
    end

    return false
end

lib.callback.register('p_bridge/server/framework/checkPermissions', Bridge.Framework.checkPermissions)

--@param itemName: string [name of the item to register]
--@param itemFunction: function [function to execute when the item is used]
Bridge.Framework.registerItem = function(itemName, itemFunction)
    QBCore.Functions.CreateUseableItem(itemName, itemFunction)
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { fingerprint: string|nil, bloodType: string|nil }|nil
-- Forensic identifiers QB generates at character creation. Returns nil when the
-- player can't be resolved (callers fall back to their own generated values).
Bridge.Framework.getForensics = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then return nil end
    local meta = xPlayer.PlayerData and xPlayer.PlayerData.metadata
    if not meta then return nil end
    return {
        fingerprint = meta.fingerprint,
        bloodType = meta.bloodtype,
    }
end

--@param playerId: number|string [existing player id or unique identifier]
--@return licenses: { name: string, label: string }[] [every license the player holds]
Bridge.Framework.getPlayerLicenses = function(playerId)
    local xPlayer = type(playerId) == 'number' and QBCore.Functions.GetPlayer(playerId) or QBCore.Functions.GetPlayerByCitizenId(playerId)
    if not xPlayer then return {} end

    local licenses = {}
    for name, owned in pairs(xPlayer.PlayerData.metadata.licences or {}) do
        if owned then
            licenses[#licenses + 1] = { name = name, label = name:gsub('^%l', string.upper) }
        end
    end
    return licenses
end


-- Characters (multicharacter). QBCore keeps characters in `players` by Rockstar license; the
-- slot is `cid`, the unique id the citizenid. Login with newData creates the character.

local function decode(value)
    if type(value) ~= 'string' then return value or {} end
    local ok, result = pcall(json.decode, value)
    return ok and result or {}
end

local function isoDate(value)
    if type(value) ~= 'string' then return nil end
    local y, m, d = value:match('^(%d%d%d%d)-(%d%d?)-(%d%d?)')
    if y then return ('%04d-%02d-%02d'):format(y, m, d) end
    local a, b, year = value:match('^(%d%d?)[/.-](%d%d?)[/.-](%d%d%d%d)')
    if not a then return nil end
    local day, month = tonumber(a), tonumber(b)
    if month > 12 then day, month = month, day end
    return ('%04d-%02d-%02d'):format(year, month, day)
end

local function qbLicense(playerId)
    return QBCore.Functions.GetIdentifier(playerId, 'license')
end

--@param playerId: number [player server id]
--@return characters: { id: string, slot: number, firstName: string, lastName: string, dob: string|nil, gender: 'male'|'female', job: { label: string, grade: string }, cash: number, bank: number, stateId: string|nil, playtime: number|nil, lastPlayed: number|nil, disabled: boolean }[]
Bridge.Framework.getCharacters = function(playerId)
    local license = qbLicense(playerId)
    if not license then return {} end
    local rows = MySQL.query.await('SELECT * FROM `players` WHERE `license` = ? ORDER BY `cid`', { license }) or {}
    local characters = {}
    for _, row in ipairs(rows) do
        local charinfo, money, job = decode(row.charinfo), decode(row.money), decode(row.job)
        characters[#characters + 1] = {
            id = row.citizenid,
            slot = tonumber(row.cid) or #characters + 1,
            firstName = charinfo.firstname or '',
            lastName = charinfo.lastname or '',
            dob = isoDate(charinfo.birthdate),
            gender = tonumber(charinfo.gender) == 1 and 'female' or 'male',
            job = {
                label = job.label or job.name or 'Unemployed',
                grade = (job.name ~= 'unemployed' and type(job.grade) == 'table') and (job.grade.name or '') or '',
            },
            cash = money.cash or 0,
            bank = money.bank or 0,
            stateId = row.citizenid,
            lastPlayed = row.last_updated,
            disabled = false,
        }
    end
    return characters
end

--@param playerId: number [player server id]
--@param charId: string [citizenid]
--@return boolean [true once the character is loaded]
Bridge.Framework.loginCharacter = function(playerId, charId)
    if QBCore.Functions.GetPlayer(playerId) then return false end
    local owner = MySQL.scalar.await('SELECT `license` FROM `players` WHERE `citizenid` = ?', { charId })
    if not owner or owner ~= qbLicense(playerId) then return false end
    return QBCore.Player.Login(playerId, charId) == true
end

--@param playerId: number [player server id]
--@param slot: number [character slot (cid)]
--@param data: { firstName: string, lastName: string, dob: string, gender: 'male'|'female', height: number|nil, nationality: string|nil, backstory: string|nil }
--@return charId: string|nil [citizenid of the new, loaded character]
Bridge.Framework.createCharacter = function(playerId, slot, data)
    if QBCore.Functions.GetPlayer(playerId) then return nil end
    local ok = QBCore.Player.Login(playerId, false, {
        cid = tonumber(slot),
        charinfo = {
            firstname = data.firstName,
            lastname = data.lastName,
            birthdate = data.dob,
            gender = data.gender == 'female' and 1 or 0,
            nationality = data.nationality or 'American',
            backstory = data.backstory,
            cid = tonumber(slot),
        },
    })
    local player = ok and QBCore.Functions.GetPlayer(playerId)
    return player and player.PlayerData.citizenid or nil
end

--@param playerId: number [player server id]
--@param charId: string [citizenid]
--@return boolean [true if the character was deleted]
Bridge.Framework.deleteCharacter = function(playerId, charId)
    local owner = MySQL.scalar.await('SELECT `license` FROM `players` WHERE `citizenid` = ?', { charId })
    if not owner or owner ~= qbLicense(playerId) then return false end
    QBCore.Player.DeleteCharacter(playerId, charId)
    return true
end

--@param playerId: number [player server id]
--@return boolean [true once the character is saved and unloaded]
Bridge.Framework.logoutCharacter = function(playerId)
    if QBCore.Functions.GetPlayer(playerId) then QBCore.Player.Logout(playerId) end
    return true
end

--@param playerId: number [player server id]
--@return position: { x: number, y: number, z: number, w: number }|nil [where the loaded character was last saved]
Bridge.Framework.getLastPosition = function(playerId)
    local player = QBCore.Functions.GetPlayer(playerId)
    local pos = player and player.PlayerData.position
    if not pos or not pos.x then return nil end
    return { x = pos.x, y = pos.y, z = pos.z, w = pos.w or pos.heading or 0.0 }
end

Bridge.Framework.name = 'qb'

-- ===== jobs and statuses (also used by p_restaurants) ==========================

local function decodeJsonTable(value)
    if type(value) == 'table' then return value end
    if type(value) ~= 'string' then return {} end
    local ok, result = pcall(json.decode, value)
    return ok and type(result) == 'table' and result or {}
end

--@param jobName: string [job name]
--@return members: { { identifier: string, name: string, grade: number } } [every character on the job, online or not]
Bridge.Framework.getJobMembers = function(jobName)
    local out = {}
    local rows = MySQL.query.await("SELECT citizenid, charinfo, job FROM players WHERE JSON_UNQUOTE(JSON_EXTRACT(job, '$.name')) = ?", { jobName }) or {}
    for i = 1, #rows do
        local info, job = decodeJsonTable(rows[i].charinfo), decodeJsonTable(rows[i].job)
        out[#out + 1] = { identifier = rows[i].citizenid, name = ('%s %s'):format(info.firstname or '', info.lastname or ''),
            grade = tonumber(type(job.grade) == 'table' and job.grade.level or job.grade) or 0 }
    end
    return out
end

--@param playerId: number [existing player id]
--@param statuses: { [string]: number } [percent of a full bar to add, e.g. { hunger = 20, thirst = 10 }]
--@return boolean
Bridge.Framework.addStatus = function(playerId, statuses)
    local player = QBCore.Functions.GetPlayer(playerId)
    if not player or type(statuses) ~= 'table' then return false end
    local meta = player.PlayerData.metadata or {}
    for name, value in pairs(statuses) do
        if tonumber(value) and value > 0 then
            player.Functions.SetMetaData(name, math.min(100, (tonumber(meta[name]) or 0) + value))
        end
    end
    meta = player.PlayerData.metadata or {}
    TriggerClientEvent('hud:client:UpdateNeeds', playerId, meta.hunger, meta.thirst)
    return true
end
