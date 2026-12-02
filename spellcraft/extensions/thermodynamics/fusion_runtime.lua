-- V45: relocated fusion payload and checked detour manifest.
-- The original V27 template remains unchanged on disk. This module builds
-- its runtime overlays and the extra process-lifetime synchronization page.
local M={}
local payload=dofile("mods/spellcraft/extensions/thermodynamics/fusion_code.lua")
local U32=4294967296
local function hex(s)
    return (s:gsub("%x%x",function(b) return string.char(tonumber(b,16)) end))
end
local function u32(n)
    n=n%U32
    return string.char(n%256,math.floor(n/256)%256,math.floor(n/65536)%256,math.floor(n/16777216)%256)
end
local function get32(s,o)
    local a,b,c,d=s:byte(o+1,o+4)
    return a+b*256+c*65536+d*16777216
end
local function hash(body)
    local bxor=require("bit").bxor
    local h=2166136261
    for i=1,#body do
        h=bxor(h,body:byte(i))%U32
        h=(h*403+(h%256)*16777216)%U32
    end
    return h
end
function M.entry(name)
    local offset=payload.entries[name]
    if type(offset)~="number" or offset<0 or offset>=payload.size or offset~=math.floor(offset) then
        return nil
    end
    return 0x5000+offset
end
function M.sites(pcall_addr)
    local sites={}
    for _,s in ipairs(payload.sites) do
        sites[#sites+1]={rva=s.rva,original=hex(s.original),slot=s.slot}
    end
    sites[#sites+1]={rva=0xb07830,original=u32(pcall_addr),
        slot=0x5000+payload.entries.fusion_lua_pcall,pointer=true}
    return sites
end
function M.build(base,storage,template,pcall_addr)
    if #template~=0x5000 or not pcall_addr or pcall_addr==0 then return nil end
    local code=storage+0x985000
    local body=hex(table.concat(payload.segments))
    if #body~=payload.size or #body>0xb000 or hash(body)~=payload.fnv then return nil end
    local values={
        [0xa1b20001]=storage+0x984000,
        [0xa1b20002]=storage+0x984004,
        [0xa1b20003]=storage+0x984008,
        [0xa1b20004]=storage,
        [0xa1b20005]=base,
        [0xa1b20006]=pcall_addr,
        [0xa1b20007]=storage+0x98400c,
        [0xa1b20008]=storage+0x984010,
        [0xa1b20009]=storage+72,
        [0xa1b2000a]=base+0xe07004,
        [0xa1b2000b]=code+0x2607,
        [0xa1b2000c]=code+0x3d7,
        [0xa1b2000d]=code+0x480d,
        [0xa1b2000e]=code+0x24cd,
        [0xa1b2000f]=code+0x2888,
        [0xa1b20010]=code+0x2751,
        [0xa1b20011]=code+0x2ac0,
        [0xa1b20012]=code+0x4228,
        [0xa1b20013]=code+0x4402,
        [0xa1b20014]=code+0x46f5,
        [0xa1b20015]=base+0xbf8a6c,
        [0xa1b20016]=base+0xc0bb90,
        [0xa1b20017]=code+0x411a,
        [0xa1b20018]=code+0x40f2,
        [0xa1b20019]=code+0x413e,
        [0xa1b2001a]=code+0x48bf,
        [0xa1b2001b]=code+0x4c4b,
    }
    for i,s in ipairs(payload.sites) do
        values[0xa1b21000+i-1]=base+s.rva+#s.original/2
    end
    local out,last={},0
    for _,r in ipairs(payload.relocations) do
        local offset,marker=r[1],r[2]
        if offset<last or offset+4>#body or not values[marker] or get32(body,offset)~=marker then return nil end
        out[#out+1]=body:sub(last+1,offset)
        out[#out+1]=u32(values[marker])
        last=offset+4
    end
    out[#out+1]=body:sub(last+1)
    body=table.concat(out)
    local function overlay(offset,original,name)
        if template:sub(offset+1,offset+#original)~=original then return false end
        local entry=payload.entries[name]
        if not entry or entry<0 or entry>=#body then return false end
        local jump="\233"..u32(0x5000+entry-offset-5)..string.rep("\144",#original-5)
        template=template:sub(1,offset)..jump..template:sub(offset+#original+1)
        return true
    end
    if not overlay(0x2600,hex"83bd5804000001","fusion_cross_gate")
        or not overlay(0x4800,hex"83bd58040000020f85c0dcffff","fusion_solid_entry")
        or not overlay(0x4889,hex"c7855804000004000000e93fbbffff","fusion_solid_tail")
        or not overlay(0x2880,hex"9c833d"..u32(storage+72)..hex"01","fusion_world")
        or not overlay(0x274c,hex"89f883f003","fusion_ordinary_visit")
        or not overlay(0x2abb,hex"89f883f003","fusion_ordinary_validate")
        or not overlay(0x421f,hex"394f380f85da010000","fusion_ordinary_pair")
        or not overlay(0x278c,hex"c7855804000004000000e93cdcffff","fusion_freeze_tail")
        or not overlay(0x46eb,hex"c7855804000004000000","fusion_freeze_pair_tail")
        or not overlay(0x40ea,hex"8138"..u32(base+0xc0bb90)..hex"7428","fusion_pair_source")
        or not overlay(0x48b5,hex"837a08000f858c030000","fusion_preflight_type") then return nil end
    -- V27 zero-energy retry checked only classes 1/2. Admit native class
    -- 3 as well, without adding a PE hook, changing the template on disk,
    -- or altering the original retry_direction and rejection targets.
    local retry_offset=0x4f15
    local retry_original=hex"83783801740683783802755b"
    if template:sub(retry_offset+1,retry_offset+#retry_original)~=retry_original then return nil end
    template=template:sub(1,retry_offset)..hex"83783803776183783800745b"..template:sub(retry_offset+#retry_original+1)
    local combined=template..body
    return combined..string.rep("\0",0x10000-#combined)
end
return M
