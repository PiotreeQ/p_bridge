-- OSP Banking (osp-banking, beta). Has to stay above the ox_core checks: they stop this file.
-- The society slug in osp-banking has to be the same as the job name.
if (Config.Society == 'auto' and checkResource('osp-banking')) or Config.Society == 'osp-banking' then
    while not Bridge do
        Citizen.Wait(0)
    end

    if Config.Debug then
        lib.print.info('[Society] Loaded: osp-banking')
    end

    Bridge.Society = {}

    Bridge.Society.addMoney = function(playerId, jobName, amount)
        local result = exports['osp-banking']:AddSocietyFunds(jobName, amount, 'Society deposit')
        return result == true
    end

    Bridge.Society.removeMoney = function(playerId, jobName, amount)
        local result = exports['osp-banking']:RemoveSocietyFunds(jobName, amount, 'Society withdrawal')
        return result == true
    end

    Bridge.Society.getMoney = function(playerId, jobName)
        local balance = exports['osp-banking']:GetSocietyBalance(jobName)
        return tonumber(balance) or 0
    end
end

if (Config.Society == 'auto' and not checkResource('ox_core')) or (Config.Society ~= 'auto' and Config.Society ~= 'ox_core') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

-- under 'auto' a banking script that is also installed keeps the society accounts
if Config.Society == 'auto' and Bridge.Society then
    return
end

if Config.Debug then
    lib.print.info('[Society] Loaded: ox_core')
end

-- NOT BEEN ABLE TO TEST IT, CREATE PULL REQUEST IF THERE IS SOME ISSUES :)
-- ox_core group accounts: the group needs an account (`hasAccount` on the group in ox_groups).

local Ox = require '@ox_core.lib.init'

local function groupAccount(jobName)
    if type(jobName) ~= 'string' or jobName == '' then return nil end
    local ok, account = pcall(Ox.GetGroupAccount, jobName)
    return ok and account or nil
end

local function balanceOf(account)
    local ok, balance = pcall(function()
        return account.get and account.get('balance')
    end)
    balance = ok and tonumber(balance) or nil
    if balance == nil then
        ok, balance = pcall(function() return account.balance end)
        balance = ok and tonumber(balance) or nil
    end
    return balance
end

local function succeeded(result)
    if type(result) == 'table' then return result.success ~= false end
    return result ~= false
end

Bridge.Society = {}

Bridge.Society.addMoney = function(playerId, jobName, amount)
    local account = groupAccount(jobName)
    if not account then return false end
    local ok, result = pcall(function() return account.addBalance({ amount = amount, message = 'Society deposit' }) end)
    return ok and succeeded(result)
end

Bridge.Society.removeMoney = function(playerId, jobName, amount)
    local account = groupAccount(jobName)
    if not account then return false end
    local ok, result = pcall(function() return account.removeBalance({ amount = amount, message = 'Society withdrawal', overdraw = false }) end)
    return ok and succeeded(result)
end

--@return balance: number|nil [nil when the group has no account]
Bridge.Society.getMoney = function(playerId, jobName)
    local account = groupAccount(jobName)
    if not account then return nil end
    return balanceOf(account)
end
