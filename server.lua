local core = exports['rsg-core']:GetCoreObject()
local sessions = {}
local serial = 0

local function stop(src)
    if not sessions[src] then return end
    sessions[src] = nil
    TriggerClientEvent('msk_guitar:stop', -1, src)
end

core.Functions.CreateUseableItem(Config.item, function(src)
    if sessions[src] then
        stop(src)
    else
        TriggerClientEvent('msk_guitar:menu', src)
    end
end)

RegisterNetEvent('msk_guitar:start', function(index, gender)
    local src = source
    if sessions[src] or type(index) ~= 'number' then return end
    local song = Config.songs[index]
    local player = core.Functions.GetPlayer(src)
    if not song or not player or not exports['rsg-inventory']:GetItemByName(src, Config.item) then
        TriggerClientEvent('msk_guitar:stop', src, src)
        return
    end
    if gender ~= 'male' and gender ~= 'female' then return end
    if not song[gender] then
        TriggerClientEvent('msk_guitar:stop', src, src)
        return
    end
    serial = serial + 1
    local session = { id = serial, index = index, gender = gender, started = os.time() }
    sessions[src] = session
    TriggerClientEvent('msk_guitar:play', -1, src, session, 0)
end)

RegisterNetEvent('msk_guitar:stop', function() stop(source) end)
AddEventHandler('playerDropped', function() stop(source) end)
RegisterNetEvent('msk_guitar:sync', function()
    local src = source
    for owner, session in pairs(sessions) do
        TriggerClientEvent('msk_guitar:play', src, owner, session, os.time() - session.started)
    end
end)

CreateThread(function()
    while true do
        Wait(2000)
        for src in pairs(sessions) do
            if not core.Functions.GetPlayer(src) or not exports['rsg-inventory']:GetItemByName(src, Config.item) then
                stop(src)
            end
        end
    end
end)