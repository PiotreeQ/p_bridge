if (Config.Framework == 'auto' and not checkResource('es_extended')) or (Config.Framework ~= 'auto' and Config.Framework ~= 'esx') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Vehicles] Loaded: ESX (owned_vehicles)')
end

Bridge.Vehicles = {}
Bridge.Vehicles.tableName = 'owned_vehicles'

local EXTRA_COLUMNS = {
    { name = 'garage_id', definition = 'VARCHAR(64) NULL DEFAULT NULL' },
    { name = 'nickname', definition = 'VARCHAR(64) NULL DEFAULT NULL' },
    { name = 'favorite', definition = 'TINYINT(1) NOT NULL DEFAULT 0' },
    { name = 'mileage', definition = 'FLOAT NOT NULL DEFAULT 0' },
    { name = 'impound_data', definition = 'LONGTEXT NULL DEFAULT NULL' },
}

local function columnExists(column)
    local count = MySQL.scalar.await(
        'SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?',
        { Bridge.Vehicles.tableName, column }
    )
    return (count or 0) > 0
end

Bridge.Vehicles.ensureSchema = function()
    for _, col in ipairs(EXTRA_COLUMNS) do
        if not columnExists(col.name) then
            MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s'):format(Bridge.Vehicles.tableName, col.name, col.definition))
        end
    end
end

CreateThread(function()
    Bridge.Vehicles.ensureSchema()
end)

local function trim(value)
    return (value or ''):match('^%s*(.-)%s*$')
end

-- Plate lookups: `plate` = ? uses the table's index and reads one row. TRIM(`plate`) = ? cannot
-- use it and reads the whole table - on a big server tens of thousands of rows on every lookup
-- and every update (an UPDATE also locks the rows it reads). So TRIM is only a fallback, and only
-- while the table holds a plate stored with spaces around it (older shops saved GTA's padded
-- 8-character plate as is); that is checked at start and every 10 minutes.
local paddedPlates = true

local function ensurePlateIndex()
    local tableName = Bridge.Vehicles.tableName
    local indexed = MySQL.scalar.await(
        'SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ? AND SEQ_IN_INDEX = 1',
        { tableName, 'plate' }
    )
    if (indexed or 0) == 0 then
        MySQL.query.await(('ALTER TABLE `%s` ADD INDEX `p_bridge_plate` (`plate`)'):format(tableName))
    end
end

CreateThread(function()
    local ok, err = pcall(ensurePlateIndex)
    if not ok then lib.print.warn(('[Vehicles] Could not check the plate index: %s'):format(err)) end
    while true do
        local padded = MySQL.scalar.await(('SELECT 1 FROM `%s` WHERE `plate` <> TRIM(`plate`) LIMIT 1'):format(Bridge.Vehicles.tableName))
        paddedPlates = padded ~= nil
        Wait(600000)
    end
end)

--- Runs `sql` (its plate condition written as %s, the plate its last parameter) on the index; the
--- TRIM() form only when that finds nothing and the table has padded plates
local function byPlate(run, sql, params)
    local result = run(sql:format('`plate` = ?'), params)
    if paddedPlates and (result == nil or result == 0) then
        result = run(sql:format('TRIM(`plate`) = ?'), params)
    end
    return result
end

local function decodeJson(value)
    if type(value) ~= 'string' or value == '' then return nil end
    local ok, decoded = pcall(json.decode, value)
    return ok and decoded or nil
end

local function toPercent(health)
    return math.max(0, math.min(100, math.floor((health or 1000) / 10)))
end

local function normalize(row)
    local props = decodeJson(row.vehicle) or {}
    local impound = decodeJson(row.impound_data)

    local state = 'out'
    if impound then
        state = 'impounded'
    elseif (row.stored or 0) == 1 then
        state = 'garaged'
    end

    return {
        plate = trim(row.plate),
        owner = row.owner,
        model = props.model,
        props = props,
        garage = row.garage_id,
        state = state,
        fuel = math.max(0, math.min(100, math.floor(props.fuelLevel or 100))),
        engine = toPercent(props.engineHealth),
        body = toPercent(props.bodyHealth),
        mileage = row.mileage or 0,
        nickname = row.nickname,
        favorite = (row.favorite or 0) == 1,
        impound = impound,
    }
