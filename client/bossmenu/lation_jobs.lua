if (Config.BossMenu == 'auto' and not checkResource('lation_jobs')) or (Config.BossMenu ~= 'auto' and Config.BossMenu ~= 'lation_jobs') then
    return
end

while not Bridge do
    Citizen.Wait(0)
end

if Config.Debug then
    lib.print.info('[BossMenu] Loaded: lation_jobs')
end

Bridge.BossMenu = {}

Bridge.BossMenu.openMenu = function()
    local playerJob = Bridge.Framework.fetchPlayerJob()
    -- without a job name lation_jobs opens the first job the player runs
    exports['lation_jobs']:openBoss(playerJob and playerJob.name or nil)
end
