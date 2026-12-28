-- /pdiag: everything support asks for first, in one text (admins only). No keys, no player data.
local LISTS = {
    { 'Framework', { 'es_extended', 'qbx_core', 'qb-core', 'ox_core', 'ND_Core' } },
    { 'Inventory', { 'one_inventory', 'ox_inventory', 'qb-inventory', 'ps-inventory', 'qs-inventory', 'tgiann-inventory', 'codem-inventory', 'core_inventory', 'ak47_inventory', 'ak47_qb_inventory', 'origen_inventory', 'jaksam_inventory', 'hex_4_inventory', 'jpr-inventory', 'S-inventory' } },
    { 'Target', { 'ox_target', 'qb-target' } },
    { 'Libraries', { 'ox_lib', 'oxmysql' } },
}
local errors = {}

-- the last script errors of our resources, as the server console shows them
if RegisterConsoleListener then
    RegisterConsoleListener(function(_, message)
        if type(message) ~= 'string' or not message:find('SCRIPT ERROR', 1, true) or not message:find('@?p_[%w_]+/') then return end
        local text = message:gsub('%^%d', ''):gsub('%s+', ' '):sub(1, 300)
        if errors[#errors] == text then return end
        errors[#errors + 1] = text
        if #errors > 8 then table.remove(errors, 1) end
    end)
end

local function version(resource)
    return GetResourceMetadata(resource, 'version', 0) or '?'
end

local function report()
    local out = { '```', ('Server: %s'):format(GetConvar('version', '?')), ('Game build: %s'):format(GetConvar('sv_enforceGameBuild', 'default')) }
    for _, list in ipairs(LISTS) do
        local found = {}
        for _, name in ipairs(list[2]) do
            if GetResourceState(name) == 'started' then found[#found + 1] = ('%s %s'):format(name, version(name)) end
        end
        out[#out + 1] = ('%s: %s'):format(list[1], #found > 0 and table.concat(found, ', ') or 'none found')
    end
    out[#out + 1] = ('Bridge config: framework %s, inventory %s, target %s, language %s'):format(Config.Framework, Config.Inventory, Config.Target, Config.Language)

    local scripts = {}
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        if name and name:find('^p_') and GetResourceState(name) ~= 'missing' then
            scripts[#scripts + 1] = ('%s %s%s'):format(name, version(name), GetResourceState(name) == 'started' and '' or ' (' .. GetResourceState(name) .. ')')
        end
    end
    table.sort(scripts)
    out[#out + 1] = 'Scripts: ' .. table.concat(scripts, ', ')
    out[#out + 1] = #errors > 0 and ('Last errors:\n' .. table.concat(errors, '\n')) or 'Last errors: none since the server started'
    out[#out + 1] = '```'
    return table.concat(out, '\n')
end

lib.addCommand('pdiag', { help = 'Copy server info for pScripts support', restricted = 'group.admin' }, function(source)
    local text = report()
    if source == 0 then return print(text) end
    TriggerClientEvent('p_bridge/client/diag', source, text)
end)
