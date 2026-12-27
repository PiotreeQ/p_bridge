if (Config.Framework == 'auto' and not checkResource('es_extended')) or (Config.Framework ~= 'auto' and Config.Framework ~= 'esx') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Framework] Loaded: ESX')
end

ESX = exports['es_extended']:getSharedObject()

RegisterNetEvent('esx:playerLoaded', function(playerId)
    if type(playerId) == 'table' then
        playerId = playerId.source or (playerId.PlayerData and playerId.PlayerData.source)
    end
    playerId = tonumber(playerId) or tonumber(source)
    if not playerId or playerId <= 0 then return end
    TriggerEvent('p_bridge/server/playerLoaded', playerId) -- DONT TOUCH IT!
end)

Bridge.Framework = {}

Bridge.Framework.SetOfflineJob = function(uniqueId, jobName, jobGrade)
    local result = MySQL.update.await('UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?', {
        jobName,
        jobGrade,
        uniqueId
    })
    return result > 0
end

Bridge.Framework.SetJob = function(playerId, jobName, jobGrade)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    xPlayer.setJob(jobName, jobGrade)
    return true
end

Bridge.Framework.CheckJobDuty = function(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    if GetResourceState('piotreq_jobcore') == 'started' then
        return exports['piotreq_jobcore']:isPlayerOnDuty(xPlayer.identifier)
    end

    return xPlayer.job?.onDuty or false
end

Bridge.Framework.SetJobDuty = function(playerId, onDuty)
    local xPlayer = ESX.GetPlayerFromId(playerId)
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

    xPlayer.setJob(xPlayer.job.name, xPlayer.job.grade, onDuty) -- newest esx version supports onDuty param
    return true
end

Bridge.Framework.frameworkUniqueId = function()
    return Config.FrameworkUniqueId['esx']
end

Bridge.Framework.getJobLabels = function()
    local jobLabels = {}
    local jobs = MySQL.query.await('SELECT * FROM jobs')
    for k, v in pairs(jobs) do
        if not jobLabels[v.name] then
            jobLabels[v.name] = v.label
        end
    end
    return jobLabels
end

Bridge.Framework.getJobs = function()
    local jobsData = {}
    local job_grades = MySQL.query.await('SELECT * FROM job_grades')
    for k, v in pairs(job_grades) do
        if not jobsData[v.job_name] then
            jobsData[v.job_name] = {}
        end
        jobsData[v.job_name][v.grade] = { name = v.name, label = v.label, grade = v.grade, job_name = v.job_name, salary = v.salary }
    end
    return jobsData
end

--@param playerId: number [player id]
--@return boolean [has a loaded character; no error log when not, e.g. still on the loading screen]
Bridge.Framework.isPlayerLoaded = function(playerId)
    return playerId ~= nil and ESX.GetPlayerFromId(playerId) ~= nil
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

    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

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

    local xPlayer = ESX.GetPlayerFromIdentifier(uniqueId)
    if not xPlayer then
        return nil
    end

    return xPlayer.source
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

    local xPlayer = ESX.GetPlayerFromIdentifier(uniqueId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with Unique ID: %s\nInvoker: %s'):format(uniqueId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    return xPlayer
end

--@param citizenId: string [example '123456789']
--@return playerData: table [offline player data]
Bridge.Framework.getOfflinePlayerByCitizenId = function(citizenId)
    return MySQL.single.await('SELECT * FROM users WHERE '..Config.FrameworkUniqueId['esx']..' = ?', {citizenId})
end

--@param identifier: string [example 'steam:110000112345678']
--@return playerData: table [offline player data]
Bridge.Framework.getOfflinePlayerByUniqueId = function(identifier)
    return MySQL.single.await('SELECT * FROM users WHERE identifier = ?', {identifier})
end

--@param playerId: number|string [existing player id or unique identifier]
--@return uniqueId: string [example 'char1:123456', for esx it will be identifier, for qb/qbox it will be citizenid]
Bridge.Framework.getUniqueId = function(playerId, isCitizenId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    if isCitizenId then
        local citizenId = xPlayer[Config.FrameworkUniqueId['esx']]
        if not citizenId then
            local row = MySQL.single.await('SELECT '..Config.FrameworkUniqueId['esx']..' FROM users WHERE identifier = ?', {xPlayer.identifier})
            if row and row[Config.FrameworkUniqueId['esx']] then
                return row[Config.FrameworkUniqueId['esx']]
            end
        else
            return citizenId
        end
    end

    return xPlayer.identifier
end

--@param plate: string [vehicle plate]
--@return vehicleData: table [vehicle data from database]
Bridge.Framework.getVehicleByPlate = function(plate)
    local result = MySQL.single.await('SELECT * FROM owned_vehicles WHERE plate = ?', {plate})
    return result
end

--@param plate: string [vehicle plate]
--@return { owner: string, props: string, plate: string, model: string|number }|nil
-- Normalized owned-vehicle data, framework agnostic. Returns nil when the plate is not owned.
-- `props` is the raw vehicle-properties JSON string as stored by the framework.
Bridge.Framework.getOwnedVehicle = function(plate)
    if not plate then return nil end

    local row = MySQL.single.await('SELECT owner, vehicle, plate FROM owned_vehicles WHERE plate = ?', {plate})
    if not row then return nil end

    return {
        owner = row.owner,
        props = row.vehicle,
        plate = row.plate,
        model = nil
    }
end

--@param plate: string [vehicle plate]
--@param impounded: boolean [true to mark as impounded, false to release back to the owner]
--@return boolean [true if a row was updated]
-- ESX owned_vehicles has no dedicated impound column, so we toggle `stored`
-- (0 = out of garage / impounded, 1 = back in garage / released).
Bridge.Framework.setVehicleImpounded = function(plate, impounded)
    if not plate then return false end

    local affected = MySQL.update.await('UPDATE owned_vehicles SET stored = ? WHERE plate = ?', {impounded and 0 or 1, plate})
    return (affected or 0) > 0
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { name: string, label: string, grade: number, grade_name: string, grade_label: string }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getPlayerJob = function(playerId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s'):format(playerId))
        end
        return nil
    end

    return {
        name = xPlayer.job?.name or 'unemployed',
        label = xPlayer.job?.label or 'Unemployed',
        grade = xPlayer.job?.grade or 0,
        grade_name = xPlayer.job?.grade_name or 'unemployed',
        grade_label = xPlayer.job?.grade_label or 'Unemployed'
    }
end

local identityCache = {}
local function getUsersRow(identifier)
    local cached = identityCache[identifier]
    if not cached then
        local row = MySQL.single.await('SELECT firstname, lastname, dateofbirth, sex FROM users WHERE identifier = ?', { identifier })
        cached = row or {}
        identityCache[identifier] = cached
    end
    return cached
end

local function resolveIdentity(xPlayer)
    local firstName = xPlayer.get and (xPlayer.get('firstName') or xPlayer.get('firstname'))
    local lastName  = xPlayer.get and (xPlayer.get('lastName') or xPlayer.get('lastname'))

    local vars = xPlayer.variables
    if vars then
        firstName = firstName or vars.firstName or vars.firstname
        lastName  = lastName or vars.lastName or vars.lastname
    end

    if firstName and lastName then return firstName, lastName end

    local row = getUsersRow(xPlayer.identifier)
    return firstName or row.firstname, lastName or row.lastname
end

--@param playerId: number|string [existing player id or unique identifier]
--@param separate: boolean [if true, returns firstname and lastname separately]
--@return name: string [example 'John Doe'] or firstname, lastname: string
Bridge.Framework.getPlayerName = function(playerId, separate)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    local firstName, lastName = resolveIdentity(xPlayer)
    if not firstName and not lastName then
        -- Last resort: account name, so callers never receive/format nils
        firstName = (xPlayer.getName and xPlayer.getName()) or GetPlayerName(xPlayer.source) or 'Unknown'
        lastName = ''
    end
    firstName = firstName or ''
    lastName = lastName or ''

    if separate then
        return firstName, lastName
    end

    return (('%s %s'):format(firstName, lastName):gsub('%s+$', ''))
end

--@param playerId: number|string [existing player id or unique identifier]
--@return dob: string|nil [the player's date of birth]
Bridge.Framework.getPlayerDob = function(playerId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then return nil end

    local dob = xPlayer.get and xPlayer.get('dateofbirth')
    if dob == nil and xPlayer.variables then
        dob = xPlayer.variables.dateofbirth
    end
    if dob == nil then
        dob = getUsersRow(xPlayer.identifier).dateofbirth
    end
    return dob
end

--@param playerId: number|string [existing player id or unique identifier]
--@return gender: 'male'|'female'|nil [the player's gender from character data]
Bridge.Framework.getPlayerGender = function(playerId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then return nil end

    local sex = xPlayer.get and xPlayer.get('sex')
    if sex == nil and xPlayer.variables then
        sex = xPlayer.variables.sex
    end
    if sex == nil then
        sex = getUsersRow(xPlayer.identifier).sex
    end
    if sex == nil then return nil end

    sex = tostring(sex):lower()
    return (sex == 'f' or sex == 'female' or sex == '1') and 'female' or 'male'
end

--@param playerId: number|string [existing player id or unique identifier]
--@return { money: number, bank: number, black_money: number }
-- If playerId is a number, it fetches by ID; if it's a string, it fetches by identifier
Bridge.Framework.getMoney = function(playerId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return nil
    end

    return {
        money = xPlayer.getAccount('money')?.money or 0,
        bank = xPlayer.getAccount('bank')?.money or 0,
        black_money = xPlayer.getAccount('black_money')?.money or 0
    }
end

lib.callback.register('p_bridge/server/framework/getMoney', Bridge.Framework.getMoney)

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.removeMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        if Config.Debug then
            lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        end
        return false
    end

    -- ESX has no 'cash' account; callers use the shared 'cash'/'bank' naming
    xPlayer.removeAccountMoney(account == 'cash' and 'money' or account, amount)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param account: string [account type, e.g., 'money', 'bank', 'black_money']
--@param amount: number [amount to add]
--@return boolean [true if money was added successfully, false otherwise]
Bridge.Framework.addMoney = function(playerId, account, amount)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    -- ESX has no 'cash' account; callers use the shared 'cash'/'bank' naming
    xPlayer.addAccountMoney(account == 'cash' and 'money' or account, amount)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if player has the license, false otherwise]
Bridge.Framework.checkPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    local row = MySQL.single.await('SELECT * FROM user_licenses WHERE owner = ? and type = ?', {xPlayer.identifier, license})
    return row and true or false
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been added, false if not]
Bridge.Framework.addPlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    MySQL.insert.await('INSERT INTO user_licenses (owner, type) VALUES (?, ?)', {xPlayer.identifier, license})
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param license: string [license type, e.g., 'driver', 'weapon']
--@return boolean [true if license has been removed, false if not]
Bridge.Framework.removePlayerLicense = function(playerId, license)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    MySQL.query.await('DELETE FROM user_licenses WHERE owner = ? AND type = ?', {xPlayer.identifier, license})
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param key: string [metadata key, e.g., 'callsign']
--@param value: any [metadata value]
--@return boolean [true if metadata has been set, false if not]
Bridge.Framework.setPlayerMetadata = function(playerId, key, value)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    if not xPlayer.setMeta then
        lib.print.error(('xPlayer.setMeta is not available on this ESX version\nInvoker: %s'):format(GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    xPlayer.setMeta(key, value)
    return true
end

--@param playerId: number|string [existing player id or unique identifier]
--@param requiredGroups: table [list of required groups]
Bridge.Framework.checkPermissions = function(playerId, requiredGroups)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then
        lib.print.error(('No player found with ID: %s\nInvoker: %s'):format(playerId, GetInvokingResource() or GetCurrentResourceName()))
        return false
    end

    if requiredGroups[xPlayer.getGroup()] then
        return true
    end

    return false
end

lib.callback.register('p_bridge/server/framework/checkPermissions', Bridge.Framework.checkPermissions)

--@param itemName: string [name of the item to register]
--@param itemFunction: function [function to execute when the item is used]
Bridge.Framework.registerItem = function(itemName, itemFunction)
    ESX.RegisterUsableItem(itemName, itemFunction)
end

--@param playerId: number|string [existing player id or unique identifier]
--@return licenses: { name: string, label: string }[] [every license the player holds]
Bridge.Framework.getPlayerLicenses = function(playerId)
    local xPlayer = type(playerId) == 'number' and ESX.GetPlayerFromId(playerId) or ESX.GetPlayerFromIdentifier(playerId)
    if not xPlayer then return {} end

    local rows = MySQL.query.await([[
        SELECT ul.type AS name, COALESCE(l.label, ul.type) AS label
        FROM user_licenses ul LEFT JOIN licenses l ON l.type = ul.type
        WHERE ul.owner = ?
    ]], { xPlayer.identifier }) or {}
    return rows
end


-- Characters (multicharacter). ESX keeps every character as its own `users` row whose identifier
-- is '<prefix><slot>:<license>' (es_extended in multichar mode); creating and loading both go
-- through esx:onPlayerJoined like esx_multicharacter does.

local CHAR_PREFIX = 'char'
local DATE_FORMAT = 'DD/MM/YYYY' -- users.dateofbirth, as esx_identity writes it

local function charLicense(playerId)
    local ok, license = pcall(ESX.GetIdentifier, playerId)
    return ok and license or nil
end

local function ownsCharacter(playerId, charId)
    local license = charLicense(playerId)
    return type(charId) == 'string' and license ~= nil
        and charId:match(('^%s%%d+:(.+)$'):format(CHAR_PREFIX)) == license
end

-- 'DD/MM/YYYY' | 'MM/DD/YYYY' | 'YYYY-MM-DD' -> 'YYYY-MM-DD'
local function isoDate(value)
    if type(value) ~= 'string' then return nil end
    local y, m, d = value:match('^(%d%d%d%d)-(%d%d?)-(%d%d?)')
    if y then return ('%04d-%02d-%02d'):format(y, m, d) end
    local a, b, year = value:match('^(%d%d?)[/.-](%d%d?)[/.-](%d%d%d%d)')
    if not a then return nil end
    local day, month = tonumber(a), tonumber(b)
    if DATE_FORMAT:sub(1, 2) == 'MM' or month > 12 then day, month = month, day end
    return ('%04d-%02d-%02d'):format(year, month, day)
end

local function esxDate(iso)
    local y, m, d = tostring(iso):match('^(%d%d%d%d)-(%d%d)-(%d%d)$')
    if not y then return iso end
    return (DATE_FORMAT:gsub('DD', d):gsub('MM', m):gsub('YYYY', y))
end

local function waitForPlayer(playerId, loaded, timeout)
    local deadline = GetGameTimer() + (timeout or 15000)
    while (ESX.GetPlayerFromId(playerId) ~= nil) ~= loaded do
        if GetGameTimer() > deadline then return false end
        Wait(50)
    end
    return true
end

--@param playerId: number [player server id]
--@return characters: { id: string, slot: number, firstName: string, lastName: string, dob: string|nil, gender: 'male'|'female', job: { label: string, grade: string }, cash: number, bank: number, stateId: string|nil, playtime: number|nil, lastPlayed: number|nil, disabled: boolean }[]
Bridge.Framework.getCharacters = function(playerId)
    local license = charLicense(playerId)
    if not license then return {} end

    local rows = MySQL.query.await('SELECT * FROM `users` WHERE `identifier` LIKE ?', { ('%s%%:%s'):format(CHAR_PREFIX, license) }) or {}
    local jobs = ESX.GetJobs() or {}
    local characters = {}
    for _, row in ipairs(rows) do
        local slot = tonumber(row.identifier:match(('^%s(%%d+):'):format(CHAR_PREFIX)))
        if slot and row.identifier:sub(-#license) == license then
            local accounts = row.accounts and json.decode(row.accounts) or {}
            local metadata = row.metadata and json.decode(row.metadata) or {}
            local job, grade = jobs[row.job], nil
            if job and job.grades then grade = job.grades[tostring(row.job_grade)] end
            characters[#characters + 1] = {
                id = row.identifier,
                slot = slot,
                firstName = row.firstname or '',
                lastName = row.lastname or '',
                dob = isoDate(row.dateofbirth),
                gender = (row.sex == 'f' or row.sex == 'F') and 'female' or 'male',
                job = {
                    label = job and job.label or row.job or 'Unemployed',
                    grade = (grade and row.job ~= 'unemployed') and grade.label or '',
                },
                cash = accounts.money or 0,
                bank = accounts.bank or 0,
                stateId = row.ssn,
                playtime = metadata.lastPlaytime and math.floor(metadata.lastPlaytime / 60) or nil,
                lastPlayed = row.last_seen or row.updated_at or nil,
                disabled = row.disabled == true or row.disabled == 1 or row.disabled == '1',
            }
        end
    end
    table.sort(characters, function(a, b) return a.slot < b.slot end)
    return characters
end

--@param playerId: number [player server id]
--@param charId: string [unique id from getCharacters]
--@return boolean [true once the character is loaded]
Bridge.Framework.loginCharacter = function(playerId, charId)
    if not ownsCharacter(playerId, charId) or ESX.GetPlayerFromId(playerId) then return false end
    if ESX.GetPlayerFromIdentifier(charId) then return false end -- same character online twice
    TriggerEvent('esx:onPlayerJoined', playerId, charId:match('^([^:]+):'))
    return waitForPlayer(playerId, true)
end

--@param playerId: number [player server id]
--@param slot: number [character slot]
--@param data: { firstName: string, lastName: string, dob: string, gender: 'male'|'female', height: number|nil, nationality: string|nil, backstory: string|nil }
--@return charId: string|nil [unique id of the new, loaded character]
Bridge.Framework.createCharacter = function(playerId, slot, data)
    local license = charLicense(playerId)
    slot = tonumber(slot)
    if not license or not slot or ESX.GetPlayerFromId(playerId) then return nil end
    local charId = ('%s%d:%s'):format(CHAR_PREFIX, slot, license)
    if MySQL.scalar.await('SELECT 1 FROM `users` WHERE `identifier` = ?', { charId }) then return nil end

    TriggerEvent('esx:onPlayerJoined', playerId, ('%s%d'):format(CHAR_PREFIX, slot), {
        firstname = data.firstName,
        lastname = data.lastName,
        dateofbirth = esxDate(data.dob),
        sex = data.gender == 'female' and 'f' or 'm',
        height = tonumber(data.height) or 175,
    })
    return waitForPlayer(playerId, true) and charId or nil
end

local charTables = nil

-- Every table with an `identifier` / `owner` text column holds character data; deleting a
-- character clears them all, like esx_multicharacter does.
local function characterTables()
    if charTables then return charTables end
    charTables = {}
    local rows = MySQL.query.await([[
        SELECT TABLE_NAME, COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND DATA_TYPE = 'varchar' AND COLUMN_NAME IN ('identifier', 'owner')
    ]]) or {}
    for _, row in ipairs(rows) do charTables[#charTables + 1] = { table = row.TABLE_NAME, column = row.COLUMN_NAME } end
    return charTables
end

--@param playerId: number [player server id]
--@param charId: string [unique id from getCharacters]
--@return boolean [true if the character and its data were deleted]
Bridge.Framework.deleteCharacter = function(playerId, charId)
    if not ownsCharacter(playerId, charId) or ESX.GetPlayerFromIdentifier(charId) then return false end
    local queries = {}
    for _, entry in ipairs(characterTables()) do
        queries[#queries + 1] = { query = ('DELETE FROM `%s` WHERE `%s` = ?'):format(entry.table, entry.column), values = { charId } }
    end
    return MySQL.transaction.await(queries) and true or false
end

--@param playerId: number [player server id]
--@return boolean [true once the character is saved and unloaded]
Bridge.Framework.logoutCharacter = function(playerId)
    if not ESX.GetPlayerFromId(playerId) then return true end
    TriggerEvent('esx:playerLogout', playerId)
    return waitForPlayer(playerId, false)
end

--@param playerId: number [player server id]
--@return position: { x: number, y: number, z: number, w: number }|nil [where the loaded character was last saved]
Bridge.Framework.getLastPosition = function(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    local coords = xPlayer and xPlayer.coords
    if type(coords) ~= 'table' or not coords.x then return nil end
    return { x = coords.x, y = coords.y, z = coords.z, w = coords.heading or coords.w or 0.0 }
end

Bridge.Framework.name = 'esx'

-- ===== jobs and statuses (also used by p_restaurants) ==========================

--@param jobName: string [job name]
--@return members: { { identifier: string, name: string, grade: number } } [every character on the job, online or not]
Bridge.Framework.getJobMembers = function(jobName)
    local out = {}
    local rows = MySQL.query.await('SELECT identifier, firstname, lastname, job_grade FROM users WHERE job = ?', { jobName }) or {}
    for i = 1, #rows do
        local row = rows[i]
        out[#out + 1] = { identifier = row.identifier, name = ('%s %s'):format(row.firstname or '', row.lastname or ''), grade = tonumber(row.job_grade) or 0 }
    end
    return out
end

--@param playerId: number [existing player id]
--@param statuses: { [string]: number } [percent of a full bar to add, e.g. { hunger = 20, thirst = 10 }]
--@return boolean
Bridge.Framework.addStatus = function(playerId, statuses)
    if type(statuses) ~= 'table' then return false end
    for name, value in pairs(statuses) do
        if tonumber(value) and value > 0 then TriggerClientEvent('esx_status:add', playerId, name, math.floor(value * 10000)) end
    end
    return true
end
