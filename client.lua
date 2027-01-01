local sessions = {}
local localId = GetPlayerServerId(PlayerId())
local menu = 'msk_guitar_songs'

local function status(hash, ped)
    local result = Citizen.InvokeNative(hash, ped, Citizen.ResultAsInteger())
    return result == 1 or result == true
end

local function blocked(ped, shortHop)
    local _, weapon = GetCurrentPedWeapon(ped, true, 0, true)
    local mount = GetMount(ped)
    local mover = mount ~= 0 and mount or ped
    local speed = GetEntitySpeed(mover)
    local reason
    if IsPedDeadOrDying(ped, false) then reason = 'dead'
    elseif status(0x59643424B68D52B5, ped) then reason = 'climbing'
    elseif not shortHop and IsPedFalling(ped) then reason = 'falling'
    elseif status(0x3AA24CCC0D451379, ped) or status(0x42429C674B61238B, ped) then reason = 'restrained'
    elseif IsPedRagdoll(ped) then reason = 'Ragdoll'
    elseif IsPedSwimming(ped) then reason = 'swimming'
    elseif IsPedSprinting(mover) then reason = 'Sprint'
    elseif IsPedRunning(mover) then reason = mount ~= 0 and 'galloping' or 'running'
    elseif weapon and weapon ~= joaat('WEAPON_UNARMED') then reason = 'weapon ' .. weapon end
    return reason, speed, mount ~= 0 and 'Horseback' or 'On foot'
end

local function clear(owner)
    local state = sessions[owner]
    if not state then return end
    sessions[owner] = nil
    if state.editing then lib.hideTextUI() end
    if state.reference and DoesEntityExist(state.reference) then DeleteEntity(state.reference) end
    if state.object and DoesEntityExist(state.object) then DeleteEntity(state.object) end
    if state.dict then
        StopAnimTask(state.ped, state.dict, Config.clip, 2.0)
        RemoveAnimDict(state.dict)
    end
    if state.sound and exports.xsound:soundExists(state.sound) then
        exports.xsound:Destroy(state.sound)
    end
end

local function finish(state, message)
    if sessions[localId] ~= state then return end
    clear(localId)
    TriggerServerEvent('msk_guitar:stop')
    if message then lib.notify({description = message, type = 'error'}) end
end

RegisterNetEvent('msk_guitar:menu', function()
    localId = GetPlayerServerId(PlayerId())
    if sessions[localId] then return end
    local gender = IsPedMale(PlayerPedId()) and 'male' or 'female'
    local options = {}
    for index, song in ipairs(Config.songs) do
        if song[gender] then
            options[#options + 1] = {
                title = song.artist .. ' - ' .. song.label,
                onSelect = function()
                    if blocked(PlayerPedId()) then
                        lib.notify({description = 'Holster your weapon and slow down to play.', type = 'error'})
                        return
                    end
                    TriggerServerEvent('msk_guitar:start', index, gender)
                end
            }
        end
    end
    table.sort(options, function(a, b)
        return a.title:lower() < b.title:lower()
    end)
    if #options == 0 then
        lib.notify({description = 'No songs are available for this character. Check the song list in config.lua.', type = 'inform'})
        return
    end
    lib.registerContext({id = menu, title = 'Guitar', options = options})
    lib.showContext(menu)
end)

local function attachGuitar(state)
    local o, r = Config.poses[state.gender].offset, Config.poses[state.gender].rotation
    AttachEntityToEntity(state.object, state.ped, state.bone, o.x, o.y, o.z, r.x, r.y, r.z,
        false, false, false, false, 2, true, false, false)
end

RegisterCommand('guitarpos', function(_, args)
    if not Config.editPosition then return end
    local state = sessions[localId]
    if not state or not state.object or not DoesEntityExist(state.object) then
        print('[msk_guitar] Equip the guitar first.')
        return
    end
    if #args > 0 then
        local values = {}
        for i = 1, 6 do
            local value = tonumber(args[i])
            if not value or math.abs(value) > (i <= 3 and 1 or 360) or #args ~= 6 then
                print('[msk_guitar] guitarpos X Y Z RX RY RZ (metres and degrees)')
                return
            end
            values[i] = value
        end
        Config.poses[state.gender].offset = vector3(values[1], values[2], values[3])
        Config.poses[state.gender].rotation = vector3(values[4], values[5], values[6])
        attachGuitar(state)
    end
    local o, r = Config.poses[state.gender].offset, Config.poses[state.gender].rotation
    print(('offset = vector3(%.3f, %.3f, %.3f), rotation = vector3(%.1f, %.1f, %.1f),'):format(
        o.x, o.y, o.z, r.x, r.y, r.z))
end)

