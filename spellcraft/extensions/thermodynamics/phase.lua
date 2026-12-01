-- EXT-003: directional phase rules and energy accounting for one transition.
-- Pure calculation: a conversion proposal is not a mutation of the game world.
local M={}
local MAX_RULES=2*65535 -- two directional slots for every nonzero uint16 material ID
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function temperature(v) return finite(v) and v>=-273.15 end
local function valid_id(v) return finite(v) and v>=1 and v<=65535 and v==math.floor(v) end
local function positive(v) return finite(v) and v>0 end

-- Profiles are already resolved by the scheduler: name -> {id,heat_capacity,...}.
-- At most one outgoing rule per material and direction; thresholds may differ.
function M.compile(profiles,definitions)
    if type(profiles)~="table" or type(definitions)~="table" then return nil,"invalid phase configuration" end
    local capacities,rules,phases={},{},{}
    for _,p in pairs(profiles) do
        if type(p)~="table" or not valid_id(p.id) or not positive(p.heat_capacity) or capacities[p.id] then
            return nil,"invalid phase profile"
        end
        if p.class=="plasma" and (p.carrier~="liquid" or p.reservoir==true) then
            return nil,"invalid plasma carrier"
        end
        capacities[p.id]=p.heat_capacity
        phases[p.id]=p.class
    end
    local count=0
    for k in pairs(definitions) do
        if not finite(k) or k<1 or k>MAX_RULES or k~=math.floor(k) then return nil,"invalid phase rule list" end
        count=count+1
    end
    for i=1,count do
        local d=definitions[i]
        if type(d)~="table" or type(d.from)~="string" or type(d.to)~="string"
            or (d.direction~="heating" and d.direction~="cooling")
            or not temperature(d.threshold) or not finite(d.latent_heat) or d.latent_heat<0 then
            return nil,"invalid phase rule"
        end
        local a,b=profiles[d.from],profiles[d.to]
        if not a or not b or a.id==b.id then return nil,"invalid phase materials" end
        local sign=d.direction=="heating" and 1 or -1
        -- All plasma rules still obey the admitted native transition matrix.
        -- A solid source heats into an ordinary carrier, a solid destination
        -- cools from it. Fire is combustion, not a plasma carrier or phase.
        if a.class=="plasma" or b.class=="plasma" then
            local other=a.class=="plasma" and b.class or a.class
            if other~="solid" and other~="powder" and other~="liquid" and other~="gas"
                and other~="plasma" then return nil,"unsupported plasma transition carrier" end
            if (a.class=="solid" and sign~=1) or (b.class=="solid" and sign~=-1) then
                return nil,"unsupported solid/plasma transition direction"
            end
        end
        rules[a.id]=rules[a.id] or {}
        if rules[a.id][sign] then return nil,"duplicate phase direction" end
        rules[a.id][sign]={from=a.id,to=b.id,sign=sign,threshold=d.threshold,latent=d.latent_heat}
    end
    -- Direct inverse rules cannot have overlapping thresholds. Equal thresholds
    -- are allowed; the sign of incoming energy distinguishes the directions.
    for id,by_direction in pairs(rules) do
        for sign,r in pairs(by_direction) do
            local opposite=rules[r.to] and rules[r.to][-sign]
            if opposite and opposite.to==id and (r.threshold-opposite.threshold)*sign<0 then
                return nil,"overlapping inverse phase thresholds"
            end
        end
    end
    for _,by_direction in pairs(rules) do
        if by_direction[1] and by_direction[-1] and by_direction[1].threshold<by_direction[-1].threshold then
            return nil,"overlapping phase thresholds"
        end
    end
    local registry={}
    function registry.manages(id) return rules[id]~=nil end
    function registry.install(provider)
        -- Only after world reset and before submitting thermal requests.
        local ids={}
        for id in pairs(rules) do ids[#ids+1]=id end
        table.sort(ids)
        for _,id in ipairs(ids) do
            for _,sign in ipairs({1,-1}) do
                local r=rules[id][sign]
                if r then
                    local ok,err=provider.register_phase_rule(id,r.to,sign,r.threshold,r.latent,capacities[id])
                    if not ok then return nil,err end
                end
            end
        end
        return true
    end
    -- Translate the native proposal into a destination state, without committing it.
    function registry.prepare_conversion(proposal)
        if type(proposal)~="table" or not valid_id(proposal.from) or not valid_id(proposal.to)
            or (proposal.direction~=1 and proposal.direction~=-1)
            or not temperature(proposal.threshold) or not finite(proposal.excess_j)
            or proposal.excess_j*proposal.direction<0 then
            return nil,"invalid conversion proposal"
        end
        local r=rules[proposal.from] and rules[proposal.from][proposal.direction]
        local c=capacities[proposal.to]
        if not r or not c or r.to~=proposal.to or r.threshold~=proposal.threshold then
            return nil,"conversion rule mismatch"
        end
        local value=r.threshold+proposal.excess_j/c
        if not temperature(value) then return nil,"invalid destination temperature" end
        local next_rule=rules[r.to] and rules[r.to][r.sign]
        if next_rule and (value-next_rule.threshold)*r.sign>0 then
            return nil,"split energy across next phase threshold"
        end
        return {material=r.to,temperature=value,latent_j=0,phase=phases[r.to]}
    end
    -- state = {material,temperature,latent_j?,direction?}; direction is required
    -- for an incomplete or fully charged phase transition (positive latent_j).
    -- heat_j is signed energy delivered to the cell, not a temperature delta.
    -- Returns a NEW state, and an optional conversion proposal. Caller must
    -- publish it only if the corresponding native transaction succeeds.
    function registry.advance(state,heat_j)
        if type(state)~="table" or not valid_id(state.material) or not temperature(state.temperature)
            or not finite(heat_j) then return nil,"invalid phase state or energy" end
        local id,t=state.material,state.temperature
        local c=capacities[id]
        if not c then return nil,"material has no thermal profile" end
        local progress=state.latent_j
        if progress==nil then progress=0 end
        if not finite(progress) or progress<0 then return nil,"invalid latent energy" end
        local sign=heat_j<0 and -1 or 1
        local r
        if progress>0 then
            if state.direction~=1 and state.direction~=-1 then return nil,"missing phase direction" end
            sign=state.direction
            r=rules[id] and rules[id][sign]
            if not r or t~=r.threshold or progress>r.latent then return nil,"invalid partial transition" end
        elseif state.direction~=nil then
            return nil,"unexpected phase direction"
        elseif heat_j~=0 then
            r=rules[id] and rules[id][sign]
        end
        local function result(material,value,latent,direction)
            if not temperature(value) then return nil,"temperature outside finite physical range" end
            return {material=material,temperature=value,latent_j=latent,direction=direction,phase=phases[material]}
        end
        if not r then return result(id,t+heat_j/c,0) end
        -- Energy relative to the source material at the directional threshold.
        -- Below threshold in the chosen direction: sensible heat only.
        -- At threshold: latent progress; opposite energy unwinds it first.
        local available=(t-r.threshold)*sign*c+progress+heat_j*sign
        if not finite(available) then return nil,"phase energy overflow" end
        if available<0 then
            local value=r.threshold+sign*available/c
            local opposite=rules[id] and rules[id][-sign]
            if progress>0 and opposite and (value-opposite.threshold)*sign<=0 then
                return nil,"split energy across opposite phase threshold"
            end
            return result(id,value,0)
        end
        if available<r.latent then
            return result(id,r.threshold,available,available>0 and sign or nil)
        end
        -- One transition per call. Remainder heats/cools destination at its C.
        local proposal={from=id,to=r.to,threshold=r.threshold,direction=sign,
            latent_heat=r.latent,excess_j=sign*(available-r.latent),
            from_phase=phases[id],to_phase=phases[r.to]}
        local next_state,err=registry.prepare_conversion(proposal)
        if not next_state then return nil,err end
        return next_state,proposal
    end
    return registry
end
return M
