local W = {}
function W.active(player)
    if not player or player == 0 or not EntityGetIsAlive(player) then return false end
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetIsAlive(child) and EntityHasTag(child, "spellcraft_apotheosis_controller") then
            local record = EntityGetFirstComponentIncludingDisabled(child, "VariableStorageComponent")
            if record and ComponentGetValue2(record, "value_string") == "active"
                and GameGetFrameNum() < ComponentGetValue2(record, "value_int") then return true end
        end
    end
    return false
end
function W.reset(player)
    local now = GameGetFrameNum()
    for _, inventory in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetName(inventory) == "inventory_quick" then
            for _, wand in ipairs(EntityGetAllChildren(inventory) or {}) do
                local ability = EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
                if ability and ComponentGetValue2(ability, "use_gun_script") then
                    for _, field in ipairs({"mNextFrameUsable", "mReloadNextFrameUsable", "mReloadFramesLeft"}) do
                        local ok, old = pcall(ComponentGetValue2, ability, field)
                        local target = field == "mReloadFramesLeft" and 0 or now
                        if ok and type(old) == "number" and old > target then
                            pcall(ComponentSetValue2, ability, field, target)
                        end
                    end
                end
            end
        end
    end
end
return W