-- The invisible reference has zero offset on the same spine bone.
-- Convert the edited instrument transform into that local frame.
local function readGuitarPose(state, reference, object)
    local f, r, u = GetEntityMatrix(reference)
    local forward, right, up = GetEntityMatrix(object)
    local pos = GetEntityCoords(object)
    local offset = GetOffsetFromEntityGivenWorldCoords(reference, pos.x, pos.y, pos.z)
    local pitch = math.asin(math.max(-1, math.min(1, forward.z * u.z + forward.y * u.y + forward.x * u.x)))
    local yaw = math.atan(-(forward.x * r.x + forward.y * r.y + forward.z * r.z),
        forward.x * f.x + forward.y * f.y + forward.z * f.z)
    local roll = math.atan(-(right.x * u.x + right.y * u.y + right.z * u.z),
        up.x * u.x + up.y * u.y + up.z * u.z)
    Config.poses[state.gender].offset = offset
    Config.poses[state.gender].rotation = vector3(math.deg(pitch), math.deg(roll), math.deg(yaw))
end

local controls = {
    left = 0xA65EBAB4, right = 0xDEB34313, up = 0x6319DB71, down = 0x05CA7C52,
    higher = 0xCC1075A7, lower = 0xFD0F0C2C, rotate = 0x8FFC75D6, fine = 0xDB096B85,
    accept = 0xC7B5340A, cancel = 0x156F7119
}

local function held(key)
    return IsDisabledControlPressed(0, key) and 1 or 0
end

-- Rotate around a world axis regardless of the current guitar pose.
local function rotateVector(v, axis, angle)
    local c, s = math.cos(angle), math.sin(angle)
    local perpendicular = vector3(
        axis.y * v.z - axis.z * v.y,
        axis.z * v.x - axis.x * v.z,
        axis.x * v.y - axis.y * v.x)
    local projection = axis.x * v.x + axis.y * v.y + axis.z * v.z
    return v * c + perpendicular * s + axis * (projection * (1.0 - c))
end

local function editGuitar(state)
    local object = state.object
    local pos = GetEntityCoords(object)
    local forward, right, up = GetEntityMatrix(object)
    FreezeEntityPosition(object, true)
    lib.showTextUI('Arrows + wheel: move | Shift + arrows: rotate | Shift + wheel: tilt | Ctrl: fine | Enter: apply | Backspace: cancel')
    while sessions[localId] == state do
        for _, key in pairs(controls) do DisableControlAction(0, key, true) end
        if IsDisabledControlJustPressed(0, controls.accept) then return true end
        if IsDisabledControlJustPressed(0, controls.cancel) then return false end
        local x = held(controls.right) - held(controls.left)
        local y = held(controls.up) - held(controls.down)
        local wheel = (IsDisabledControlJustPressed(0, controls.higher) and 1 or 0)
            - (IsDisabledControlJustPressed(0, controls.lower) and 1 or 0)
        if x ~= 0 or y ~= 0 or wheel ~= 0 then
            local dt = math.min(GetFrameTime(), 0.05)
            local scale = held(controls.fine) == 1 and 0.2 or 1.0
            local cam = GetGameplayCamRot(2)
            local yaw, pitch = math.rad(cam.z), math.rad(cam.x)
            local side = vector3(math.cos(yaw), math.sin(yaw), 0.0)
            local ahead = vector3(-math.sin(yaw), math.cos(yaw), 0.0)
            local vertical = vector3(0.0, 0.0, 1.0)
            if held(controls.rotate) == 1 then
                local axis, angle = vertical, -x * dt * 75.0
                if wheel ~= 0 then
                    axis = ahead * math.cos(pitch) + vertical * math.sin(pitch)
                    angle = wheel * 5.0
                elseif y ~= 0 then
                    axis, angle = side, y * dt * 75.0
                end
                angle = math.rad(angle * scale)
                forward = rotateVector(forward, axis, angle)
                right = rotateVector(right, axis, angle)
                up = rotateVector(up, axis, angle)
                local rx = math.asin(math.max(-1, math.min(1, forward.z)))
                local ry = math.atan(-right.z, up.z)
                local rz = math.atan(-forward.x, forward.y)
                SetEntityRotation(object, math.deg(rx), math.deg(ry), math.deg(rz), 2, true)
            else
                pos = pos + ((side * x + ahead * y) * (0.25 * dt) + vertical * (wheel * 0.02)) * scale
                SetEntityCoordsNoOffset(object, pos.x, pos.y, pos.z, false, false, false)
            end
        end
        Wait(0)
    end
