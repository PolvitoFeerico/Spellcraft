-- EXT-003: thermal exchange mathematics. No world access or mutation.
local M={}
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function temperature(v) return finite(v) and v>=-273.15 end
local function nonnegative(v) return finite(v) and v>=0 end
local function positive(v) return finite(v) and v>0 end

-- G in W/K, C in J/K, seconds in s. Log form avoids intermediate overflow.
function M.source_fraction(G,C,seconds)
    if not nonnegative(G) or not positive(C) or not nonnegative(seconds) then
        return nil,"invalid thermal parameters"
    end
    if G==0 or seconds==0 then return 0 end
    local log_rate=math.log(G)+math.log(seconds)-math.log(C)
    if log_rate>=math.log(40) then return 1 end
    local z=math.exp(log_rate)
    if z<1e-5 then return z*(1-z*(0.5-z/6)) end
    return 1-math.exp(-z)
end

local function mix(a,b,f)
    if f==0 or a==b then return a end
    if f==1 then return b end
    local t=a*(1-f)+b*f
    return math.max(math.min(a,b),math.min(math.max(a,b),t))
end

-- Two isolated thermal bodies, held in contact with constant properties.
-- Returns new temperatures, not a write transaction on game cells.
function M.exchange_pair(a,b,ca,cb,G,seconds)
    if not temperature(a) or not temperature(b) or not positive(ca) or not positive(cb) then
        return nil,"invalid temperatures or heat capacities"
    end
    if not nonnegative(G) or not nonnegative(seconds) then return nil,"invalid thermal parameters" end
    if a==b or G==0 or seconds==0 then return a,b end
    local scale=math.max(ca,cb)
    local na,nb=ca/scale,cb/scale
    local effective=math.min(ca,cb)/(1+math.min(na,nb))
    if effective==0 then return nil,"effective heat capacity underflow" end
    local f,err=M.source_fraction(G,effective,seconds)
    if f==nil then return nil,err end
    return mix(a,b,f*nb/(na+nb)),mix(b,a,f*na/(na+nb))
end

-- Equal half-distances on each side of an interface. k: W/(m K), A: m^2, d: m.
function M.interface_conductance(ka,kb,area,distance)
    if not nonnegative(ka) or not nonnegative(kb) or not nonnegative(area) or not positive(distance) then
        return nil,"invalid interface parameters"
    end
    if ka==0 or kb==0 or area==0 then return 0 end
    local small,large=math.min(ka,kb),math.max(ka,kb)
    local log_G=math.log(small)+math.log(2/(1+small/large))+math.log(area)-math.log(distance)
    local G=math.exp(log_G)
    if not finite(G) then return nil,"conductance overflow" end
    return G
end
return M
