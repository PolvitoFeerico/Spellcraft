-- EXT-003: recurring contacts and bounded regional batches over V9.
-- The scheduler owns the provider's single mailbox while active.
local M={}
local physics=dofile("mods/spellcraft/extensions/thermodynamics/physics.lua")
local phase=dofile("mods/spellcraft/extensions/thermodynamics/phase.lua")
local LIMIT=256 -- fixed contacts only
local PROFILE_LIMIT=65535 -- native uint16 material IDs, zero reserved
local catalog=dofile("mods/spellcraft/extensions/thermodynamics/material_catalog.lua")
local PUBLIC_QUEUE_LIMIT=64
local REGION_BATCH=64
local SAMPLE_EDGES=256
local SAMPLE_FRAMES=180
local BATCH_FRAMES=240
local AUTO_REFRESH=8
local TILES_PER_CHUNK=9
local TILE_STRIDE=63
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function integer(v,lo,hi)
    return finite(v) and v>=lo and v<=hi and v==math.floor(v)
end
local function coord(v) return integer(v,-2147483648,2147483647) end
local function temperature(v) return finite(v) and v>=-273.15 end
local function geometry(j)
    return finite(j.area) and j.area>0 and finite(j.distance) and j.distance>0
end
local function dimensions(j)
    local w,h=j.width or 1,j.height or 1
    if not integer(w,1,64) or not integer(h,1,64)
        or j.x+w-1>2147483647 or j.y+h-1>2147483647 then return nil end
    return w,h
end

-- Partition each 512-pixel chunk into overlapping windows. The shared border
-- is a single row/column; edge ownership excludes duplicate border contacts.
local function tile_index(v)
    local chunk=math.floor(v/512)
    return chunk*TILES_PER_CHUNK+math.floor((v-chunk*512)/TILE_STRIDE)
end
local function tile_bounds(t)
    local chunk=math.floor(t/TILES_PER_CHUNK)
    local offset=(t-chunk*TILES_PER_CHUNK)*TILE_STRIDE
    local first=chunk*512+offset
    local size=math.min(64,512-offset)
    if not coord(first) or not coord(first+size-1) then return nil end
    return first,size
end
local function player_tile()
    local chosen
    for _,id in ipairs(EntityGetWithTag("player_unit") or {}) do
        if type(id)=="number" and id>0 and EntityGetIsAlive(id)
            and not EntityHasTag(id,"spellcraft_spirit") and (not chosen or id<chosen) then
            chosen=id
        end
    end
    if not chosen then return nil end
    local x,y=EntityGetTransform(chosen)
    if not finite(x) or not finite(y) then return nil end
    x,y=math.floor(x),math.floor(y)
    if not coord(x) or not coord(y) then return nil end
    return tile_index(x),tile_index(y)
end