end

RegisterCommand('guitargizmo', function()
    if not Config.editPosition then return end
    local state = sessions[localId]
    if not state or not state.object or state.editing then return end
    if GetMount(state.ped) ~= 0 or GetEntitySpeed(state.ped) > 0.1 then
        print('[msk_guitar] Stand still on foot to adjust the guitar.')
        return
    end
    local object = state.object
    local pos = GetEntityCoords(object)
    local ref = CreateObject(GetEntityModel(object), pos.x, pos.y, pos.z, false, false, false, false)
    if not ref or ref == 0 then return end
    state.editing = true
    state.reference = ref
    SetEntityVisible(ref, false)
    SetEntityCollision(ref, false, false)
    AttachEntityToEntity(ref, state.ped, state.bone, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        false, false, false, false, 2, true, false, false)
    Citizen.InvokeNative(0x11CDABDC7783B2BC, state.ped, state.dict, Config.clip, 0.0)
    Citizen.InvokeNative(0xEAA885BA3CEA4E4A, state.ped, state.dict, Config.clip, 0.0)
    Wait(0)
    if sessions[localId] ~= state then return end
    DetachEntity(object, true, false)
    local ok, result = pcall(editGuitar, state)
    if sessions[localId] ~= state then return end
    lib.hideTextUI()
    FreezeEntityPosition(object, false)
    if ok and result then ok, result = pcall(readGuitarPose, state, ref, object) end
    if not ok then print('[msk_guitar] Gizmo: ' .. tostring(result)) end
    DeleteEntity(ref)
    state.reference = nil
    SetEntityCollision(object, false, false)
    attachGuitar(state)
    Citizen.InvokeNative(0xEAA885BA3CEA4E4A, state.ped, state.dict, Config.clip, 1.0)
    state.editing = false
    ExecuteCommand('guitarpos')
end)

local function perform(state)
    local ped = PlayerPedId()
    state.ped = ped
    local dict = 'ai_gestures@instruments@guitar@standing@' .. state.gender .. '@normal'
    local model = joaat(Config.model)
    RequestModel(model)
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) or not HasAnimDictLoaded(dict) do
        if sessions[localId] ~= state or blocked(ped) or GetGameTimer() >= deadline then
            SetModelAsNoLongerNeeded(model)
            RemoveAnimDict(dict)
            finish(state, 'Guitar mode cancelled or animation failed to load.')
            return
        end
        Wait(0)
    end
    state.dict = dict
    local bone = GetEntityBoneIndexByName(ped, Config.bone)
    if bone < 0 and Config.bone == 'SKEL_SPINE3' then bone = GetPedBoneIndex(ped, 14413) end
    if bone < 0 or GetAnimDuration(dict, Config.clip) <= 0 then
        SetModelAsNoLongerNeeded(model)
        finish(state, 'Missing animation clip or attachment bone. Check F8.')
        print('[msk_guitar] ' .. dict .. ' / ' .. Config.clip .. ' / bone=' .. bone)
        return
    end
    local pos = GetEntityCoords(ped)
    local object = CreateObject(model, pos.x, pos.y, pos.z, true, true, false, false)
    SetModelAsNoLongerNeeded(model)
    if not object or object == 0 then
        finish(state, 'Could not create the guitar prop.')
        return
    end
    state.object = object
    state.bone = bone
    SetEntityCollision(object, false, false)
    attachGuitar(state)
    -- RedM: AF_LOOPING | AF_UPPERBODY | AF_SECONDARY
    local function playClip()
        TaskPlayAnim(ped, dict, Config.clip, 2.0, -2.0, -1, 25, 0.0, false, 0, false, 0, false)
        return GetGameTimer()
    end
    local started = playClip()
    local resumeAt, airborneSince
    state.ready = true
    while sessions[localId] == state do
        local now = GetGameTimer()
        local airborne = GetMount(ped) == 0 and (IsEntityInAir(ped) or IsPedFalling(ped))
        if airborne then
            airborneSince = airborneSince or now
        else
            airborneSince = nil
        end
        local shortHop = airborneSince and now - airborneSince < 900
        local reason, speed, mode = blocked(ped, shortHop)
        -- Pause only the clip. Keep checking for equipped weapons.
        if shortHop or IsPedClimbing(ped) then
            resumeAt = now + 100
        elseif not state.editing and (IsControlPressed(0, 0xAC4BD4F1) or IsDisabledControlPressed(0, 0xAC4BD4F1)) then
            if not resumeAt then StopAnimTask(ped, dict, Config.clip, 4.0) end
            resumeAt = GetGameTimer() + 250
        elseif resumeAt and not reason and GetGameTimer() >= resumeAt then
            if not IsEntityPlayingAnim(ped, dict, Config.clip, 3) then started = playClip() end
            resumeAt = nil
        end
        local playing = IsEntityPlayingAnim(ped, dict, Config.clip, 3)
        if ped ~= PlayerPedId() then reason = 'character changed'
        elseif not DoesEntityExist(object) then reason = 'missing guitar'
        elseif not reason and not resumeAt and GetGameTimer() - started > 1000 and not playing then
            reason = 'clip interrupted'
        end
        if reason then
            if Config.debug then
                print(('[msk_guitar] Stopped | %s | %s | %.2f m/s | Clip active: %s | Elapsed: %d ms'):format(
                    reason, mode, speed, tostring(playing), GetGameTimer() - started))
            end
            finish(state)
            return
        end
        Wait(0)
    end
