function damage_received(damage,message,attacker,fatal,projectile)
    local target=GetUpdatedEntityID()
    local record=EntityGetFirstComponentIncludingDisabled(target,"VariableStorageComponent")
    if not record then return end
    local expected=ComponentGetValue2(record,"value_int")
    local old=ComponentGetValue2(record,"value_string")
    local data=string.format("%g/%s/%s",damage,attacker==expected and "OK" or "NO",type(GetDamageDetails))
    ComponentSetValue2(record,"value_string",old=="" and data or old..","..data)
end
