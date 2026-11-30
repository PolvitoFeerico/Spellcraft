-- EXT-003: bounded inter-VM transport using Noita's shared Globals.
-- Only the init.lua owner calls scheduler.api; clients never attach native code.
local M={}
local PREFIX="spellcraft_ext003_bridge_v1_"
local SLOTS,SCAN,ADMIT,TTL,HEARTBEAT=32,8,2,600,120
local HEARTBEAT_INTERVAL=30
local MAX_INT=2147483647
local MAX_WIRE=2048
local arity={get_temperature=3,set_temperature=4,clear_temperature=3,
    apply_energy=5,retry_charged_phase=4,exchange_source=7,exchange_pair=9}
local unpack_values=unpack or table.unpack
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function integer(n,lo,hi) return finite(n) and n>=lo and n<=hi and n==math.floor(n) end
local function read(k) return GlobalsGetValue(PREFIX..k,"") end
local function write(k,v) GlobalsSetValue(PREFIX..k,v) end
local function slot(i) return "slot_"..i end
local function supported()
    return type(GlobalsGetValue)=="function" and type(GlobalsSetValue)=="function"
        and type(GameGetFrameNum)=="function"
end
local function frame()
    local n=GameGetFrameNum()
    if integer(n,0,MAX_INT) then return n end
