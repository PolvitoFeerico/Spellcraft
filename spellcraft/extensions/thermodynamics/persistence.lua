-- EXT-003: bounded thermal chunk appendix codec, owner Lua context only.
-- No native attachment, filesystem access, worker callback or world mutation.
-- Not connected to save/load until native ownership and buffer limits are verified.
local M={}
local ffi=require("ffi")
local bit=require("bit")
local phase=dofile("mods/spellcraft/extensions/thermodynamics/phase.lua")
local MAGIC="SCTHERM1"
local U32=4294967296
local MAX_PREFIX=8*1024*1024
local MAX_MANIFEST=65536
local MAX_RECORDS=32768
local HEADER,RECORD=32,24
local MAX_APPENDIX=HEADER+MAX_MANIFEST+MAX_RECORDS*RECORD+4
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function integer(v,lo,hi)
    return finite(v) and v>=lo and v<=hi and v==math.floor(v)
end
local function coord(v) return integer(v,-2147483648,2147483647) end
local function temperature(v) return finite(v) and v>=-273.15 end
local function u16(n)
    return string.char(n%256,math.floor(n/256)%256)
end
local function u32(n)
    n=n%U32
    return string.char(n%256,math.floor(n/256)%256,
        math.floor(n/65536)%256,math.floor(n/16777216)%256)
end
local function get16(s,p)
    local a,b=s:byte(p,p+1)
    return a+b*256
end
local function get32(s,p)
    local a,b,c,d=s:byte(p,p+3)
    return a+b*256+c*65536+d*16777216
end
local function f64(v)
    return ffi.string(ffi.new("double[1]",v),8)
end
local function read64(s,p,scratch)
    ffi.copy(scratch,s:sub(p,p+7),8)
    return tonumber(scratch[0])
end
local crc_table={}
for n=0,255 do
    local c=n
    for _=1,8 do
        local low=bit.band(c,1)
        c=bit.rshift(c,1)
        if low~=0 then c=bit.bxor(c,0xedb88320) end
    end
    crc_table[n]=c
end
local function crc32(s)
    local c=-1
    for i=1,#s do
        c=bit.bxor(bit.rshift(c,8),crc_table[bit.band(bit.bxor(c,s:byte(i)),255)])
    end
    return bit.bnot(c)%U32
end
local function valid_prefix(prefix)
    return type(prefix)=="string" and #prefix>0 and #prefix<=MAX_PREFIX
