-- Cosmetic only: the controller owns the sprite and its persistent charge.
local V = {period_frames = 120, min_alpha = 0.20, max_alpha = 0.80}
local tag = "spellcraft_archangel_controller"
function V.alpha_at(frame, charged)
    if not charged then return 0 end
    local phase = (frame % V.period_frames) / V.period_frames
    return V.min_alpha + (V.max_alpha - V.min_alpha) * (1 - math.cos(2 * math.pi * phase)) / 2
end
function V.sync(controller)
    if not controller or controller == 0 or not EntityGetIsAlive(controller)
        or not EntityHasTag(controller, tag) then return false end
    local parent = EntityGetParent(controller)
    if not parent or parent == 0 or not EntityGetIsAlive(parent) then
        EntityKill(controller)
        return false
    end
    local storage = EntityGetFirstComponentIncludingDisabled(controller, "VariableStorageComponent", "spellcraft_archangel_charge")
    local sprite = EntityGetFirstComponentIncludingDisabled(controller, "SpriteComponent", "spellcraft_archangel_aura")
    if not sprite then return false end
    local charged = storage and ComponentGetValue2(storage, "value_bool") == true
    local alpha = V.alpha_at(GameGetFrameNum(), charged)
    local previous = ComponentGetValue2(sprite, "alpha")
    if type(previous) ~= "number" or math.abs(previous - alpha) > 0.0001 then
        ComponentSetValue2(sprite, "alpha", alpha)
        EntityRefreshSprite(controller, sprite)
    end
    return true
end
return V