end
-- Hex string tokens avoid quotes and XML delimiters in saved Globals.
-- Only nil, booleans, finite doubles, strings and flat string-keyed tables.
local function encode(v,out,depth)
    local t=type(v)
    if t=="nil" then out[#out+1]="z"
    elseif t=="boolean" then out[#out+1]=v and "b1" or "b0"
    elseif t=="number" and finite(v) then
        local n=string.format("%.17g",v)
        if not n:match("^[%d%.eE%+%-]+$") or tonumber(n)~=v then return false end
        out[#out+1]="n"..n
    elseif t=="string" and #v<=128 then
        out[#out+1]="s"..v:gsub(".",function(c) return string.format("%02x",c:byte()) end)
    elseif t=="table" and depth==0 then
        local keys={}
        for k,value in pairs(v) do
            if type(k)~="string" or #k>128 or type(value)=="table" or #keys>=16 then return false end
            keys[#keys+1]=k
        end
        table.sort(keys)
        out[#out+1]="t"..#keys
        for _,k in ipairs(keys) do
            if not encode(k,out,1) or not encode(v[k],out,1) then return false end
        end
    else return false end
    return true
end
local function pack(...)
    local count=select("#",...)
    if count>10 then return nil end
    local out={tostring(count)}
    for i=1,count do
        local value=select(i,...)
        if not encode(value,out,0) then return nil end
    end
    local wire=table.concat(out,";")
    if #wire<=MAX_WIRE then return wire end
end
local function unpack_wire(wire)
    if type(wire)~="string" or #wire>MAX_WIRE then return nil end
    local tokens={}
    for item in (wire..";"):gmatch("(.-);") do
        tokens[#tokens+1]=item
        if #tokens>340 then return nil end
    end
    local count=tonumber(tokens[1])
    if not integer(count,0,10) then return nil end
    local pos=2
    local function decode(depth)
        local tok=tokens[pos]
        pos=pos+1
        if not tok then return false end
        local tag,value=tok:sub(1,1),tok:sub(2)
        if tok=="z" then return true,nil end
        if tok=="b0" or tok=="b1" then return true,tok=="b1" end
        if tag=="n" and value:match("^[%d%.eE%+%-]+$") then
            local n=tonumber(value)
            if finite(n) then return true,n end
        elseif tag=="s" and #value<=256 and #value%2==0 and not value:find("[^0-9a-f]") then
            return true,(value:gsub("..",function(h) return string.char(tonumber(h,16)) end))
        elseif tag=="t" and depth==0 then
            local n=tonumber(value)
            if not integer(n,0,16) then return false end
            local result={}
            for i=1,n do
                local ok,k=decode(1)
                if not ok or type(k)~="string" or result[k]~=nil then return false end
                local valid,v=decode(1)
                if not valid or v==nil then return false end
                result[k]=v
            end
            return true,result
        end
        return false
    end
    local values={n=count}
    for i=1,count do
        local ok,value=decode(0)
        if not ok then return nil end
        values[i]=value
    end
    if pos~=#tokens+1 then return nil end
    return values
end
local function record(epoch,seq,phase,at,payload)
    return table.concat({epoch,seq,phase,at,payload or ""},"|")
end
local function parse(raw)
    if type(raw)~="string" or #raw>MAX_WIRE+80 then return nil end
    local epoch,seq,phase,at,payload=raw:match("^(%d+)|(%d+)|([qpd])|(%d+)|(.*)$")
    epoch,seq,at=tonumber(epoch),tonumber(seq),tonumber(at)
    if not integer(epoch,1,MAX_INT) or not integer(seq,1,MAX_INT)
        or not integer(at,0,MAX_INT) then return nil end
    return {epoch=epoch,seq=seq,phase=phase,at=at,payload=payload}
end
local function live()
    if not supported() then return nil end
    local now=frame()
    local epoch=tonumber(read("ready"))
    local heartbeat=tonumber(read("heartbeat"))
    if not now or not integer(epoch,1,MAX_INT) or not integer(heartbeat,0,now)
        or now-heartbeat>HEARTBEAT then return nil end
    return epoch,now
end
function M.disable()
    if supported() then write("ready","0") end
end
function M.client()
    if not live() then return nil,"thermodynamics unavailable" end
    local api={version=1,transport="globals"}
    function api.available() return live()~=nil end
    local function submit(op,...)
        local epoch,now=live()
        if not epoch then return nil,"thermodynamics unavailable" end
        local count=arity[op]
        if not count or select("#",...)~=count then return nil,"invalid request arity" end
        local payload=pack(op,...)
        if not payload then return nil,"invalid bridge arguments" end
        local old=tonumber(read("sequence"))
        if not integer(old,0,MAX_INT-1) then return nil,"bridge sequence exhausted" end
        local seq=old+1
        local chosen
        for k=0,SLOTS-1 do
            local i=(old+k)%SLOTS+1
            local raw=read(slot(i))
            local r=parse(raw)
            if raw=="" or (r and (r.epoch~=epoch
                or (r.phase=="d" and now>=r.at and now-r.at>=TTL))) then
                chosen=i
                break
            end
        end
        if not chosen then return nil,"thermal bridge full" end
        -- Assumes ordinary serialized game Lua callbacks; no CAS in Globals.
        -- One complete record is the publication point. No yields or callbacks.
        write("sequence",tostring(seq))
        write(slot(chosen),record(epoch,seq,"q",now,payload))
        local cached
        local function done(status,a,b,c)
            cached={status,a,b,c}
            return status,a,b,c
        end
        return {poll=function()
            if cached then return unpack_values(cached,1,4) end
            local current=live()
            if current~=epoch then return done("world_reset_unconfirmed") end
            local r=parse(read(slot(chosen)))
            if not r or r.epoch~=epoch or r.seq~=seq then return done("result_expired_unconfirmed") end
            if r.phase=="q" then return "queued" end
            if r.phase=="p" then return "pending" end
            local values=unpack_wire(r.payload)
            -- Cache once consumed; reuse slot only after matching terminal record.
            write(slot(chosen),"")
            if not values or values.n~=4 or type(values[1])~="string" then
                return done("result_unconfirmed")
            end
            return done(values[1],values[2],values[3],values[4])
        end}
    end
    function api.get_temperature(x,y,options) return submit("get_temperature",x,y,options) end
    function api.set_temperature(x,y,celsius,options) return submit("set_temperature",x,y,celsius,options) end
    function api.clear_temperature(x,y,options) return submit("clear_temperature",x,y,options) end
    function api.apply_energy(x,y,material,heat_j,options) return submit("apply_energy",x,y,material,heat_j,options) end
    function api.retry_charged_phase(x,y,material,options) return submit("retry_charged_phase",x,y,material,options) end
    function api.exchange_source(x,y,material,target,G,seconds,options)
        return submit("exchange_source",x,y,material,target,G,seconds,options)
    end
    function api.exchange_pair(x,y,axis,a,b,area,distance,seconds,options)
        return submit("exchange_pair",x,y,axis,a,b,area,distance,seconds,options)
    end
    return api
end
function M.start(api)
    if not supported() or not api or api.version~=1 or not api.available() then return nil end
    local now=frame()
    if not now then return nil end
    M.disable()
    local raw=read("epoch")
    local previous=raw=="" and 0 or tonumber(raw)
    if not integer(previous,0,MAX_INT-1) then return nil,"bridge epoch exhausted" end
    local epoch=previous+1
    write("epoch",tostring(epoch))
    write("sequence","0")
    for i=1,SLOTS do write(slot(i),"") end
    local active={}
    local cursor,last=1,now
    local seen_sequence,remaining,last_heartbeat=0,0,now
    local owner={}
    local function result(i,r,at,status,a,b,c)
        -- The matching record must still be ours; never overwrite a newer ID.
        local current=parse(read(slot(i)))
        if not current or current.epoch~=epoch or current.seq~=r.seq then return end
        local payload=pack(status,a,b,c) or pack("result_unconfirmed",nil,nil,nil)
        write(slot(i),record(epoch,r.seq,"d",at,payload))
    end
    function owner.stop()
        if tonumber(read("ready"))==epoch then M.disable() end
        active={}
    end
    function owner.update(at)
        if not integer(at,last,MAX_INT) or not api.available() or tonumber(read("ready"))~=epoch then
            return false
        end
        last=at
        -- Poll only tickets already accepted by the single owner scheduler.
        for i,t in pairs(active) do
            local status,a,b,c=t.ticket.poll()
            if status~="queued" and status~="pending" then
                result(i,t,at,status,a,b,c)
                active[i]=nil
            end
        end
        -- Under the serialized-callback contract, sequence changes precede
        -- slot publication in the same uninterrupted producer callback.
        local sequence=tonumber(read("sequence"))
        if not integer(sequence,seen_sequence,MAX_INT) then return false end
        if sequence~=seen_sequence then
            seen_sequence=sequence
            remaining=SLOTS
        end
        local admitted=0
        for k=1,math.min(SCAN,remaining) do
            local i=cursor
            cursor=cursor%SLOTS+1
            remaining=remaining-1
            local r=parse(read(slot(i)))
            if r and r.epoch==epoch and r.phase=="q" and not active[i] then
                if at<r.at or at-r.at>=TTL then
                    result(i,r,at,"expired_queued")
                else
                    local values=unpack_wire(r.payload)
                    local op=values and values[1]
                    local n=type(op)=="string" and arity[op]
                    if not n or values.n~=n+1 then
                        result(i,r,at,"rejected","invalid bridge request")
                    else
                        -- Claim before dispatch. A crash cannot replay claimed work.
                        write(slot(i),record(epoch,r.seq,"p",at,""))
                        local ok,ticket,err=pcall(api[op],unpack_values(values,2,values.n))
                        if not ok then result(i,r,at,"dispatch_unconfirmed")
                        elseif not ticket then result(i,r,at,"rejected",err)
                        else active[i]={seq=r.seq,ticket=ticket} end
                        admitted=admitted+1
                        if admitted>=ADMIT then break end
                    end
                end
            end
        end
        if at-last_heartbeat>=HEARTBEAT_INTERVAL then
            write("heartbeat",tostring(at))
            last_heartbeat=at
        end
        return true
    end
    write("heartbeat",tostring(now))
    write("ready",tostring(epoch))
    return owner
end
return M
