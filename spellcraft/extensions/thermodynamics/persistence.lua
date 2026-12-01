-- EXT-003: bounded thermal chunk appendix codec, owner Lua context only.
-- No native attachment, filesystem access, worker callback or world mutation.
-- Not connected to save/load until native ownership and buffer limits are verified.
local M={}
local ffi=require("ffi")
local bit=require("bit")
local phase=dofile("mods/spellcraft/extensions/thermodynamics/phase.lua")
local MAGIC="SCTHERM2"
local U32=4294967296
local MAX_PREFIX=8*1024*1024
local MAX_MANIFEST=1024*1024 -- per-image palette admission budget
local MAX_RECORDS=131072 -- native table cardinality; buckets may fill earlier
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
-- Canonical signatures use names and exact profile bits, never runtime IDs.
-- Only materials with records in the captured image enter the palette.
local classes={solid=3,powder=1,liquid=1,gas=2,fire=4,plasma=1}
local semantic={solid=1,powder=2,liquid=3,gas=4,fire=5,plasma=6}
local function named(name)
    return type(name)=="string" and #name>=1 and #name<=128 and not name:find("%z")
end
local function name_bytes(name) return string.char(#name)..name end
local function manifest_for(config)
    if type(config)~="table" or type(config.materials)~="table" then
        return nil,"invalid resolved persistence configuration"
    end
    local names,profiles,rules,signatures={},{},{},{}
    for name,p in pairs(config.materials) do
        if #names>=65535 or not named(name) or type(p)~="table"
            or not semantic[p.class] or not temperature(p.temperature)
            or not finite(p.conductivity) or p.conductivity<0
            or not finite(p.heat_capacity) or p.heat_capacity<=0
            or (p.reservoir~=nil and type(p.reservoir)~="boolean")
            or (p.class=="plasma" and (p.carrier~="liquid" or p.reservoir==true)) then
            return nil,"invalid resolved persistence profile"
        end
        names[#names+1]=name
    end
    table.sort(names)
    for id,name in ipairs(names) do
        local p=config.materials[name]
        profiles[name]={id=id,class=p.class,carrier=p.carrier,temperature=p.temperature,
            conductivity=p.conductivity,heat_capacity=p.heat_capacity,reservoir=p.reservoir==true}
        rules[name]={}
    end
    local definitions=config.phase_transitions or {}
    local registry,err=phase.compile(profiles,definitions)
    if not registry then return nil,err end
    for _,r in ipairs(definitions) do
        local sign=r.direction=="heating" and 1 or -1
        rules[r.from][sign]={destination=r.to,threshold=r.threshold,latent=r.latent_heat}
    end
    for _,name in ipairs(names) do
        local p=profiles[name]
        local bytes={name_bytes(name),string.char(semantic[p.class],p.reservoir and 1 or 0),
            f64(p.temperature),f64(p.conductivity),f64(p.heat_capacity)}
        for _,sign in ipairs({1,-1}) do
            local r=rules[name][sign]
            if r then
                local dest=profiles[r.destination]
                bytes[#bytes+1]="\1"..name_bytes(r.destination)..string.char(semantic[dest.class])
                    ..f64(dest.heat_capacity)..f64(r.threshold)..f64(r.latent)
            else bytes[#bytes+1]="\0" end
        end
        signatures[name]=table.concat(bytes)
    end
    return {profiles=profiles,rules=rules,signatures=signatures}
end
local function palette_for(m,used)
    local names,ids,bytes={}, {}, {}
    for name in pairs(used) do names[#names+1]=name end
    table.sort(names)
    if #names>65535 then return nil,"too many material identities" end
    bytes[1]=u16(#names)
    local size=2
    for id,name in ipairs(names) do
        local signature=m.signatures[name]
        size=size+2+#signature
        if size>MAX_MANIFEST then return nil,"thermal palette exceeds admission budget" end
        bytes[#bytes+1]=u16(#signature)..signature
        ids[name]=id
    end
    return table.concat(bytes),ids
end
local function decode_palette(m,bytes)
    if #bytes<2 then return nil,"missing thermal palette" end
    local count=get16(bytes,1)
    local names,pos,last={},3,nil
    if count==0 then return nil,"empty thermal palette" end
    for i=1,count do
        if pos+1>#bytes then return nil,"truncated thermal palette" end
        local size=get16(bytes,pos)
        pos=pos+2
        if size<2 or size>#bytes-pos+1 then return nil,"invalid signature length" end
        local n=bytes:byte(pos)
        if n<1 or n>=size then return nil,"invalid signature name" end
        local name=bytes:sub(pos+1,pos+n)
        if (last and name<=last) or bytes:sub(pos,pos+size-1)~=m.signatures[name] then
            return nil,"thermal profile or rule changed"
        end
        names[i]=name
        last=name
        pos=pos+size
    end
    if pos~=#bytes+1 then return nil,"trailing palette bytes" end
    return names
end
local function validate(m,r)
    if type(r)~="table" or not integer(r.index,0,262143)
        or (r.class~=1 and r.class~=2) or type(r.material)~="string"
        or not m.profiles[r.material] or not temperature(r.temperature)
        or not finite(r.latent_j) or r.latent_j<0 then
        return nil,"invalid thermal record"
    end
    if classes[m.profiles[r.material].class]~=r.class then return nil,"material carrier mismatch" end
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
    -- Copy once to native-owned storage before world loading. Stable names
    -- determine ordering; the index table is transient and never serialized.
    function codec.native_catalog(provider)
        local names,index,entries={}, {}, {}
        for name in pairs(m.signatures) do names[#names+1]=name end
        table.sort(names)
        local pos=262144
        for _,name in ipairs(names) do
            local id=provider.material_id(name)
            local sig=m.signatures[name]
            if not integer(id,1,65535) or index[id] or #sig>512 then return nil,"invalid native persistence identity" end
            index[id]=pos
            entries[#entries+1]=u16(id)..u16(#sig)..sig
            pos=pos+4+#sig
            if pos>33554432 then return nil,"native persistence catalogue too large" end
        end
        local offsets={}
        for id=0,65535 do offsets[id+1]=u32(index[id] or 0) end
        return table.concat(offsets)..table.concat(entries)
    end
    local active
    -- One staged image per owner. On an invalid or overflowing record, discard
    -- the entire capture; never silently publish a truncated set.
    function codec.begin_capture(cx,cy)
        if active then return nil,"thermal capture busy" end
        if not coord(cx) or not coord(cy) then return nil,"invalid chunk coordinates" end
        local records,seen,used={},{},{}
        local capture={}
        active=capture
        function capture.discard()
            if active==capture then
                active=nil
                records,seen,used={},{},{}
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
            used[record.material]=true
            records[#records+1]={index=record.index,name=record.material,
                bits=string.char(record.class,dir)..f64(record.temperature)..f64(dir==0 and 0 or record.latent_j)}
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
            local manifest,ids=palette_for(m,used)
            if not manifest then capture.discard(); return nil,ids end
            table.sort(records,function(a,b) return a.index<b.index end)
            local packed={}
            for i,r in ipairs(records) do packed[i]=u32(r.index)..u16(ids[r.name])..r.bits end
            local header=MAGIC..u32(#prefix)..u32(crc32(prefix))..u32(cx)..u32(cy)
                ..u32(#manifest)..u32(#records)
            local body=header..manifest..table.concat(packed)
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
            or ml<2 or ml>MAX_MANIFEST or count<1 or count>MAX_RECORDS
            or #appendix~=HEADER+ml+count*RECORD+4 then
            return nil,"thermal appendix bounds or chunk mismatch"
        end
        if pcrc~=crc32(prefix) or get32(appendix,#appendix-3)~=crc32(appendix:sub(1,-5)) then
            return nil,"thermal appendix integrity mismatch"
        end
        local names,why=decode_palette(m,appendix:sub(HEADER+1,HEADER+ml))
        if not names then return nil,why end
        local records,seen,used={},{},{}
        local scratch=ffi.new("double[1]")
        for i=1,count do
            local at=HEADER+ml+1+(i-1)*RECORD
            local index=get32(appendix,at)
            local id=get16(appendix,at+4)
            local class,dir=appendix:byte(at+6,at+7)
            if dir>2 or not names[id] or seen[index] or (i>1 and index<=records[i-1].index) then
                return nil,"invalid or duplicate persisted cell"
            end
            local r={index=index,material=names[id],class=class,
                direction=dir==1 and 1 or (dir==2 and -1 or nil),
                temperature=read64(appendix,at+8,scratch),latent_j=read64(appendix,at+16,scratch)}
            if validate(m,r)==nil then return nil,"invalid persisted phase state" end
            seen[index]=true;used[id]=true
            records[i]=r
        end
        for id=1,#names do if not used[id] then return nil,"unused palette identity" end end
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