end

RegisterNetEvent('msk_guitar:stop', clear)
RegisterNetEvent('msk_guitar:play', function(owner, session, elapsed)
    if sessions[owner] and sessions[owner].id == session.id then return end
    clear(owner)
    local state = {id = session.id, gender = session.gender}
    sessions[owner] = state
    local song = Config.songs[session.index]
    local received = GetGameTimer()
    if owner == localId then CreateThread(function() perform(state) end) end
    CreateThread(function()
        local name = 'msk_guitar_' .. owner .. '_' .. session.id
        while sessions[owner] == state do
            local player = GetPlayerFromServerId(owner)
            local ped = player ~= -1 and GetPlayerPed(player)
            local pos = ped and DoesEntityExist(ped) and GetEntityCoords(ped)
            if pos and #(pos - GetEntityCoords(PlayerPedId())) < Config.distance + 5.0
                and (owner ~= localId or state.ready) then
                if not state.sound then
                    if exports.xsound:isPlayerInStreamerMode() then
                        if owner == localId then finish(state, 'Music is muted in streamer mode.') end
                        return
                    end
                    local url = song[session.gender]
                    if Config.debug then print(('[msk_guitar] Loading %s | %s | %s'):format(song.label, session.gender, url)) end
                    state.sound = name
                    state.playing = false
                    state.requested = GetGameTimer()
                    exports.xsound:PlayUrlPos(name, url, Config.volume, pos, false, {
                        onPlayStart = function()
                            if sessions[owner] ~= state or state.sound ~= name then return end
                            state.playing = true
                            if Config.debug then print('[msk_guitar] Playback started | ' .. name) end
                            local seconds = elapsed + math.floor((GetGameTimer() - received) / 1000)
                            if sessions[owner] == state and state.sound == name and seconds > 0 then
                                exports.xsound:setTimeStamp(name, seconds)
                            end
                        end,
                        onPlayEnd = function()
                            if sessions[owner] ~= state or state.sound ~= name then return end
                            if Config.debug then print('[msk_guitar] Playback ended | ' .. name) end
                            if owner == localId then
                                state.sound = nil
                                finish(state)
                            end
                        end
                    })
                    if exports.xsound:soundExists(name) then
                        exports.xsound:Distance(name, Config.distance)
                    end
                elseif not state.playing and GetGameTimer() - state.requested > 15000 then
                    print('[msk_guitar] Playback did not start | ' .. song[session.gender])
                    if owner == localId then finish(state, 'Music failed to start. Check F8 for details.') end
                    return
                elseif exports.xsound:soundExists(name) then
                    exports.xsound:Position(name, pos)
                end
            elseif state.sound then
                state.sound = nil
                if exports.xsound:soundExists(name) then exports.xsound:Destroy(name) end
            end
            Wait(200)
        end
    end)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if sessions[localId] then TriggerServerEvent('msk_guitar:stop') end
    for owner in pairs(sessions) do clear(owner) end
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(250) end
    localId = GetPlayerServerId(PlayerId())
    TriggerServerEvent('msk_guitar:sync')
end)