-- ============================================================
--  Flare Hold Script - Client
--  G : allumer | H : éteindre | /flare : éteindre via chat
--  En voiture : actif seulement quand le joueur vise (bras sorti)
--  Synchronisé : les autres joueurs voient la flare
-- ============================================================

local FLARE_WEAPON    = `WEAPON_FLARE`
local ACTIVATE_KEY    = 47
local STOP_KEY        = 74
local LIGHT_DURATION  = 60000

local SMOKE_ASSET     = "core"
local SMOKE_NAME      = "exp_grd_flare"

local BONE_HAND_RIGHT = "BONETAG_R_HAND"
local BONE_HAND_LEFT  = "BONETAG_L_HAND"

local isFlareActive   = false
local ptfxSmoke       = nil
local flareRunning    = false
local isAiming        = false
local soundId         = -1

-- Effets distants : table indexée par server ID du joueur
-- { ptfx = handle, running = bool }
local remoteFlareFx   = {}

-- ================================================================
-- UTILITAIRES LOCAUX
-- ================================================================
local function isInVehicle()
    return IsPedInAnyVehicle(PlayerPedId(), false)
end

local function hasFlareInInventory()
    return HasPedGotWeapon(PlayerPedId(), FLARE_WEAPON, false)
end

local function isFlareSelected()
    return GetSelectedPedWeapon(PlayerPedId()) == FLARE_WEAPON
        and HasPedGotWeapon(PlayerPedId(), FLARE_WEAPON, false)
end

local function getHandBoneForPed(ped)
    if not IsPedInAnyVehicle(ped, false) then
        return BONE_HAND_RIGHT
    end
    local veh  = GetVehiclePedIsIn(ped, false)
    local seat = -2
    for i = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do
        if GetPedInVehicleSeat(veh, i) == ped then
            seat = i
            break
        end
    end
    if seat == -1 or seat == 1 then
        return BONE_HAND_LEFT
    else
        return BONE_HAND_RIGHT
    end
end

local function getHandBone()
    return getHandBoneForPed(PlayerPedId())
end

local function consumeFlare()
    local ped   = PlayerPedId()
    local count = GetAmmoInPedWeapon(ped, FLARE_WEAPON)
    if count > 1 then
        SetPedAmmo(ped, FLARE_WEAPON, count - 1)
    else
        RemoveWeaponFromPed(ped, FLARE_WEAPON)
    end
end

-- ================================================================
-- DÉTECTION DU VISER (boucle dédiée à 1ms)
-- ================================================================
Citizen.CreateThread(function()
    while true do
        Citizen.Wait(1)
        isAiming = IsPlayerFreeAiming(PlayerId())
    end
end)

-- ================================================================
-- EFFETS : fonctions communes (local + distant)
-- ================================================================
local function attachPtfxOnPed(ped)
    local isLocal = (ped == PlayerPedId())
    local entity, boneIdx

    if isLocal then
        -- Joueur local : on peut accéder à l'objet arme
        local weaponObj = GetCurrentPedWeaponEntityIndex(ped, false)
        if DoesEntityExist(weaponObj) and IsEntityAttachedToEntity(weaponObj, ped) then
            entity  = weaponObj
            boneIdx = GetEntityBoneIndexByName(weaponObj, "gun_muzzle")
            if boneIdx == -1 then boneIdx = 0 end
        else
            entity  = ped
            boneIdx = GetEntityBoneIndexByName(ped, getHandBoneForPed(ped))
        end
    else
        -- Joueur distant : GetCurrentPedWeaponEntityIndex ne fonctionne pas → main directement
        entity  = ped
        boneIdx = GetEntityBoneIndexByName(ped, getHandBoneForPed(ped))
    end

    UseParticleFxAssetNextCall(SMOKE_ASSET)
    return StartParticleFxLoopedOnEntityBone(
        SMOKE_NAME, entity,
        0.0, 0.0, 0.0,
        0.0, 0.0, 0.0,
        boneIdx, 0.8,
        false, false, false
    )
end

-- ================================================================
-- EFFETS LOCAUX (joueur local)
-- ================================================================
local function stopFlareEffects()
    isFlareActive = false
    flareRunning  = false

    if ptfxSmoke and DoesParticleFxLoopedExist(ptfxSmoke) then
        StopParticleFxLooped(ptfxSmoke, false)
        ptfxSmoke = nil
    end

    if soundId ~= -1 then
        StopSound(soundId)
        ReleaseSoundId(soundId)
        soundId = -1
    end
end

