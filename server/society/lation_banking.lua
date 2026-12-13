if (Config.Society == 'auto' and not checkResource('lation_banking')) or (Config.Society ~= 'auto' and Config.Society ~= 'lation_banking') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[Society] Loaded: lation_banking')
end

Bridge.Society = {}

-- lation_banking takes whole amounts only (decimals are rounded down)
Bridge.Society.addMoney = function(playerId, jobName, amount)
    local success = exports['lation_banking']:AddAccountMoney(jobName, math.floor(tonumber(amount) or 0))
    return success == true
end

Bridge.Society.removeMoney = function(playerId, jobName, amount)
    local success = exports['lation_banking']:RemoveAccountMoney(jobName, math.floor(tonumber(amount) or 0))
    return success == true
end

Bridge.Society.getMoney = function(playerId, jobName)
    local money = exports['lation_banking']:GetAccountBalance(jobName)
    if money then
        return money
    end
    return 0
end
