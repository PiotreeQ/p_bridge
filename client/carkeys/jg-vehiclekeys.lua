if (Config.CarKeys == 'auto' and not checkResource('jg-vehiclekeys')) or (Config.CarKeys ~= 'auto' and Config.CarKeys ~= 'jg-vehiclekeys') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[CarKeys] Loaded: jg-vehiclekeys')
end

Bridge.CarKeys = {}

--@param vehiclePlate: string [the plate of the vehicle]
--@param vehicleEntity: number [the entity ID of the vehicle]
Bridge.CarKeys.CreateKeys = function(vehiclePlate, vehicleEntity)
    local model = vehicleEntity and DoesEntityExist(vehicleEntity) and GetEntityModel(vehicleEntity) or nil
    exports['jg-vehiclekeys']:giveKeys(vehiclePlate, model)
end

--@param vehiclePlate: string [the plate of the vehicle]
Bridge.CarKeys.RemoveKeys = function(vehiclePlate)
    exports['jg-vehiclekeys']:removeKeys(vehiclePlate)
end