local function startFlareEffects()
    ptfxSmoke = attachPtfxOnPed(PlayerPedId())

    soundId = GetSoundId()
    PlaySoundFromEntity(soundId, "FLARE_BURNING_LOOP", PlayerPedId(), "WEAPON_LOUDAREA_SOUNDS", false, 0)

    isFlareActive = true
    flareRunning  = true

    -- Lumière dynamique sur le muzzle
    Citizen.CreateThread(function()
        while flareRunning do
            local ped2      = PlayerPedId()
            local weaponObj = GetCurrentPedWeaponEntityIndex(ped2, false)
            local lightPos

            if DoesEntityExist(weaponObj) and IsEntityAttachedToEntity(weaponObj, ped2) then
                local muzzle = GetEntityBoneIndexByName(weaponObj, "gun_muzzle")
                lightPos = muzzle ~= -1
                    and GetWorldPositionOfEntityBone(weaponObj, muzzle)
                    or  GetEntityCoords(weaponObj)
            else
                lightPos = GetWorldPositionOfEntityBone(ped2, GetEntityBoneIndexByName(ped2, getHandBone()))
            end

            DrawLightWithRange(lightPos.x, lightPos.y, lightPos.z, 255, 40, 0, 4.0, 0.4)
            Wait(0)
        end
    end)

    -- Gestion siège + auto-extinction
    Citizen.CreateThread(function()
        local startTime = GetGameTimer()
        local lastBone  = getHandBone()

        while flareRunning do
            local curBone = getHandBone()

            if curBone ~= lastBone then
                lastBone = curBone
                if ptfxSmoke and DoesParticleFxLoopedExist(ptfxSmoke) then
                    StopParticleFxLooped(ptfxSmoke, false) ; ptfxSmoke = nil
                end
                ptfxSmoke = attachPtfxOnPed(PlayerPedId())
            end

            if GetGameTimer() - startTime >= LIGHT_DURATION then
                stopFlareEffects()
                consumeFlare()
                TriggerServerEvent("flare-script:stop")
                TriggerEvent('chat:addMessage', {
                    color = {100, 100, 100},
                    args = {"🔥 Flare", "Flare épuisée."}
                })
                break
            end

            Wait(0)
        end
    end)
end

-- ================================================================
-- EFFETS DISTANTS (autres joueurs)
-- ================================================================
local function startRemoteFlare(serverId)
    -- Récupérer le ped du joueur distant via son server ID
    local targetPlayer = GetPlayerFromServerId(serverId)
    if targetPlayer == -1 then return end
    local ped = GetPlayerPed(targetPlayer)
    if not DoesEntityExist(ped) then return end

    -- Stopper un éventuel effet existant pour ce joueur
    if remoteFlareFx[serverId] then
        remoteFlareFx[serverId].running = false
        if DoesParticleFxLoopedExist(remoteFlareFx[serverId].ptfx) then
            StopParticleFxLooped(remoteFlareFx[serverId].ptfx, false)
        end
    end

    local ptfx = attachPtfxOnPed(ped)
    remoteFlareFx[serverId] = { ptfx = ptfx, running = true }

    -- Lumière + gestion muzzle pour le ped distant
    Citizen.CreateThread(function()
        while remoteFlareFx[serverId] and remoteFlareFx[serverId].running do
            local targetPed = GetPlayerPed(GetPlayerFromServerId(serverId))
            if not DoesEntityExist(targetPed) then break end

            local weaponObj = GetCurrentPedWeaponEntityIndex(targetPed, false)
            local lightPos

            if DoesEntityExist(weaponObj) and IsEntityAttachedToEntity(weaponObj, targetPed) then
                local muzzle = GetEntityBoneIndexByName(weaponObj, "gun_muzzle")
                lightPos = muzzle ~= -1
                    and GetWorldPositionOfEntityBone(weaponObj, muzzle)
                    or  GetEntityCoords(weaponObj)
            else
                lightPos = GetWorldPositionOfEntityBone(targetPed, GetEntityBoneIndexByName(targetPed, getHandBoneForPed(targetPed)))
            end

            DrawLightWithRange(lightPos.x, lightPos.y, lightPos.z, 255, 40, 0, 4.0, 0.4)
            Wait(0)
        end
    end)

    -- Réattachement si le ped change de siège
    Citizen.CreateThread(function()
        local lastBone = getHandBoneForPed(ped)
        while remoteFlareFx[serverId] and remoteFlareFx[serverId].running do
            local targetPed = GetPlayerPed(GetPlayerFromServerId(serverId))
            if not DoesEntityExist(targetPed) then break end

            local curBone = getHandBoneForPed(targetPed)
            if curBone ~= lastBone then
                lastBone = curBone
                local fx = remoteFlareFx[serverId]
                if fx and DoesParticleFxLoopedExist(fx.ptfx) then
                    StopParticleFxLooped(fx.ptfx, false)
                end
                remoteFlareFx[serverId].ptfx = attachPtfxOnPed(targetPed)
            end

            Wait(500)
        end
    end)
