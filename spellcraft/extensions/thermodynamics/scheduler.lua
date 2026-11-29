-- EXT-003: recurring contacts and bounded neighbor discovery over V8.
-- The scheduler owns the provider's single mailbox while active.
local M={}
local physics=dofile("mods/spellcraft/extensions/thermodynamics/physics.lua")
local LIMIT=256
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

function M.new(provider,config)
    if type(config)~="table" or type(config.materials)~="table" or type(config.contacts)~="table" then
        return nil,"invalid thermal configuration"
    end
    local profiles,names,by_id={},{},{}
    for name,p in pairs(config.materials) do
        if #names>=LIMIT or type(name)~="string" or name=="" or type(p)~="table"
            or not temperature(p.temperature) or not finite(p.conductivity) or p.conductivity<0
            or not finite(p.heat_capacity) or p.heat_capacity<=0 then
            return nil,"invalid material profile"
        end
        local id=provider.material_id(name)
        if not id or by_id[id] then return nil,"invalid or duplicate material ID" end
        local profile={id=id,temperature=p.temperature,conductivity=p.conductivity,heat_capacity=p.heat_capacity}
        profiles[name]=profile
        by_id[id]=profile
        names[#names+1]=name
    end
    table.sort(names)
    local count=0
    for k in pairs(config.contacts) do
        if not integer(k,1,LIMIT) then return nil,"invalid contact list" end
        count=count+1
    end
    local jobs={}
    for i=1,count do
        local j=config.contacts[i]
        if type(j)~="table" or not coord(j.x) or not coord(j.y)
            or not finite(j.seconds) or j.seconds<=0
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
        elseif j.kind=="source" then
            local p=profiles[j.material]
            local w,h=dimensions(j)
            if not p or not temperature(j.target) or not w then
                return nil,"invalid source region or profile"
            end
            local f,err=physics.source_fraction(j.conductance,p.heat_capacity,j.seconds)
            if f==nil then return nil,err end
            job.kind="source"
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
    local active,cursor,last=nil,1,nil
    local scheduler={}
    function scheduler.start()
        -- Call only immediately after provider.reset() for a new world.
        for _,name in ipairs(names) do
            local p=profiles[name]
            local ok,err=provider.set_material_default(p.id,p.temperature)
            if not ok then return nil,err end
        end
        return true
    end
    local function exchange(axis,x,y,a,b,G,seconds)
        local fn=axis=="vertical" and provider.exchange_pair_vertical or provider.exchange_pair
        return fn(x,y,a.heat_capacity,b.heat_capacity,G,seconds,a.id,b.id)
    end
    local function begin(j,frame)
        local task={job=j,deadline=frame+j.timeout,phase="exchange"}
        if j.kind=="source" then
            if provider.exchange_source_rect(j.x,j.y,j.w,j.h,j.target,j.G,j.a.heat_capacity,j.seconds,j.a.id) then
                return task
            end
        elseif j.kind=="region" then
            -- Visit one edge per turn, not all edges in a frame.
            local edge=j.edge
            j.edge=(edge+1)%j.edges
            local x,y,axis
            if edge<j.horizontal then
                x=j.x+edge%(j.w-1)
                y=j.y+math.floor(edge/(j.w-1))
                axis="horizontal"
                if x%512==511 then return end
            else
                edge=edge-j.horizontal
                x=j.x+edge%j.w
                y=j.y+math.floor(edge/j.w)
                axis="vertical"
                if y%512==511 then return end
            end
            if provider.get(x,y) then
                task.phase="sample_a"
                task.x,task.y,task.axis=x,y,axis
                return task
            end
        elseif exchange(j.kind,j.x,j.y,j.a,j.b,j.G,j.seconds) then
            return task
        end
    end
    local function finish(frame)
        active.job.due=frame+active.job.interval
        active=nil
    end
    function scheduler.update(frame)
        if #jobs==0 or not integer(frame,0,2147483647) or frame==last then return end
        if last and frame<last then
            if active then provider.cancel(); active=nil end
            for _,j in ipairs(jobs) do j.due=frame end
        end
        last=frame
        if active then
            local status,_,id=provider.poll()
            if status=="pending" then
                if frame<active.deadline then return end
                if active.job.kind=="source" then provider.finish_batch() else provider.cancel() end
                finish(frame)
                return
            end
            local j=active.job
            if active.phase=="sample_a" and status=="ok" and by_id[id] then
                active.a=by_id[id]
                local bx=active.x+(active.axis=="horizontal" and 1 or 0)
                local by=active.y+(active.axis=="vertical" and 1 or 0)
                if provider.get(bx,by) then
                    active.phase="sample_b"
                    active.deadline=frame+j.timeout
                    return
                end
            elseif active.phase=="sample_b" and status=="ok" and by_id[id] then
                local a,b=active.a,by_id[id]
                local G=physics.interface_conductance(a.conductivity,b.conductivity,j.area,j.distance)
                if G and G>0 and exchange(active.axis,active.x,active.y,a,b,G,j.seconds) then
                    active.phase="exchange"
                    active.deadline=frame+j.timeout
                    return
                end
            end
            finish(frame)
            return
        end
        -- At most one submission attempt per frame, no accumulated catch-up.
        for _=1,#jobs do
            local j=jobs[cursor]
            cursor=cursor%#jobs+1
            if frame>=j.due then
                active=begin(j,frame)
                if not active then j.due=frame+j.interval end
                return
            end
        end
    end
    return scheduler
end
return M
