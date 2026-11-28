-- Pure Archangel rules. Call only with normalized, ordered EXT-002 events.
local A = { healing_fraction = 0.16 }

function A.transition(charged, player, event)
    if type(player) ~= "number" or player <= 0 or event.attacker ~= player
        or event.holy_amount <= 0 then
        return charged, 0
    end
    if not charged then return true, 0 end
    return false, event.holy_amount * A.healing_fraction
end

local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

-- HP values are in internal Noita units. Do not revive or lower current HP.
function A.heal_hp(hp, max_hp, amount)
    if not finite(hp) or not finite(max_hp) or not finite(amount)
        or hp <= 0 or max_hp <= hp or amount <= 0 then return hp end
    return math.min(max_hp, hp + amount)
end

return A
