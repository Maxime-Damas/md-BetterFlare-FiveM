-- ============================================================
--  Flare Hold Script - Server
-- ============================================================

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() == resourceName then
    end
end)

-- Dans FiveM récent, les events venant du client doivent être whitelistés
-- avec la syntaxe complète ressource:event
RegisterNetEvent("flare-script:start", function()
    local src = source
    TriggerClientEvent("flare-script:remoteStart", -1, src)
end)

RegisterNetEvent("flare-script:stop", function()
    local src = source
    TriggerClientEvent("flare-script:remoteStop", -1, src)
end)
