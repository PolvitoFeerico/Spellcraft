function damage_received(damage, message, attacker, fatal, projectile)
    local target=GetUpdatedEntityID()
    local case=EntityGetFirstComponentIncludingDisabled(target,"VariableStorageComponent")
    local label=case and ComponentGetValue2(case,"value_string") or "unknown"
    local model=EntityGetFirstComponentIncludingDisabled(target,"DamageModelComponent")
    local hp=model and ComponentGetValue2(model,"hp") or "?"
    local line=string.format("[SC DAMAGE] %s frame=%s damage=%s attacker=%s target=%s projectile=%s fatal=%s hp=%s message=%s details=%s",
        label,tostring(GameGetFrameNum()),tostring(damage),tostring(attacker),tostring(target),
        tostring(projectile),tostring(fatal),tostring(hp),tostring(message),type(GetDamageDetails))
    print(line)
    GamePrint("SC "..label..": "..tostring(damage).." / atacante "..tostring(attacker))
    local log=GlobalsGetValue("spellcraft_damage_probe_log","")
    GlobalsSetValue("spellcraft_damage_probe_log",log..line.."\n")
end
