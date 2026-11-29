-- EXT-003: bounded recurring contacts over the native V7 provider.
-- Only one consumer may own the provider mailbox while this scheduler runs.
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

-- Build and validate the entire configuration before registering any defaults.
function M.new(provider,config)
    if type(config)~="table" or type(config.materials)~="table" or type(config.contacts)~="table" then
        return nil,"invalid thermal configuration"
    end
    local profiles,names={},{}
    for name,p in pairs(config.materials) do
        if #names>=LIMIT or type(name)~="string" or name=="" or type(p)~="table"
            or not temperature(p.temperature) or not finite(p.conductivity) or p.conductivity<0
            or not finite(p.heat_capacity) or p.heat_capacity<=0 then
            return nil,"invalid material profile"
        end
        profiles[name]={temperature=p.temperature,conductivity=p.conductivity,heat_capacity=p.heat_capacity}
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
            if not a or not b or (j.axis~="horizontal" and j.axis~="vertical") then
                return nil,"invalid pair profile or axis"
            end
            local along=j.axis=="vertical" and j.y or j.x
            if along==2147483647 or along%512==511 then return nil,"cross-chunk pair" end
            local G,err=physics.interface_conductance(a.conductivity,b.conductivity,j.area,j.distance)
            if G==nil then return nil,err end
            local fa,fb=physics.pair_fractions(a.heat_capacity,b.heat_capacity,G,j.seconds)
            if fa==nil then return nil,fb end
            job.kind=j.axis
            job.ca,job.cb,job.G=a.heat_capacity,b.heat_capacity,G
        elseif j.kind=="source" then
            local p=profiles[j.material]
            local w,h=j.width,j.height
            if w==nil then w=1 end
            if h==nil then h=1 end
            if not p or not temperature(j.target) or not integer(w,1,64) or not integer(h,1,64)
                or j.x+w-1>2147483647 or j.y+h-1>2147483647 then
                return nil,"invalid source region or profile"
            end
            local f,err=physics.source_fraction(j.conductance,p.heat_capacity,j.seconds)
            if f==nil then return nil,err end
            job.kind="source"
            job.w,job.h,job.target,job.G,job.ca=w,h,j.target,j.conductance,p.heat_capacity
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
            local ok,err=provider.set_material_default(name,profiles[name].temperature)
            if not ok then return nil,err end
        end
        return true
    end
    local function submit(j)
        if j.kind=="horizontal" then
            return provider.exchange_pair(j.x,j.y,j.ca,j.cb,j.G,j.seconds)
        elseif j.kind=="vertical" then
            return provider.exchange_pair_vertical(j.x,j.y,j.ca,j.cb,j.G,j.seconds)
        end
        return provider.exchange_source_rect(j.x,j.y,j.w,j.h,j.target,j.G,j.ca,j.seconds)
    end
    function scheduler.update(frame)
        if #jobs==0 or not integer(frame,0,2147483647) or frame==last then return end
        if last and frame<last then
            if active then provider.cancel(); active=nil end
            for _,j in ipairs(jobs) do j.due=frame end
        end
        last=frame
        if active then
            local status=provider.poll()
            if status=="pending" then
                if frame<active.deadline then return end
                if active.job.kind=="source" then provider.finish_batch() else provider.cancel() end
            end
            active.job.due=frame+active.job.interval
            active=nil
            return
        end
        -- At most one submission attempt per frame, no accumulated catch-up.
        for _=1,#jobs do
            local j=jobs[cursor]
            cursor=cursor%#jobs+1
            if frame>=j.due then
                if submit(j) then
                    active={job=j,deadline=frame+j.timeout}
                else
                    j.due=frame+j.interval
                end
                return
            end
        end
    end
    return scheduler
end
return M