function M.new(provider,config)
    if type(config)=="table" and config.catalog~=nil then
        local resolved,err=catalog.resolve(provider,config)
        if not resolved then return nil,err end
        config=resolved
    end
    if type(config)~="table" or type(config.materials)~="table" or type(config.contacts)~="table" then
        return nil,"invalid thermal configuration"
    end
    local profiles,names,by_id={},{},{}
    for name,p in pairs(config.materials) do
        if #names>=PROFILE_LIMIT or type(name)~="string" or name=="" or type(p)~="table"
            or not temperature(p.temperature) or not finite(p.conductivity) or p.conductivity<0
            or not finite(p.heat_capacity) or p.heat_capacity<=0 then
            return nil,"invalid material profile"
        end
        local id=provider.material_id(name)
        if not id or by_id[id] then return nil,"invalid or duplicate material ID" end
        if p.reservoir~=nil and type(p.reservoir)~="boolean" then
            return nil,"invalid reservoir property"
        end
        if p.class=="plasma" and (p.carrier~="liquid" or p.reservoir==true) then
            return nil,"plasma requires a finite-capacity liquid carrier"
        end
        local profile={id=id,temperature=p.temperature,conductivity=p.conductivity,heat_capacity=p.heat_capacity,
            class=p.class,carrier=p.carrier,reservoir=p.reservoir==true}
        profiles[name]=profile
        by_id[id]=profile
        names[#names+1]=name
    end
    table.sort(names)
    local cross_class=config.cross_class_conversion
    if cross_class~=nil and type(cross_class)~="boolean" then
        return nil,"invalid cross-class conversion setting"
    end
    local in_place_gas=config.in_place_gas_conversion
    if in_place_gas~=nil and type(in_place_gas)~="boolean" then
        return nil,"invalid in-place gas conversion setting"
    end
    local definitions=config.phase_transitions
    if definitions==nil then definitions={} end
    local phase_rules,phase_err=phase.compile(profiles,definitions)
    if not phase_rules then return nil,phase_err end
    local count=0
    for k in pairs(config.contacts) do
        if not integer(k,1,LIMIT) then return nil,"invalid contact list" end
        count=count+1
    end
    local jobs={}
    for i=1,count do
        local j=config.contacts[i]
        if type(j)~="table" or not coord(j.x) or not coord(j.y)
            or (j.kind~="energy" and j.kind~="phase_retry" and (not finite(j.seconds) or j.seconds<=0))
            or not integer(j.interval_frames,1,2147483647) then
            return nil,"invalid contact"
        end
        local timeout=j.timeout_frames
        if timeout==nil then timeout=30 end
        if not integer(timeout,1,3600) then return nil,"invalid timeout" end
        local job={x=j.x,y=j.y,seconds=j.seconds,interval=j.interval_frames,timeout=timeout,due=0}
        if j.kind=="pair" then
            local a,b=profiles[j.material_a],profiles[j.material_b]
            if not a or not b or (j.axis~="horizontal" and j.axis~="vertical") or not geometry(j) then
                return nil,"invalid pair profile, geometry or axis"
            end
            local along=j.axis=="vertical" and j.y or j.x
            if along==2147483647 or along%512==511 then return nil,"cross-chunk pair" end
            local G,err=physics.interface_conductance(a.conductivity,b.conductivity,j.area,j.distance)
            if G==nil then return nil,err end
            local fa,fb=physics.pair_fractions(a.heat_capacity,b.heat_capacity,G,j.seconds)
            if fa==nil then return nil,fb end
            job.kind=j.axis
            job.a,job.b,job.G=a,b,G
        elseif j.kind=="energy" then
            local p=profiles[j.material]
            if not p or not phase_rules.manages(p.id) or not finite(j.heat_j) or j.heat_j==0 then
                return nil,"invalid phase energy contact"
            end
            job.kind="energy"
            job.a,job.heat_j=p,j.heat_j
        elseif j.kind=="phase_retry" then
            local p=profiles[j.material]
            if not p or not phase_rules.manages(p.id) or not (cross_class or in_place_gas) then
                return nil,"invalid phase retry contact or disabled conversion"
            end
            job.kind="phase_retry"
            job.a=p
        elseif j.kind=="source" then
            local p=profiles[j.material]
            local w,h=dimensions(j)
            if not p or not temperature(j.target) or not w then
                return nil,"invalid source region or profile"
            end
            local f,err=physics.source_fraction(j.conductance,p.heat_capacity,j.seconds)
            if f==nil then return nil,err end
            if phase_rules.manages(p.id) then
                if w~=1 or h~=1 then return nil,"phase source requires one cell" end
                job.kind="phase_source"
            else
                job.kind="source"
            end
            job.w,job.h,job.target,job.G,job.a=w,h,j.target,j.conductance,p
        elseif j.kind=="region" then
            local w,h=dimensions(j)
            if not w or w*h<2 or not geometry(j) then return nil,"invalid discovery region" end
            job.kind="region"
            job.w,job.h,job.area,job.distance=w,h,j.area,j.distance
            job.horizontal=(w-1)*h
            job.edges=job.horizontal+w*(h-1)
            job.edge=0
        else
            return nil,"unknown contact kind"
        end
        jobs[i]=job
    end
    local auto=config.automatic
    if auto~=nil and (type(auto)~="table" or type(auto.enabled)~="boolean") then
        return nil,"invalid automatic region configuration"
    end
    local automatic
    if auto and auto.enabled then
        local radius=auto.radius_tiles
        if radius==nil then radius=1 end
        local timeout=auto.timeout_frames
        if timeout==nil then timeout=30 end
        if #names==0 or not integer(radius,0,1) or not geometry(auto)
            or not finite(auto.seconds) or auto.seconds<=0
            or not integer(auto.interval_frames,1,2147483647)
            or not integer(timeout,1,3600) then
            return nil,"invalid automatic region parameters"
        end
        automatic={radius=radius,area=auto.area,distance=auto.distance,seconds=auto.seconds,
            interval=auto.interval_frames,timeout=timeout}
    end
    -- Material-independent automatic contacts. Declared reservoirs are
    -- open systems; all other contacts use the conservative pair path.
    local reservoirs={}
    if automatic then
        for _,p in pairs(by_id) do
            if p.reservoir and p.conductivity>0 then reservoirs[p.id]=p end
        end
        automatic.universal=config.catalog~=nil
        -- Preserve explicit legacy reservoir configuration for older callers.
        if auto.reservoirs~=nil then
            if type(auto.reservoirs)~="table" then return nil,"invalid reservoirs" end
            for name,enabled in pairs(auto.reservoirs) do
                if enabled~=true or not profiles[name] or profiles[name].conductivity<=0 then
                    return nil,"invalid reservoir"
                end
                reservoirs[profiles[name].id]=profiles[name]
            end
            automatic.universal=true
        end
    end
    local fixed_jobs=jobs
    local automatic_jobs={}
    local anchor_x,anchor_y,last_refresh
    local active,cursor,last=nil,1,nil
    local scheduler={}
    local running=false
    -- Owner-only codec uses this world's already-resolved catalogue, not the
    -- raw configuration with empty materials. Lazy until save/load connects.
    local persistence_codec
    function scheduler.persistence_codec()
        if not running then return nil,"thermodynamics unavailable" end
        if not persistence_codec then
            local persistence=dofile("mods/spellcraft/extensions/thermodynamics/persistence.lua")
            local codec,why=persistence.new(config)
            if not codec then return nil,why end
            persistence_codec=codec
        end
        return persistence_codec
    end
    local queue={}
    local suspended=false
    local prefer_public=true
    local api={version=1}
    -- All native submissions remain owned by scheduler.update. A ticket
    -- retains its result only as long as its consumer retains the closure.
    local function resolve(ticket,status,a,b,c)
        ticket.status,ticket.a,ticket.b,ticket.c=status,a,b,c
    end
    local function enqueue(job,options)
        if not running then return nil,"thermodynamics unavailable" end
        if #queue>=PUBLIC_QUEUE_LIMIT then return nil,"thermal queue full" end
        if not coord(job.x) or not coord(job.y) then return nil,"invalid coordinates" end
        if options==nil then options={} end
        if type(options)~="table" or (options.convert~=nil and type(options.convert)~="boolean") then
            return nil,"invalid request options"
        end
        local timeout=options.timeout_frames
        if timeout==nil then timeout=30 end
        if not integer(timeout,1,3600) then return nil,"invalid timeout" end
        if options.convert and not (cross_class or in_place_gas) then
            return nil,"conversion disabled"
        end
        job.timeout=timeout
        job.convert=options.convert==true
        local ticket={status="queued"}
        job.ticket=ticket
        queue[#queue+1]=job
        -- No provider access, cancellation or raw pointer is exposed.
        return {poll=function() return ticket.status,ticket.a,ticket.b,ticket.c end}
    end
    local function get_profile(material)
        local id=provider.material_id(material)
        return id and by_id[id]
    end
    function api.available() return running end
    function api.get_temperature(x,y,options)
        return enqueue({kind="get",x=x,y=y},options)
    end
    function api.set_temperature(x,y,celsius,options)
        if not temperature(celsius) then return nil,"invalid temperature" end
        return enqueue({kind="set",x=x,y=y,value=celsius},options)
    end
    function api.clear_temperature(x,y,options)
        return enqueue({kind="clear",x=x,y=y},options)
    end
    function api.apply_energy(x,y,material,heat_j,options)
        local p=get_profile(material)
        if not p or not phase_rules.manages(p.id) or not finite(heat_j) or heat_j==0 then
            return nil,"invalid phase profile or energy"
        end
        return enqueue({kind="energy",x=x,y=y,a=p,heat_j=heat_j},options)
    end
    function api.retry_charged_phase(x,y,material,options)
        local p=get_profile(material)
        if not p or not phase_rules.manages(p.id) then return nil,"invalid phase profile" end
        return enqueue({kind="phase_retry",x=x,y=y,a=p},options)
    end
    function api.exchange_source(x,y,material,target,G,seconds,options)
        local p=get_profile(material)
        if not p or not temperature(target) then return nil,"invalid source profile or temperature" end
        local f,err=physics.source_fraction(G,p.heat_capacity,seconds)
        if f==nil then return nil,err end
        local kind=phase_rules.manages(p.id) and "phase_source" or "source"
        return enqueue({kind=kind,x=x,y=y,a=p,target=target,G=G,seconds=seconds},options)
    end
    -- Pair conversion, if enabled, is inherent to the native pair operation.
    -- It cannot be enabled or disabled per request without changing native ABI.
    function api.exchange_pair(x,y,axis,material_a,material_b,area,distance,seconds,options)
        local a,b=get_profile(material_a),get_profile(material_b)
        if not a or not b or not coord(x) or not coord(y)
            or (axis~="horizontal" and axis~="vertical")
            or not geometry({area=area,distance=distance}) then
            return nil,"invalid pair profiles or geometry"
        end
        local along=axis=="vertical" and y or x
        if along==2147483647 or along%512==511 then return nil,"cross-chunk pair" end
        if options~=nil and (type(options)~="table" or options.convert~=nil) then
            return nil,"pair conversion follows world configuration"
        end
        local G,err=physics.interface_conductance(a.conductivity,b.conductivity,area,distance)
        if G==nil then return nil,err end
        local fa,fb=physics.pair_fractions(a.heat_capacity,b.heat_capacity,G,seconds)
        if fa==nil then return nil,fb end
        return enqueue({kind=axis,x=x,y=y,a=a,b=b,G=G,seconds=seconds},options)
    end
    api.propose_phase=phase_rules.advance
    api.prepare_conversion=phase_rules.prepare_conversion
    scheduler.api=api
    -- Pure proposal remains available; native energy contacts stop before conversion.
    scheduler.propose_phase=phase_rules.advance
    scheduler.prepare_conversion=phase_rules.prepare_conversion
    local function refresh_automatic(frame)
        if not automatic then return end
        if last_refresh and frame-last_refresh<AUTO_REFRESH then return end
        last_refresh=frame
        local tx,ty=player_tile()
        if tx==anchor_x and ty==anchor_y then return end
        anchor_x,anchor_y=tx,ty
        local next_jobs,next_auto={},{}
        for _,j in ipairs(fixed_jobs) do next_jobs[#next_jobs+1]=j end
        if tx~=nil then
            local r=automatic.radius
            for iy=ty-r,ty+r do
                for ix=tx-r,tx+r do
                    local x,w=tile_bounds(ix)
                    local y,h=tile_bounds(iy)
                    if x and y then
                        local key=ix..":"..iy
                        local j=automatic_jobs[key]
                        if not j then
                            j={kind="region",x=x,y=y,w=w,h=h,area=automatic.area,
                                distance=automatic.distance,seconds=automatic.seconds,
                                interval=automatic.interval,timeout=automatic.timeout,due=frame,
                                horizontal=(w-1)*h,edges=(w-1)*h+w*(h-1),edge=0,auto_key=key,
                                skip_top=iy%TILES_PER_CHUNK~=0,skip_left=ix%TILES_PER_CHUNK~=0,
                                universal_contacts=automatic.universal}
                        end
                        next_auto[key]=j
                        next_jobs[#next_jobs+1]=j
                    end
                end
            end
        end
        -- Cancel only our request for a tile that left the active neighborhood.
        if active and active.job.auto_key and not next_auto[active.job.auto_key]
            and active.phase~="conversion" and active.phase~="pair_conversion" then
            provider.cancel()
            active=nil
        end
        local next_job=jobs[cursor]
        jobs,automatic_jobs=next_jobs,next_auto
        cursor=math.min(cursor,math.max(1,#jobs))
        for index,j in ipairs(jobs) do
            if j==next_job then cursor=index; break end
        end
    end
    function scheduler.start()
        -- An uncertain conversion cannot be resumed by restarting this controller.
        if suspended or running then return nil,"thermal session already started or suspended" end
        -- Call only immediately after provider.reset() for a new world.
        for _,name in ipairs(names) do
            local p=profiles[name]
            local ok,err=provider.set_material_default(p.id,p.temperature)
            if not ok then return nil,err end
            ok,err=provider.register_heat_capacity(p.id,p.heat_capacity)
            if not ok then return nil,err end
        end
        local ok,err=phase_rules.install(provider)
        if not ok then return nil,err end
        ok,err=provider.enable_pair_gas_conversion(in_place_gas==true)
        if not ok then return nil,err end
        ok,err=provider.enable_pair_cross_conversion(cross_class==true)
        if not ok then return nil,err end
        running=true
        return true
    end
    local function exchange(axis,x,y,a,b,G,seconds)
        local fn=axis=="vertical" and provider.exchange_pair_vertical or provider.exchange_pair
        return fn(x,y,a.heat_capacity,b.heat_capacity,G,seconds,a.id,b.id)
    end
    -- Profile properties and region geometry are immutable during a session.
    -- A one-entry cache per region avoids repeated logarithms on contiguous
    -- contacts of the same materials without an unbounded pair table.
    local function conductance(j,a,b)
        local x,y=a.id,b.id
        if x>y then x,y=y,x end
        if j.g_a==x and j.g_b==y then return j.g_value end
        local G=physics.interface_conductance(a.conductivity,b.conductivity,j.area,j.distance)
        j.g_a,j.g_b,j.g_value=x,y,G
        return G
    end
    local function begin(j,frame)
        local task={job=j,deadline=frame+j.timeout,phase="exchange"}
        if j.kind=="energy" then
            if provider.apply_energy(j.x,j.y,j.a.id,j.heat_j) then return task end
        elseif j.kind=="phase_retry" then
            if provider.retry_charged_phase(j.x,j.y,j.a.id) then return task end
        elseif j.kind=="phase_source" then
            if provider.exchange_phase_source(j.x,j.y,j.a.id,j.target,j.G,j.a.heat_capacity,j.seconds) then return task end
        elseif j.kind=="source" then
            if provider.exchange_source_rect(j.x,j.y,j.w,j.h,j.target,j.G,j.a.heat_capacity,j.seconds,j.a.id) then
                return task
            end
        elseif j.kind=="region" then
            if not j.samples or frame>=j.sample_until or j.sample_edges<=0 then
                j.samples=nil
                if provider.scan_materials(j.x,j.y,j.w,j.h) then
                    task.phase="scan"
                    return task
                end
                return
            end
            local entries={}
            if j.universal_contacts then
                -- One explicit phase pair / reservoir exchange OR one batch
                -- of sensible pairs per turn; never mix ownership of mailbox.
                local count=math.min(SAMPLE_EDGES,j.edges-j.edge,j.sample_edges)
                for _=1,count do
                    local edge=j.edge
                    local x,y,axis,ai,bi
                    if edge<j.horizontal then
                        x=edge%(j.w-1); y=math.floor(edge/(j.w-1)); axis=0
                        ai=y*j.w+x; bi=ai+1
                    else
                        local vertical=edge-j.horizontal
                        x=vertical%j.w; y=math.floor(vertical/j.w); axis=1
                        ai=y*j.w+x; bi=ai+j.w
                    end
                    local a,b=by_id[tonumber(j.samples[ai])],by_id[tonumber(j.samples[bi])]
                    local ax,ay=j.x+x,j.y+y
                    local bx,by=ax+(axis==0 and 1 or 0),ay+(axis==1 and 1 or 0)
                    local owned=not (axis==0 and j.skip_top and y==0)
                        and not (axis==1 and j.skip_left and x==0)
                    local along=axis==0 and ax or ay
                    local G=owned and a and b and along%512~=511 and
                        not (reservoirs[a.id] and reservoirs[b.id]) and conductance(j,a,b)
                    if G and G>0 then
                        local target,hot,tx,ty,hx,hy
                        if reservoirs[a.id] and not reservoirs[b.id] then
                            target,hot,tx,ty,hx,hy=b,a,bx,by,ax,ay
                        elseif reservoirs[b.id] and not reservoirs[a.id] then
                            target,hot,tx,ty,hx,hy=a,b,ax,ay,bx,by
                        end
                        local phase_pair=phase_rules.manages(a.id) or phase_rules.manages(b.id)
                        -- Flush a pending sensible batch before a separate
                        -- transaction, without consuming this edge prematurely.
                        if (target or phase_pair) and #entries>0 then break end
                        j.edge=j.edge+1
                        j.sample_edges=j.sample_edges-1
                        if target then
                            if provider.get(hx,hy) then
                                task.phase="reservoir_check"
                                task.target,task.hot=target,hot
                                task.tx,task.ty,task.G=tx,ty,G
                                return task
                            end
                        elseif phase_pair then
                            if exchange(axis==0 and "horizontal" or "vertical",ax,ay,a,b,G,j.seconds) then
                                task.phase="pair_conversion"
                                return task
                            end
                        else
                            entries[#entries+1]={x=ax,y=ay,axis=axis,a=a.id,b=b.id,
                                ca=a.heat_capacity,cb=b.heat_capacity,G=G}
                            if #entries>=REGION_BATCH then break end
                        end
                    else
                        j.edge=j.edge+1
                        j.sample_edges=j.sample_edges-1
                    end
                end
                if j.edge>=j.edges then j.edge=0; j.samples=nil end
                if #entries>0 and provider.exchange_batch(entries,j.seconds) then
                    task.phase="batch"
                    task.remaining=#entries
                    task.limit=frame+math.max(j.timeout,math.min(BATCH_FRAMES,j.timeout*#entries))
                    return task
                end
                return
            end
            -- Inspect a bounded run of edges; one native batch per turn.
            local count=math.min(REGION_BATCH,j.edges-j.edge,j.sample_edges)
            for _=1,count do
                local edge=j.edge
                j.edge=j.edge+1
                j.sample_edges=j.sample_edges-1
                local x,y,axis,ai,bi
                if edge<j.horizontal then
                    x=edge%(j.w-1)
                    y=math.floor(edge/(j.w-1))
                    axis=0
                    ai=y*j.w+x
                    bi=ai+1
                else
                    edge=edge-j.horizontal
                    x=edge%j.w
                    y=math.floor(edge/j.w)
                    axis=1
                    ai=y*j.w+x
                    bi=ai+j.w
                end
                local a,b=by_id[tonumber(j.samples[ai])],by_id[tonumber(j.samples[bi])]
                x,y=j.x+x,j.y+y
                local along=axis==1 and y or x
                local owned=not (axis==0 and j.skip_top and y==j.y)
                    and not (axis==1 and j.skip_left and x==j.x)
                if owned and a and b and along%512~=511 then
                    local G=conductance(j,a,b)
                    if G and G>0 then
                        entries[#entries+1]={x=x,y=y,axis=axis,a=a.id,b=b.id,
                            ca=a.heat_capacity,cb=b.heat_capacity,G=G}
                    end
                end
            end
            if j.edge>=j.edges then j.edge=0; j.samples=nil end
            if #entries>0 and provider.exchange_batch(entries,j.seconds) then
                task.phase="batch"
                task.remaining=#entries
                task.limit=frame+math.max(j.timeout,math.min(BATCH_FRAMES,j.timeout*#entries))
                return task
            end
        elseif exchange(j.kind,j.x,j.y,j.a,j.b,j.G,j.seconds) then
            return task
        end
    end
    local function begin_public(frame)
        local j=table.remove(queue,1)
        if not j then return end
        prefer_public=false
        local ok,err
        if j.kind=="get" then ok,err=provider.get(j.x,j.y)
        elseif j.kind=="set" then ok,err=provider.set(j.x,j.y,j.value)
        elseif j.kind=="clear" then ok,err=provider.clear(j.x,j.y)
        elseif j.kind=="energy" then ok,err=provider.apply_energy(j.x,j.y,j.a.id,j.heat_j)
        elseif j.kind=="phase_retry" then ok,err=provider.retry_charged_phase(j.x,j.y,j.a.id)
        elseif j.kind=="phase_source" then
            ok,err=provider.exchange_phase_source(j.x,j.y,j.a.id,j.target,j.G,j.a.heat_capacity,j.seconds)
        elseif j.kind=="source" then
            ok,err=provider.exchange_source(j.x,j.y,j.target,j.G,j.a.heat_capacity,j.seconds,j.a.id)
        else ok,err=exchange(j.kind,j.x,j.y,j.a,j.b,j.G,j.seconds) end
        if not ok then resolve(j.ticket,"rejected",err); return end
        j.ticket.status="pending"
        active={job=j,deadline=frame+j.timeout,phase="exchange"}
    end
    local function finish(frame,status,a,b,c,suspend)
        local j=active.job
        -- Preserve the existing wire ABI (flat tables); identify semantic
        -- phases from the actual material IDs, never from temperature alone.
        if status=="ok" and type(a)=="number" and type(b)=="number" and by_id[b] then
            c=c or {}
            c.phase=by_id[b].class
        elseif (status=="converted" or status=="transition_required" or status=="phase_charged"
            or status=="transition_revalidated") and type(a)=="table" then
            local from,to=by_id[a.from],by_id[a.to]
            a.from_phase=from and from.class or nil
            a.to_phase=to and to.class or nil
        end
        suspend=suspend or status=="converted_unconfirmed"
        if j.ticket then resolve(j.ticket,status or "invalid",a,b,c)
        elseif not suspend then j.due=frame+j.interval end
        active=nil
        if suspend then
            -- A destination may already belong to the world. Preserve its thermal
            -- state; do not reset the provider or replay the recurring contact.
            suspended=true
            running=false
            for _,queued in ipairs(queue) do resolve(queued.ticket,"session_suspended") end
            queue={}
        end
    end
    local function conversion_may_be_pending(task)
        if task.phase=="conversion" or task.phase=="pair_conversion" then return true end
        local j=task.job
        -- Explicit pair conversion follows the world configuration, not the
        -- per-request option. A region batch cannot replace a cell.
        return (j.kind=="horizontal" or j.kind=="vertical")
            and (in_place_gas or cross_class)
            and (phase_rules.manages(j.a.id) or phase_rules.manages(j.b.id))
    end
    local function invalidate_requests(active_status,queued_status)
        if active then
            -- Stop Lua ownership only. The native gate controls any later
            -- cancellation/reset; do not clear an uncertain transaction.
            if active.job.ticket then resolve(active.job.ticket,active_status) end
            active=nil
        end
        for _,j in ipairs(queue) do resolve(j.ticket,queued_status) end
        queue={}
        prefer_public=true
    end
    function scheduler.stop()
        running=false
        suspended=true
        invalidate_requests("world_reset_unconfirmed","world_reset")
    end
    function scheduler.suspend()
        running=false
        suspended=true
        invalidate_requests("timeout_unconfirmed","session_suspended")
    end
    function scheduler.update(frame)
        if not running or not integer(frame,0,2147483647) or frame==last then return end
        if last and frame<last then
            scheduler.suspend()
            return
        end
        last=frame
        refresh_automatic(frame)
        if active then
            local j=active.job
            if active.phase=="scan" then
                local status,ids=provider.scan_poll(frame>=active.deadline)
                if status=="pending" then return end
                if status=="complete" or status=="partial" then
                    j.samples=ids
                    j.sample_until=frame+SAMPLE_FRAMES
                    -- A hot window inspects up to one full sampled region;
                    -- each subsequent turn still examines at most 256 edges.
                    j.sample_edges=j.universal_contacts and j.edges or SAMPLE_EDGES
                end
                finish(frame)
                return
            elseif active.phase=="batch" then
                local skip=frame>=active.deadline and active.remaining or 0
                local status,stats=provider.batch_poll(frame>=active.limit,skip)
                if status=="pending" then
                    if stats.remaining~=active.remaining then
                        active.remaining=stats.remaining
                        active.deadline=frame+j.timeout
                    end
                    return
                end
                finish(frame)
                return
            end
            local status,proposal,material,details=provider.poll()
            if active.phase=="reservoir_check" then
                if status=="pending" and frame<active.deadline then return end
                if status=="pending" then
                    local canceled=provider.cancel()
                    finish(frame,canceled and "timeout_unconfirmed" or "session_suspended",nil,nil,nil,not canceled)
                    return
                end
                -- Revalidate the reservoir ID and read its actual temperature.
                -- The subsequent filtered visit validates the target. These
                -- are two visits, not a conservative atomic pair.
                if status=="ok" and material==active.hot.id and temperature(proposal) then
                    local target=active.target
                    local accepted
                    if phase_rules.manages(target.id) then
                        accepted=provider.exchange_phase_source(active.tx,active.ty,target.id,
                            proposal,active.G,target.heat_capacity,j.seconds)
                    else
                        accepted=provider.exchange_source(active.tx,active.ty,
                            proposal,active.G,target.heat_capacity,j.seconds,target.id)
                    end
                    if accepted then
                        active.phase="reservoir_exchange"
                        active.deadline=frame+j.timeout
                        return
                    end
                end
                finish(frame)
                return
            end
            if status=="transition_required" and (not j.ticket or j.convert)
                and (in_place_gas or cross_class) and active.phase~="conversion"
                and (j.kind=="energy" or j.kind=="phase_source" or j.kind=="phase_retry"
                    or active.phase=="reservoir_exchange") then
                local prepared=phase_rules.prepare_conversion(proposal)
                local destination=prepared and by_id[prepared.material]
                local accepted
                if destination then
                    if cross_class then
                        accepted=provider.commit_cross_transition(destination.heat_capacity,in_place_gas)
                    else
                        accepted=provider.commit_gas_transition(destination.heat_capacity)
                    end
                end
                if accepted then
                    active.phase="conversion"
                    active.deadline=frame+j.timeout
                    return
                end
            end
            if status=="pending" then
                if frame<active.deadline then return end
                if conversion_may_be_pending(active) then
                    -- A waiting solidification is not an uncertain mutation.
                    -- The native expiry routine acquires the dispatch gate and
                    -- side lock; a busy/quarantined/terminal ticket is untouched.
                    if provider.expire_deferred_solid_transition and provider.expire_deferred_solid_transition() then
                        local terminal,value,material,details=provider.poll()
                        if terminal=="phase_charged" then
                            finish(frame,terminal,value,material,details)
                        elseif terminal=="unsupported" then
                            finish(frame,"solid_transition_deferred")
                        else
                            finish(frame,"timeout_unconfirmed",nil,nil,nil,true)
                        end
                        return
                    end
                    -- A terminal result can have arrived since the first poll.
                    local terminal,value,material,details=provider.poll()
                    if terminal~="pending" and terminal~="idle" and terminal~="invalid" then
                        finish(frame,terminal,value,material,details)
                        return
                    end
                    -- Never clear a possibly committed native solidification.
                    -- Suspend the controller on unresolved uncertainty instead.
                    finish(frame,"timeout_unconfirmed",nil,nil,nil,true)
                    return
                end
                if j.ticket then
                    local canceled=provider.cancel()
                    -- Completion may race cancellation. Do not claim rollback.
                    finish(frame,"timeout_unconfirmed",nil,nil,nil,not canceled)
                    return
                end
                if j.kind=="source" then
                    local terminal,value,mat,info=provider.finish_batch()
                    if terminal=="pending" or terminal=="idle" or terminal=="invalid" then
                        finish(frame,"timeout_unconfirmed",nil,nil,nil,true)
                    else finish(frame,terminal,value,mat,info) end
                    return
                end
                local canceled=provider.cancel()
                finish(frame,"timeout_unconfirmed",nil,nil,nil,not canceled)
                return
            end
            finish(frame,status,proposal,material,details)
            return
        end
        -- Alternate public and due recurring jobs when both have work.
        -- At most one submission attempt per frame, no accumulated catch-up.
        if prefer_public and #queue>0 then begin_public(frame); return end
        for _=1,#jobs do
            local j=jobs[cursor]
            cursor=cursor%#jobs+1
            if frame>=j.due then
                prefer_public=true
                active=begin(j,frame)
                if not active then j.due=frame+j.interval end
                return
            end
        end
        if #queue>0 then begin_public(frame) end
    end
    return scheduler
end
return M