end

Bridge.Vehicles.getPlayerVehicles = function(uniqueId)
    local rows = MySQL.query.await('SELECT * FROM `owned_vehicles` WHERE `owner` = ?', { uniqueId }) or {}
    local vehicles = {}
    for _, row in ipairs(rows) do
        vehicles[#vehicles + 1] = normalize(row)
    end
    return vehicles
end

Bridge.Vehicles.getVehicleByPlate = function(plate)
    local row = byPlate(MySQL.single.await, 'SELECT * FROM `owned_vehicles` WHERE %s', { trim(plate) })
    return row and normalize(row) or nil
end

Bridge.Vehicles.isOwner = function(uniqueId, plate)
    local owner = byPlate(MySQL.scalar.await, 'SELECT `owner` FROM `owned_vehicles` WHERE %s', { trim(plate) })
    return owner == uniqueId
end

Bridge.Vehicles.setStored = function(plate, garageId, props)
    if props then
        byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `stored` = 1, `garage_id` = ?, `vehicle` = ? WHERE %s', {
            garageId, json.encode(props), trim(plate),
        })
    else
        byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `stored` = 1, `garage_id` = ? WHERE %s', {
            garageId, trim(plate),
        })
    end
end

Bridge.Vehicles.setOut = function(plate)
    byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `stored` = 0 WHERE %s', { trim(plate) })
end

Bridge.Vehicles.saveProps = function(plate, props)
    byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `vehicle` = ? WHERE %s', { json.encode(props), trim(plate) })
end

Bridge.Vehicles.setNickname = function(plate, nickname)
    byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `nickname` = ? WHERE %s', { nickname, trim(plate) })
end

Bridge.Vehicles.setFavorite = function(plate, favorite)
    byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `favorite` = ? WHERE %s', { favorite and 1 or 0, trim(plate) })
end

Bridge.Vehicles.setMileage = function(plate, mileage)
    byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `mileage` = ? WHERE %s', { mileage, trim(plate) })
end

Bridge.Vehicles.transferOwner = function(plate, targetPlayerId)
    local uniqueId = Bridge.Framework.getUniqueId(targetPlayerId)
    if not uniqueId then return false end

    local affected = byPlate(MySQL.update.await,
        'UPDATE `owned_vehicles` SET `owner` = ?, `nickname` = NULL, `favorite` = 0 WHERE %s',
        { uniqueId, trim(plate) }
    )
    return (affected or 0) > 0
end

Bridge.Vehicles.setImpound = function(plate, impoundData)
    if impoundData then
        byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `impound_data` = ?, `stored` = 0 WHERE %s', {
            json.encode(impoundData), trim(plate),
        })
    else
        byPlate(MySQL.update.await, 'UPDATE `owned_vehicles` SET `impound_data` = NULL, `stored` = 1 WHERE %s', { trim(plate) })
    end
end

Bridge.Vehicles.getImpounded = function(uniqueId, location)
    local rows
    if uniqueId then
        rows = MySQL.query.await('SELECT * FROM `owned_vehicles` WHERE `impound_data` IS NOT NULL AND `owner` = ?', { uniqueId })
    else
        rows = MySQL.query.await('SELECT * FROM `owned_vehicles` WHERE `impound_data` IS NOT NULL')
    end

    local vehicles = {}
    for _, row in ipairs(rows or {}) do
        local vehicle = normalize(row)
        if not location or (vehicle.impound and vehicle.impound.location == location) then
            vehicles[#vehicles + 1] = vehicle
        end
    end
    return vehicles
end
