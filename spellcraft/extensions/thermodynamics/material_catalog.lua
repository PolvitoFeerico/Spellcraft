-- EXT-003: resolve the live material catalogue at world initialization.
-- Enumerations are semantic classes; native vtable/ownership checks remain
-- authoritative for every cell operation. No material is converted by name.
local M={}
local classes={
    {"solid","CellFactory_GetAllSolids"},
    {"powder","CellFactory_GetAllSands"},
    {"fire","CellFactory_GetAllFires"},
    {"gas","CellFactory_GetAllGases"},
    {"liquid","CellFactory_GetAllLiquids"},
}
local function copy(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
function M.resolve(provider,config)
    if type(config)~="table" or type(config.catalog)~="table"
        or type(config.catalog.defaults)~="table" or type(config.materials)~="table"
        or type(config.phase_transitions)~="table" then
        return nil,"invalid thermal catalogue"
    end
    local profiles,ids={},{}
    for _,entry in ipairs(classes) do
        local class,api=entry[1],_G[entry[2]]
        local defaults=config.catalog.defaults[class]
        if type(api)~="function" or type(defaults)~="table" then
            return nil,"material catalogue unavailable: "..entry[1]
        end
        local ok,names=pcall(api,true,false)
        if not ok or type(names)~="table" then
            return nil,"material enumeration failed: "..class
        end
        for _,name in ipairs(names) do
            if type(name)=="string" and name~="" and not profiles[name] then
                local id=provider.material_id(name)
                if id and not ids[id] then
                    local profile=copy(defaults)
                    profile.class=class
                    profiles[name]=profile
                    ids[id]=name
                end
            end
        end
    end
    if not next(profiles) then return nil,"empty thermal catalogue" end
    local declarations={}
    local function register(name,definition,optional)
        if type(name)~="string" or name=="" or type(definition)~="table"
            or (optional~=nil and type(optional)~="boolean") then
            error("invalid thermal material declaration")
        end
        if declarations[name] then error("duplicate thermal declaration: "..name) end
        declarations[name]={definition=definition,optional=optional==true}
    end
    -- A standard ModLuaFileAppend extension point. The callback exists only
    -- during this synchronous declaration load; never register mid-session.
    local key="SpellCraftRegisterThermalMaterial"
    local previous=rawget(_G,key)
    rawset(_G,key,register)
    local ok,err=pcall(dofile,"mods/spellcraft/extensions/thermodynamics/material_definitions.lua")
    rawset(_G,key,previous)
    if not ok then return nil,"thermal declarations: "..tostring(err) end
    for name,definition in pairs(config.materials) do
        if type(name)~="string" or type(definition)~="table" then
            return nil,"invalid thermal override"
        end
        -- Explicit local configuration takes precedence over manifest defaults.
        local inherited=declarations[name]
        local merged=inherited and copy(inherited.definition) or {}
        for k,v in pairs(definition) do merged[k]=v end
        declarations[name]={definition=merged,optional=false}
    end
    local rules={}
    for k,v in pairs(config.phase_transitions) do rules[k]=v end
    local rule_count=0
    for k in pairs(rules) do
        if type(k)~="number" or k<1 or k~=math.floor(k) then return nil,"invalid phase rule list" end
        rule_count=rule_count+1
    end
    for i=1,rule_count do if not rules[i] then return nil,"sparse phase rule list" end end
    local ordered={}
    for name in pairs(declarations) do ordered[#ordered+1]=name end
    table.sort(ordered)
    for _,name in ipairs(ordered) do
        local declaration=declarations[name]
        local def=declaration.definition
        local profile=profiles[name]
        if not profile then
            if not declaration.optional then return nil,"unknown simulated material: "..name end
        else
            -- A plasma is a distinct thermodynamic material identity, not
            -- a rename of the fire cell class. Noita supplies liquid transport.
            -- Require explicit properties; do not inherit liquid constants.
            if def.phase~=nil then
                if def.phase~="plasma" or profile.class~="liquid"
                    or def.temperature==nil or def.conductivity==nil or def.heat_capacity==nil
                    or (def.reservoir~=nil and def.reservoir~=false) then
                    return nil,"invalid plasma profile or carrier: "..name
                end
                profile.carrier="liquid"
                profile.class="plasma"
                profile.reservoir=false
            end
            for k,v in pairs(def) do
                if k=="temperature" or k=="conductivity" or k=="heat_capacity" or k=="reservoir" then
                    profile[k]=v
                elseif k~="transitions" and k~="phase" then
                    return nil,"unknown thermal property: "..tostring(k)
                end
            end
            if def.transitions~=nil then
                if type(def.transitions)~="table" then return nil,"invalid transitions: "..name end
                for sign,transition in pairs(def.transitions) do
                    if (sign~="heating" and sign~="cooling") or type(transition)~="table"
                        or type(transition.to)~="string" then return nil,"invalid transition: "..name end
                    for k in pairs(transition) do
                        if k~="to" and k~="threshold" and k~="latent_heat" then
                            return nil,"unknown transition property: "..tostring(k)
                        end
                    end
                    if profiles[transition.to] then
                        rules[#rules+1]={from=name,to=transition.to,direction=sign,
                            threshold=transition.threshold,latent_heat=transition.latent_heat}
                    elseif not declaration.optional then return nil,"unknown transition destination: "..transition.to end
                end
            end
        end
    end
    local resolved=copy(config)
    resolved.materials=profiles
    resolved.phase_transitions=rules
    return resolved
end
return M