end
-- Entire physical configuration is canonicalized by material name, never by
-- transient engine material ID. Keep the exact bytes, not just a profile hash.
local function manifest_for(config)
    if type(config)~="table" or type(config.materials)~="table" then
        return nil,"invalid persistence configuration"
    end
    local names,profiles,rules={}, {}, {}
    for name,p in pairs(config.materials) do
        if #names>=256 or type(name)~="string" or #name<1 or #name>128
            or name:find("%z") or type(p)~="table" or not temperature(p.temperature)
            or not finite(p.conductivity) or p.conductivity<0
            or not finite(p.heat_capacity) or p.heat_capacity<=0 then
            return nil,"invalid persistence profile"
        end
        names[#names+1]=name
    end
    table.sort(names)
    for id,name in ipairs(names) do
        local p=config.materials[name]
        profiles[name]={id=id,temperature=p.temperature,conductivity=p.conductivity,
            heat_capacity=p.heat_capacity}
        rules[name]={}
    end
    local definitions=config.phase_transitions
    if definitions==nil then definitions={} end
    local registry,err=phase.compile(profiles,definitions)
    if not registry then return nil,err end
    for _,r in ipairs(definitions) do
        local sign=r.direction=="heating" and 1 or -1
        rules[r.from][sign]={destination=profiles[r.to].id,threshold=r.threshold,latent=r.latent_heat}
    end
    local bytes={u16(#names)}
    for _,name in ipairs(names) do
        local p=profiles[name]
        bytes[#bytes+1]=string.char(#name)..name..f64(p.temperature)
            ..f64(p.conductivity)..f64(p.heat_capacity)
        for _,sign in ipairs({1,-1}) do
            local r=rules[name][sign]
            bytes[#bytes+1]=r and ("\1"..u16(r.destination)..f64(r.threshold)..f64(r.latent)) or "\0"
        end
    end
    local manifest=table.concat(bytes)
    if #manifest>MAX_MANIFEST then return nil,"persistence manifest too large" end
    return {bytes=manifest,names=names,profiles=profiles,rules=rules}
end
local function validate(m,r)
    if type(r)~="table" or not integer(r.index,0,262143)
        or (r.class~=1 and r.class~=2) or type(r.material)~="string"
        or not m.profiles[r.material] or not temperature(r.temperature)
        or not finite(r.latent_j) or r.latent_j<0 then
        return nil,"invalid thermal record"
    end
    local direction=r.direction
    if direction==nil or direction==0 then
        if r.latent_j~=0 then return nil,"latent energy without phase" end
        return 0
    end
    if direction~=1 and direction~=-1 then return nil,"invalid phase direction" end
    local rule=m.rules[r.material][direction]
    if not rule or r.temperature~=rule.threshold or r.latent_j<=0 or r.latent_j>rule.latent then
        return nil,"incompatible latent state"
    end
    return direction==1 and 1 or 2
end
function M.new(config)
    if not ffi.abi("le") or ffi.sizeof("double")~=8 then
        return nil,"unsupported persistence number representation"
    end
    local m,err=manifest_for(config)
    if not m then return nil,err end
    local codec={}
    local active
    -- One staged image per owner. On an invalid or overflowing record, discard
    -- the entire capture; never silently publish a truncated set.
    function codec.begin_capture(cx,cy)
        if active then return nil,"thermal capture busy" end
        if not coord(cx) or not coord(cy) then return nil,"invalid chunk coordinates" end
        local records,seen={},{}
        local capture={}
        active=capture
        function capture.discard()
            if active==capture then
                active=nil
                records,seen={},{}
            end
        end
        function capture.add(record)
            if active~=capture then return nil,"capture closed" end
            local dir,why=validate(m,record)
            if dir==nil or seen[record.index] or #records>=MAX_RECORDS then
                capture.discard()
                return nil,why or "duplicate or over-capacity thermal capture"
            end
            seen[record.index]=true
            records[#records+1]=u32(record.index)..u16(m.profiles[record.material].id)
                ..string.char(record.class,dir)..f64(record.temperature)..f64(record.latent_j)
            return true
        end
        -- Accept a copied result from thermal_capture_row, never its pointers.
        -- Runtime IDs are translated to canonical material names in the owner VM.
        -- A failed native call (including contention) invalidates the whole image.
        function capture.add_native_row(first,count,status,bytes)
            if active~=capture then return nil,"capture closed" end
            local function reject(reason)
                capture.discard()
                return nil,reason
            end
            if not integer(first,0,262143) or not integer(count,1,512)
                or first%512+count>512 or not integer(status,0,count)
                or type(bytes)~="string" or #bytes~=status*RECORD then
                return reject("invalid or failed native thermal capture")
            end
            if status==0 then return true end
            if type(CellFactory_GetName)~="function" or type(CellFactory_GetType)~="function" then
                return reject("material resolver unavailable")
            end
            local scratch=ffi.new("double[1]")
            local last=first-1
            for j=1,status do
                local at=1+(j-1)*RECORD
                local index,id=get32(bytes,at),get16(bytes,at+4)
                local class,dir=bytes:byte(at+6,at+7)
                if index<=last or index>=first+count or id==0 or dir>2 then
                    return reject("invalid native thermal record")
                end
                local ok,name=pcall(CellFactory_GetName,id)
                if not ok or type(name)~="string" then return reject("unknown native material") end
                local found,resolved=pcall(CellFactory_GetType,name)
                if not found or resolved~=id then return reject("native material changed") end
                local added,why=capture.add({index=index,material=name,class=class,
                    direction=dir==1 and 1 or (dir==2 and -1 or nil),
                    temperature=read64(bytes,at+8,scratch),latent_j=read64(bytes,at+16,scratch)})
                if not added then return nil,why end
                last=index
            end
            return true
        end
        -- prefix must be the complete original serialized payload of THIS image.
        -- Caller owns that correspondence; CRC cannot establish it independently.
        function capture.seal(prefix)
            if active~=capture then return nil,"capture closed" end
            if not valid_prefix(prefix) then capture.discard(); return nil,"invalid original payload" end
            if #records==0 then capture.discard(); return "" end
            local header=MAGIC..u32(#prefix)..u32(crc32(prefix))..u32(cx)..u32(cy)
                ..u32(#m.bytes)..u32(#records)
            local body=header..m.bytes..table.concat(records)
            capture.discard()
            return body..u32(crc32(body))
        end
        return capture
    end
    -- Decode only after the original reader identified the exact end of prefix.
    -- Returns data, not permission to publish overrides or invoke native setters.
    function codec.decode(cx,cy,prefix,appendix)
        if not coord(cx) or not coord(cy) or not valid_prefix(prefix) then
            return nil,"invalid chunk or original payload"
        end
        if appendix=="" then return {} end
        if type(appendix)~="string" or #appendix<HEADER+4 or #appendix>MAX_APPENDIX
            or appendix:sub(1,8)~=MAGIC then return nil,"unknown thermal appendix" end
        local plen,pcrc=get32(appendix,9),get32(appendix,13)
        local mx,my=get32(appendix,17),get32(appendix,21)
        local ml,count=get32(appendix,25),get32(appendix,29)
        if plen~=#prefix or mx~=cx%U32 or my~=cy%U32
            or ml~=#m.bytes or ml>MAX_MANIFEST or count<1 or count>MAX_RECORDS
            or #appendix~=HEADER+ml+count*RECORD+4 then
            return nil,"thermal appendix bounds or chunk mismatch"
        end
        if pcrc~=crc32(prefix) or get32(appendix,#appendix-3)~=crc32(appendix:sub(1,-5)) then
            return nil,"thermal appendix integrity mismatch"
        end
        if appendix:sub(HEADER+1,HEADER+ml)~=m.bytes then
            return nil,"thermal configuration changed"
        end
        local records,seen={},{}
        local scratch=ffi.new("double[1]")
        for i=1,count do
            local at=HEADER+ml+1+(i-1)*RECORD
            local index=get32(appendix,at)
            local id=get16(appendix,at+4)
            local class,dir=appendix:byte(at+6,at+7)
            if dir>2 or not m.names[id] or seen[index] then
                return nil,"invalid or duplicate persisted cell"
            end
            local r={index=index,material=m.names[id],class=class,
                direction=dir==1 and 1 or (dir==2 and -1 or nil),
                temperature=read64(appendix,at+8,scratch),latent_j=read64(appendix,at+16,scratch)}
            if validate(m,r)==nil then return nil,"invalid persisted phase state" end
            seen[index]=true
            records[i]=r
        end
        return records
    end
    -- Owner-side conversion of a fully validated appendix to native input.
    -- No pointer is serialized, and no restoration is performed here.
    function codec.decode_native(cx,cy,prefix,appendix)
        local records,why=codec.decode(cx,cy,prefix,appendix)
        if not records then return nil,why end
        if #records==0 then return "",0 end
        if type(CellFactory_GetName)~="function" or type(CellFactory_GetType)~="function" then
            return nil,"material resolver unavailable"
        end
        local ids,bytes={},{}
        table.sort(records,function(a,b) return a.index<b.index end)
        for _,r in ipairs(records) do
            local id=ids[r.material]
            if not id then
                local ok,v=pcall(CellFactory_GetType,r.material)
                if not ok or not integer(v,1,65535) then return nil,"unknown native material" end
                local found,name=pcall(CellFactory_GetName,v)
                if not found or name~=r.material then return nil,"native material changed" end
                id=v
                ids[r.material]=v
            end
            local dir=r.direction==1 and 1 or (r.direction==-1 and 2 or 0)
            bytes[#bytes+1]=u32(r.index)..u16(id)..string.char(r.class,dir)
                ..f64(r.temperature)..f64(r.latent_j==0 and 0 or r.latent_j)
        end
        return table.concat(bytes),#records
    end
    return codec
end
return M
