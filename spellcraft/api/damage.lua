-- EXT-002: normalized post-damage events. This module does not hook Noita.
-- Producers must obtain type and amount from a verified source, never infer from text.
local D = {version=1}
local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function integer(n,min)
    return finite(n) and n>=min and n==math.floor(n) and n<=9007199254740991
end
function D.normalize(event)
    if type(event)~="table" then return nil,"invalid event" end
    if not integer(event.sequence,1) or not integer(event.attacker,0)
        or not integer(event.target,1) or not integer(event.frame,0)
        or not integer(event.projectile or 0,0) or not finite(event.amount) then
        return nil,"invalid event fields"
    end
    local kind, amount, holy = event.kind,event.amount,event.holy_amount
    if kind=="DAMAGE_HOLY" then
        if holy~=nil and holy~=math.max(0,amount) then return nil,"inconsistent holy amount" end
        holy=math.max(0,amount)
    elseif kind=="MIXED" then
        if not finite(holy) or holy<0 or holy>math.max(0,amount) then
            return nil,"mixed damage requires exact holy amount"
        end
    elseif type(kind)=="string" and kind:match("^DAMAGE_[A-Z_]+$") then
        if holy~=nil and holy~=0 then return nil,"inconsistent non-holy amount" end
        holy=0
    else
        return nil,"unverified damage type"
    end
    return {sequence=event.sequence,attacker=event.attacker,target=event.target,
        frame=event.frame,projectile=event.projectile or 0,kind=kind,amount=amount,
        holy_amount=holy}
end
-- One ordered stream per provider session. No frame/projectile-based deduplication.
-- A producer must emit in order with unique monotonically increasing sequence IDs.
function D.new_stream(listener)
    assert(type(listener)=="function","listener required")
    local last=0
    return function(event)
        local normalized,reason=D.normalize(event)
        if not normalized then return false,reason end
        if normalized.sequence<=last then return false,"duplicate or out of order" end
        last=normalized.sequence
        local ok,result=pcall(listener,normalized)
        if not ok then return false,"listener failed: "..tostring(result) end
        return true,result
    end
end
return D