end

local function stopRemoteFlare(serverId)
    local fx = remoteFlareFx[serverId]
    if not fx then return end

    fx.running = false
    if DoesParticleFxLoopedExist(fx.ptfx) then
        StopParticleFxLooped(fx.ptfx, false)
    end
    remoteFlareFx[serverId] = nil
end

-- ================================================================
-- EVENTS RÉSEAU
-- ================================================================
RegisterNetEvent("flare-script:remoteStart")
RegisterNetEvent("flare-script:remoteStop")

RegisterNetEvent("flare-script:remoteStart", function(serverId)
    if serverId == GetPlayerServerId(PlayerId()) then
        return
    end
    local targetPlayer = GetPlayerFromServerId(serverId)
    local ped = targetPlayer ~= -1 and GetPlayerPed(targetPlayer) or 0
    startRemoteFlare(serverId)
end)

RegisterNetEvent("flare-script:remoteStop", function(serverId)
    if serverId == GetPlayerServerId(PlayerId()) then return end
    stopRemoteFlare(serverId)
end)

-- ================================================================
-- BOUCLE PRINCIPALE (joueur local)
-- ================================================================
Citizen.CreateThread(function()
    while true do
        Wait(0)

        local ped   = PlayerPedId()
        local inVeh = isInVehicle()
        local ready = isFlareSelected()

        if ready then
            local canUse = not inVeh or isAiming

            BeginTextCommandDisplayHelp("STRING")
            if inVeh and not isAiming then
                AddTextComponentSubstringPlayerName("~y~Visez~s~ (clic droit) pour sortir le bras et utiliser la flare")
            else
                AddTextComponentSubstringPlayerName(
                    isFlareActive
                    and "~g~[G]~s~ Allumer  |  ~r~[H]~s~ Éteindre  |  ~y~/flare~s~ stop"
                    or  "~g~[G]~s~ Allumer la flare"
                )
            end
            EndTextCommandDisplayHelp(0, false, true, -1)

            -- G : allumer
            if IsControlJustPressed(0, ACTIVATE_KEY) and not isFlareActive and canUse then
                startFlareEffects()
                TriggerServerEvent("flare-script:start")

                if not inVeh then
                    RequestAnimDict("weapons@misc@flare")
                    while not HasAnimDictLoaded("weapons@misc@flare") do Wait(10) end
                    TaskPlayAnim(ped, "weapons@misc@flare", "throw", 8.0, -8.0, 800, 48, 0, false, false, false)
                    DisableControlAction(0, 24, true)
                    DisableControlAction(0, 69, true)
                end

                TriggerEvent('chat:addMessage', {
                    color = {255, 80, 0},
                    args = {"🔥 Flare", "Flare allumée !  ~r~[H]~s~ ou ~y~/flare~s~ pour éteindre."}
                })
            end

            -- H : éteindre
            if IsControlJustPressed(0, STOP_KEY) and isFlareActive then
                stopFlareEffects()
                consumeFlare()
                TriggerServerEvent("flare-script:stop")
                TriggerEvent('chat:addMessage', {
                    color = {100, 100, 100},
                    args = {"🔥 Flare", "Flare éteinte."}
                })
            end

            -- En voiture : éteindre si bras rentré
            if inVeh and isFlareActive and not isAiming then
                stopFlareEffects()
                TriggerServerEvent("flare-script:stop")
            end

            -- Bloquer le lancer à pied
            if isFlareActive and not inVeh then
                DisableControlAction(0, 24, true)
            end

        else
            if isFlareActive then
                stopFlareEffects()
                TriggerServerEvent("flare-script:stop")
            end
        end
    end
end)

-- ================================================================
-- NETTOYAGE
-- ================================================================
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        stopFlareEffects()
        for serverId, _ in pairs(remoteFlareFx) do
            stopRemoteFlare(serverId)
        end
    end
end)

AddEventHandler('baseevents:onPlayerDied', function()
    stopFlareEffects()
    TriggerServerEvent("flare-script:stop")
end)

-- ================================================================
-- COMMANDE /flare
-- ================================================================
RegisterCommand("flare", function()
    if isFlareActive then
        stopFlareEffects()
        consumeFlare()
        TriggerServerEvent("flare-script:stop")
        TriggerEvent('chat:addMessage', {
            color = {100, 100, 100},
            args = {"🔥 Flare", "Flare éteinte via commande."}
        })
    else
        TriggerEvent('chat:addMessage', {
            color = {200, 200, 200},
            args = {"🔥 Flare", "Aucune flare active."}
        })
    end
end, false)
