-- EXT-003: native cell-local thermal storage for the recorded Windows x86 build.
-- install() is exclusively for mod initialization; attach() never patches.
local M={}
local physics=dofile("mods/spellcraft/extensions/thermodynamics/physics.lua")
local U32=4294967296
local DATA_SIZE,CODE_SIZE=0x985000,0x5000
local RUNTIME_SIZE=0x10000
local MAGIC="SPELLCRAFT_EXT003_CELL_V44\0"
local runtime=dofile("mods/spellcraft/extensions/thermodynamics/fusion_runtime.lua")
local function hex(s) return (s:gsub("%s+", ""):gsub("%x%x",function(b) return string.char(tonumber(b,16)) end)) end
local function u32(n)
    n=n%U32
    return string.char(n%256,math.floor(n/256)%256,math.floor(n/65536)%256,math.floor(n/16777216)%256)
end
local function get32(s,o) local a,b,c,d=s:byte(o+1,o+4); return a+b*256+c*65536+d*16777216 end
local original_life=hex"55 8b ec f6 45 08 01"
local original_visit=hex"8b 06 8b ce ff 44 24 2c"
local sites={
    {rva=0x30f450,original=hex"55 8b ec 6a ff",after=function(base) return hex"68"..u32(base+0xa434f8)..hex"64 a1 00 00 00 00" end},
    {rva=0x30d1f0,original=original_life},
    {rva=0x30af20,original=hex"55 8b ec 56 8b f1",after=function() return hex"e8 55 00 00 00 f6 45 08 01" end},
    {rva=0x30a570,original=original_life},
    {rva=0x309f90,original=original_life},
    {rva=0xac090,original=original_life},
    {rva=0x32a5d7,original=original_visit,before=hex"ff 74 24 34",after=function() return hex"57 ff 74 24 38 ff 74 24 44 ff 50 54" end},
    {rva=0x32a691,original=original_visit,before=hex"ff 74 24 34",after=function() return hex"57 ff 74 24 38 ff 74 24 44 ff 50 54" end},
}
sites[#sites+1]={rva=0x32a150,slot=0x1200,original=hex"55 8b ec 83 e4 f8",after=function() return hex"83 ec 4c 53 56 57 8b f9 8d 4f 08" end}
sites[#sites+1]={rva=0x30d229,slot=0x1380,original=hex"89 4e 14 85 c9",before=hex"8b 4d 0c",after=function() return hex"74 24 8a 81 a4 01 00 00" end}
sites[#sites+1]={rva=0x30d0cc,slot=0x13c0,original=hex"89 4e 14 8b ce",before=hex"8b 06",after=function() return hex"ff 50 30 85 c0" end}
sites[#sites+1]={rva=0xac0c3,slot=0x1400,original=hex"8b 45 0c 89 41 14",before=hex"55 8b ec",after=function() return hex"5d c2 08 00" end}
sites[#sites+1]={rva=0x31a7c4,slot=0x2880,original=hex"8b 8f 30 05 00 00",before=hex"e8 4c 25 00 00",after=function() return hex"b0 01 81 c1 d8 91 01 00" end}
local function life_after(base) return hex"56 8b f1 c7 06"..u32(base+0xbef78c)..hex"74 0a" end
for i=1,#sites do local s=sites[i]; s.slot=s.slot or (i-1)*0x40; s.after=s.after or life_after end
local function build(base,storage,pcall_addr)
    local body=dofile("mods/spellcraft/extensions/thermodynamics/code.lua")
    if type(body)~="string" or #body~=CODE_SIZE then return nil end
    -- Check the complete unrelocated V27 payload, not only its markers.
    -- Split FNV multiplication to keep every intermediate exact in Lua doubles.
    local bxor=require("bit").bxor
    local hash=2166136261
    for i=1,#body do
        hash=bxor(hash,body:byte(i))%U32
        hash=(hash*403+(hash%256)*16777216)%U32
    end
    if hash~=0x791dd700 then return nil end
    local map={}
    local function set(o,marker,value)
        if get32(body,o)~=marker then return false end
        map[o]=u32(value); return true
    end
    for _,o in ipairs({0x22f,0x274,0x605,0x743,0x802,0x844,0x882,0xc82,0xd41,0x120c,0x1383,0x13c3,0x1406,0x1486,0x1686,0x1783,0x1c03,0x2513,0x288c,0x3b03,0x3c02,0x4002}) do if not set(o,0x11223344,storage) then return nil end end
    for i=0,5 do if not set(i*0x40+3,0x11223345,storage+68) then return nil end end
    for _,o in ipairs({0x183,0x1c3,0x1203,0x2883}) do if not set(o,0x11223346,storage+72) then return nil end end
    if not set(0x902,0x11223347,storage+76) then return nil end
    for i,v in ipairs({0xbf8a6c,0xc0bb90,0xc07bcc,0xc096e0}) do
        if not set(0x2e7+(i-1)*7,0x33445500+i,base+v)
            or not set(0xdf0+(i-1)*7,0x33445500+i,base+v) then return nil end
    end
    if not set(0x2218,0x33445503,base+0xc07bcc)
        or not set(0x2250,0x33445505,base+0xc17b24)
        or not set(0x226a,0x33445506,base+0xc013bc) then return nil end
    for _,o in ipairs({0x263f,0x29e4,0x2cb2}) do if not set(o,0x33445502,base+0xc0bb90) then return nil end end
    for _,o in ipairs({0x2646,0x29eb,0x2ce2}) do if not set(o,0x33445503,base+0xc07bcc) then return nil end end
    if not set(0x269c,0x33445505,base+0xc17b24)
        or not set(0x26b6,0x33445506,base+0xc013bc)
        or not set(0x2904,0x33445506,base+0xc013bc)
        or not set(0x2c6c,0x66778801,base+0x3048c0)
        or not set(0x2d56,0x66778802,base+0x31b080) then return nil end
    if not set(0x3c80,0x33445503,base+0xc07bcc)
        or not set(0x3cc9,0x33445505,base+0xc17b24)
        or not set(0x3ce3,0x33445506,base+0xc013bc) then return nil end
    if not set(0x40ec,0x33445502,base+0xc0bb90)
        or not set(0x40f4,0x33445503,base+0xc07bcc)
        or not set(0x414e,0x33445505,base+0xc17b24)
        or not set(0x4168,0x33445506,base+0xc013bc)
        or not set(0x45be,0x33445505,base+0xc17b24)
        or not set(0x45d8,0x33445506,base+0xc013bc) then return nil end
    if not set(0x480e,0x33445501,base+0xbf8a6c)
        or not set(0x484b,0x33445505,base+0xc17b24)
        or not set(0x4865,0x33445506,base+0xc013bc)
        or not set(0x49a1,0x33445501,base+0xbf8a6c) then return nil end
    if not set(0x4e1f,0x77889901,base+0xc146cc)
        or not set(0x4e4c,0x77889902,base+0xe23fcc)
        or not set(0x4e54,0x77889903,base+0xbec964) then return nil end
    for i,o in ipairs({0x1a,0x5c,0x9b,0xdc,0x11c,0x15c,0x1ac,0x1ec,0x1241,0x13bb,0x13fb,0x143c,0x28cc}) do
        local s=sites[i]
        if not set(o,0x55667700+i,base+s.rva+#s.original-(storage+DATA_SIZE+o+4)) then return nil end
    end
    local out={}; local p=0
    while p<#body do
        if map[p] then out[#out+1]=map[p]; p=p+4 else out[#out+1]=body:sub(p+1,p+1); p=p+1 end
    end
    return runtime.build(base,storage,table.concat(out),pcall_addr)
end
local function patch(base,storage,s)
    if s.pointer then return u32(storage+DATA_SIZE+s.slot) end
    return "\233"..u32(storage+DATA_SIZE+s.slot-(base+s.rva+5))..string.rep("\144",#s.original-5)
end
local function open(allow_install)
    local ffi=require("ffi")
    if ffi.arch~="x86" or ffi.os~="Windows" then return nil,"unsupported platform" end
    ffi.cdef[[
        void* __stdcall GetModuleHandleA(const char*);
        void* __stdcall GetProcAddress(void*, const char*);
        void* __stdcall GetCurrentProcess(void);
        void* __stdcall VirtualAlloc(void*, size_t, uint32_t, uint32_t);
        int __stdcall VirtualFree(void*, size_t, uint32_t);
        int __stdcall VirtualProtect(void*, size_t, uint32_t, uint32_t*);
        int __stdcall FlushInstructionCache(void*, const void*, size_t);
        int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);
    ]]
    local k=ffi.load("kernel32")
    local module,process=k.GetModuleHandleA(nil),k.GetCurrentProcess()
    if module==nil then return nil,"module unavailable" end
    local base=tonumber(ffi.cast("uintptr_t",module))
    local function ptr(addr) return ffi.cast("uint8_t*",addr) end
    local function read(addr,n)
        local buf,count=ffi.new("uint8_t[?]",n),ffi.new("size_t[1]")
        if k.ReadProcessMemory(process,ptr(addr),buf,n,count)==0 or tonumber(count[0])~=n then return nil end
        return ffi.string(buf,n)
    end
    local dos=read(base,64)
    if not dos or dos:sub(1,2)~="MZ" or get32(dos,0x3c)~=0x130 then return nil,"unknown PE" end
    local pe=read(base+0x130,0x60)
    if not pe or pe:sub(1,6)~=hex"50 45 00 00 4c 01" or get32(pe,8)~=0x6794ee3c
        or get32(pe,40)~=0x9fd290 or get32(pe,80)~=0xee9000 then return nil,"unknown build" end
    if read(base+0x3048c0,5)~=hex"55 8b ec 6a ff"
        or read(base+0x31b080,8)~=hex"55 8b ec 51 8b c1 53 8b" then return nil,"factory or insertion signature mismatch" end
    -- Verified callable entries for solidification; no additional detours.
    if read(base+0x49a5e0,5)~=hex"55 8b ec 6a ff"
        or read(base+0x31bd10,6)~=hex"55 8b ec 83 e4 f8"
        or read(base+0x31b400,6)~=hex"55 8b ec 83 ec 14"
        or read(base+0x31c780,6)~=hex"55 8b ec 83 e4 f8"
        or read(base+0x30d260,6)~=hex"55 8b ec 83 ec 10" then
        return nil,"solidification native signature mismatch"
    end
    -- Multicell fragmentation uses the original directed consumer routines.
    if read(base+0x31e120,5)~=hex"55 8b ec 6a ff"
        or read(base+0x49d360,6)~=hex"55 8b ec 83 ec 08" then
        return nil,"multicell native signature mismatch"
    end
    -- The counted same-thread fragment transform is admitted only from
    -- this exact original CALL to 0x9BCC40 (return address 0x71DC71).
    if read(base+0x31dc6c,9)~=hex"e8 cf ef 29 00 83 7e 08 00" then
        return nil,"fragment transform caller signature mismatch"
    end
    -- V35 only admits singletons from the directed native classifier call.
    if read(base+0x31d520,5)~=hex"e8 4b 1a 20 00" then
        return nil,"singleton classifier caller signature mismatch"
    end
    -- Native mode-4 replacement chain and class-1 virtual dispatch.
    if read(base+0x31dbab,5)~=hex"e8 10 db ff ff"
        or read(base+0x31b7dc,6)~=hex"ff 52 20 8b 45 10"
        or read(base+0x31b2fd,7)~=hex"e8 3e fe ff ff 5e 5d"
        or read(base+0xc013dc,4)~=u32(base+0x31b2d0) then
        return nil,"replacement factory caller signature mismatch"
    end
    if read(base+0x1df30,6)~=hex"55 8b ec 56 57 8b"
        or read(base+0x341ab8,5)~=hex"e8 93 e7 ff ff"
        or read(base+0x33b343,5)~=hex"e8 08 36 00 00" then
        return nil,"persistence native caller mismatch"
    end
    local lua_module=k.GetModuleHandleA("lua51.dll")
    if lua_module==nil then return nil,"Lua runtime unavailable" end
    local pcall_symbol=k.GetProcAddress(lua_module,"lua_pcall")
    if pcall_symbol==nil then return nil,"Lua protected call unavailable" end
    local pcall_addr=tonumber(ffi.cast("uintptr_t",pcall_symbol))
    local install_sites={}
    for _,s in ipairs(sites) do install_sites[#install_sites+1]=s end
    for _,s in ipairs(runtime.sites(pcall_addr)) do install_sites[#install_sites+1]=s end
    local sites=install_sites
    local storage,original_count=nil,0
    for _,s in ipairs(sites) do
        local addr=base+s.rva
        local after=s.after and s.after(base)
        if (s.before and read(addr-#s.before,#s.before)~=s.before) or (after and read(addr+#s.original,#after)~=after) then return nil,"site context mismatch" end
        local now=read(addr,#s.original)
        if not now then return nil,"unreadable site" end
        if now==s.original then original_count=original_count+1
        else
            local candidate
            if s.pointer then
                candidate=get32(now,0)-DATA_SIZE-s.slot
            else
                if now:byte(1)~=0xe9 then return nil,"unknown patch" end
                candidate=(addr+5+get32(now,1))%U32-DATA_SIZE-s.slot
            end
            if candidate<=0 or candidate%0x1000~=0 or (storage and candidate~=storage) then return nil,"unknown jump" end
            storage=candidate
            if now~=patch(base,storage,s) then return nil,"unknown patch padding" end
        end
    end
    if storage then
        if original_count~=0 or read(storage,#MAGIC)~=MAGIC then return nil,"partial or foreign installation" end
        local body=build(base,storage,pcall_addr)
        if not body or read(storage+DATA_SIZE,#body)~=body then return nil,"native code mismatch" end
    else
        if not allow_install then return nil,"not installed" end
        -- Install only at mod initialization, with no outstanding native
        -- scheduler slots. Never patch live worker execution mid-world.
        for _,rva in ipairs({0xe051c0,0xe051c4}) do
            local raw=read(base+rva,4)
            if not raw then return nil,"scheduler root unreadable" end
            local scheduler=get32(raw,0)
            if scheduler~=0 then
                local h=read(scheduler+0xc,12)
                if not h or get32(h,8)~=8192 then return nil,"scheduler layout mismatch" end
                local slots=read(get32(h,0),8192*0x28)
                if not slots then return nil,"scheduler slots unreadable" end
                for i=0,8191 do
                    if get32(slots,i*0x28+0x1c)~=0 then return nil,"scheduler busy at startup" end
                end
            end
        end
        local allocation=k.VirtualAlloc(nil,DATA_SIZE+RUNTIME_SIZE,0x3000,0x04)
        if allocation==nil then return nil,"allocation failed" end
        storage=tonumber(ffi.cast("uintptr_t",allocation))
        local body=build(base,storage,pcall_addr)
        if not body then k.VirtualFree(allocation,0,0x8000); return nil,"native code invalid" end
        local code=storage+DATA_SIZE
        ffi.copy(ptr(storage),MAGIC,#MAGIC); ffi.copy(ptr(code),body,#body)
        local old=ffi.new("uint32_t[1]")
        if k.VirtualProtect(ptr(code),RUNTIME_SIZE,0x20,old)==0 or k.FlushInstructionCache(process,ptr(code),RUNTIME_SIZE)==0 then
            k.VirtualFree(allocation,0,0x8000); return nil,"native code protection failed"
        end
        local pages,seen={},{}
        local function restore()
            local ok=true
            for i=#pages,1,-1 do local p=pages[i]; if k.VirtualProtect(ptr(p.addr),0x1000,p.old,old)==0 then ok=false end end
            return ok
        end
        -- All pages must be writable before publishing any detour.
        for _,s in ipairs(sites) do
            local addr=base+s.rva; local page=addr-addr%0x1000
            if not seen[page] then
                if k.VirtualProtect(ptr(page),0x1000,0x40,old)==0 then restore(); k.VirtualFree(allocation,0,0x8000); return nil,"patch page unavailable" end
                pages[#pages+1]={addr=page,old=tonumber(old[0])}; seen[page]=true
            end
        end
        for _,s in ipairs(sites) do
            if read(base+s.rva,#s.original)~=s.original then restore(); k.VirtualFree(allocation,0,0x8000); return nil,"site changed before install" end
        end
        for _,s in ipairs(sites) do ffi.copy(ptr(base+s.rva),patch(base,storage,s),#s.original) end
        local ok=true
        for _,s in ipairs(sites) do if read(base+s.rva,#s.original)~=patch(base,storage,s) then ok=false end end
        for _,p in ipairs(pages) do if k.FlushInstructionCache(process,ptr(p.addr),0x1000)==0 then ok=false end end
        if not ok then
            for _,s in ipairs(sites) do ffi.copy(ptr(base+s.rva),s.original,#s.original) end
            local rolled_back=true
            for _,s in ipairs(sites) do if read(base+s.rva,#s.original)~=s.original then rolled_back=false end end
            for _,p in ipairs(pages) do if k.FlushInstructionCache(process,ptr(p.addr),0x1000)==0 then rolled_back=false end end
            restore()
            if rolled_back then k.VirtualFree(allocation,0,0x8000) end
            return nil,"patch publication failed"
        end
        -- Never free memory reachable from a published native jump.
        if not restore() then return nil,"patch protection restore failed" end
    end
    local code=storage+DATA_SIZE
    local submit=ffi.cast("int (__cdecl *)(uint32_t,int32_t,int32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t)",code+0x600)
    local poll=ffi.cast("int (__cdecl *)(void*,int)",code+0x740)
    local default_set=ffi.cast("int (__cdecl *)(uint32_t,uint32_t,uint32_t,uint32_t)",code+0x880)
    local pair_submit=ffi.cast("int (__cdecl *)(int32_t,int32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t)",code+0xc80)
    local scan_collect=ffi.cast("int (__cdecl *)(void*,void*,int)",code+0x1480)
    local batch_submit=ffi.cast("int (__cdecl *)(const void*,uint32_t)",code+0x1680)
    local batch_collect=ffi.cast("int (__cdecl *)(void*,int,uint32_t)",code+0x1780)
    local phase_register=ffi.cast("int (__cdecl *)(uint32_t,uint32_t,int,const void*)",code+0x1c00)
    local revalidate_submit=ffi.cast("int (__cdecl *)(void)",code+0x2100)
    local gas_submit=ffi.cast("int (__cdecl *)(uint32_t,uint32_t)",code+0x2500)
    local cross_submit=ffi.cast("int (__cdecl *)(uint32_t,uint32_t)",code+0x2800)
    local commit_cross=ffi.cast("int (__cdecl *)(uint32_t,uint32_t)",code+0x2840)
    local commit_both=ffi.cast("int (__cdecl *)(uint32_t,uint32_t)",code+0x2860)
    local capacity_register=ffi.cast("int (__cdecl *)(uint32_t,uint32_t,uint32_t)",code+0x3b00)
    local pair_gas_enable=ffi.cast("int (__cdecl *)(int)",code+0x3c00)
    local pair_cross_enable=ffi.cast("int (__cdecl *)(int)",code+0x4000)
    local provider={}
    local session_offset=runtime.entry("fusion_session_control")
    if not session_offset then return nil,"missing session control entry" end
    local session_control=ffi.cast("int (__cdecl *)(uint32_t,void*,uint32_t)",code+session_offset)
    local persistence_offset=runtime.entry("fusion_persistence_config")
    if not persistence_offset then return nil,"missing persistence entry" end
    local persist_config=ffi.cast("int (__cdecl *)(uint32_t,void*,const void*,uint32_t)",code+persistence_offset)
    function provider.configure_persistence(blob)
        if type(blob)~="string" or #blob>33554432 then return nil,"invalid persistence catalogue" end
        if persist_config(base,ptr(storage),blob,#blob)~=1 then return nil,"native persistence catalogue rejected" end
        return true
    end
    function provider.disable_persistence()
        return persist_config(base,ptr(storage),nil,0)==1
    end
    local control=ffi.cast("volatile uint32_t*",storage+0x984000)
    local mailbox=ffi.cast("volatile uint32_t*",storage)
    local function coordinate(v) return type(v)=="number" and v>=-2147483648 and v<=2147483647 and v==math.floor(v) end
    local function request(op,x,y,value,w,h,batch,fraction,expected,capacity)
        if not coordinate(x) or not coordinate(y) then return nil,"invalid coordinates" end
        if not coordinate(w) or not coordinate(h) or w<1 or w>64 or h<1 or h>64
            or x+w-1>2147483647 or y+h-1>2147483647 then return nil,"invalid rectangle" end
        if type(value)~="number" or value~=value or math.abs(value)==math.huge or (op~=7 and value< -273.15) then return nil,"invalid temperature or energy" end
        local bits=ffi.new("double[1]",value); local words=ffi.cast("uint32_t*",bits)
        fraction=fraction or 0
        if type(fraction)~="number" or fraction~=fraction or fraction<0 or fraction>1 then return nil,"invalid thermal fraction" end
        local fb=ffi.new("double[1]",fraction)
        local fw=ffi.cast("uint32_t*",fb)
        if expected~=nil and (not coordinate(expected) or expected<1 or expected>65535) then return nil,"invalid expected material" end
        local cb=ffi.new("double[1]",capacity or 0)
        local cw=ffi.cast("uint32_t*",cb)
        if submit(op,x,y,words[0],words[1],w,h,batch,fw[0],fw[1],expected or 0,cw[0],cw[1])~=1 then return nil,"busy or rejected" end
        return true
    end
    -- Per-material defaults are implicit, not copied into every cell.
    local function material_id(material)
        local id=material
        if type(material)=="string" then
            if type(CellFactory_GetType)~="function" or type(CellFactory_GetName)~="function" then return nil end
            local ok,res=pcall(CellFactory_GetType,material)
            if not ok or type(res)~="number" then return nil end
            local found,name=pcall(CellFactory_GetName,res)
            if not found or name~=material then return nil end
            id=res
        end
        if type(id)~="number" or id<1 or id>65535 or id~=math.floor(id) then return nil end
        return id
    end
    provider.material_id=material_id
    local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
    -- Immutable capacity per material for mixed phase/sensible contacts.
    -- Set only at initialization, after reset; disabled by default.
    function provider.enable_pair_gas_conversion(enabled)
        if type(enabled)~="boolean" then return nil,"invalid gas conversion setting" end
        if pair_gas_enable(enabled and 1 or 0)~=1 then return nil,"gas conversion setting rejected" end
        return true
    end
    -- Enable explicit pairs to charge one cross-class phase and defer replacement.
    function provider.enable_pair_cross_conversion(enabled)
        if type(enabled)~="boolean" then return nil,"invalid cross-pair conversion setting" end
        if pair_cross_enable(enabled and 1 or 0)~=1 then return nil,"cross-pair setting rejected" end
        return true
    end
    function provider.register_heat_capacity(material,capacity)
        local id=material_id(material)
        if not id or not finite(capacity) or capacity<=0 then return nil,"invalid heat capacity" end
        local value=ffi.new("double[1]",capacity)
        local words=ffi.cast("uint32_t*",value)
        if capacity_register(id,words[0],words[1])~=1 then return nil,"heat capacity rejected" end
        return true
    end
    function provider.register_phase_rule(from,to,direction,threshold,latent,capacity)
        local a,b=material_id(from),material_id(to)
        if not a or not b or a==b or (direction~=1 and direction~=-1)
            or not finite(threshold) or threshold< -273.15 or not finite(latent) or latent<0
            or not finite(capacity) or capacity<=0 then return nil,"invalid phase rule" end
        local ok,err=provider.register_heat_capacity(a,capacity)
        if not ok then return nil,err end
        local params=ffi.new("double[3]")
        params[0],params[1],params[2]=threshold,latent,capacity
        if phase_register(a,b,direction,params)~=1 then return nil,"phase rule rejected" end
        return true
    end
    function provider.apply_energy(x,y,material,heat_j)
        local id=material_id(material)
        if not id or not finite(heat_j) or heat_j==0 then return nil,"invalid material or energy" end
        return request(7,x,y,heat_j,1,1,0,0,id)
    end
    -- Retry a previously fully charged liquid/gas phase. Proposal only;
    -- the main-thread owner must poll and explicitly authorize a conversion.
    -- No new energy is supplied and an uncharged cell remains unchanged.
    function provider.retry_charged_phase(x,y,material)
        local id=material_id(material)
        if not id then return nil,"invalid phase material" end
        return request(7,x,y,0,1,1,0,0,id)
    end
    -- A bounded reservoir step for one phase-managed cell. Uses registered C.
    function provider.exchange_phase_source(x,y,material,target,G,C,seconds)
        local id=material_id(material)
        if not id then return nil,"invalid phase material" end
        local f,err=physics.source_fraction(G,C,seconds)
        if f==nil then return nil,err end
        return request(8,x,y,target,1,1,0,f,id,C)
    end
    local function configure_default(material,enabled,value)
        local id=material_id(material)
        if not id then return nil,"invalid material" end
        if type(value)~="number" or value~=value or math.abs(value)==math.huge or value< -273.15 then return nil,"invalid temperature" end
        local bits=ffi.new("double[1]",value)
        local words=ffi.cast("uint32_t*",bits)
        if default_set(id,enabled,words[0],words[1])~=1 then return nil,"material default rejected" end
        return true
    end
    function provider.set_material_default(material,celsius) return configure_default(material,1,celsius) end
    function provider.clear_material_default(material) return configure_default(material,0,0) end
    function provider.set(x,y,celsius) return request(1,x,y,celsius,1,1,0) end
    function provider.get(x,y) return request(2,x,y,0,1,1,0) end
    function provider.clear(x,y) return request(3,x,y,0,1,1,0) end
    -- Bounds are inclusive at x,y, and exclusive at x+w,y+h.
    function provider.set_rect(x,y,w,h,celsius) return request(1,x,y,celsius,w,h,1) end
    function provider.clear_rect(x,y,w,h) return request(3,x,y,0,w,h,1) end
    -- One contact interval with a fixed-temperature reservoir. No autonomous stepping.
    function provider.exchange_source(x,y,target,G,C,seconds,expected)
        local f,err=physics.source_fraction(G,C,seconds)
        if f==nil then return nil,err end
        return request(4,x,y,target,1,1,0,f,expected)
    end
    function provider.exchange_source_rect(x,y,w,h,target,G,C,seconds,expected)
        local f,err=physics.source_fraction(G,C,seconds)
        if f==nil then return nil,err end
        return request(4,x,y,target,w,h,1,f,expected)
    end
    -- Explicit contacts within one native scan and chunk, not a world snapshot.
    local function exchange_pair(x,y,ca,cb,G,seconds,axis,expected_a,expected_b)
        if not coordinate(x) or not coordinate(y) then return nil,"invalid coordinates" end
        local along=axis==1 and y or x
        if along==2147483647 or along%512==511 then return nil,"invalid or cross-chunk pair" end
        local fa,fb=physics.pair_fractions(ca,cb,G,seconds)
        if fa==nil then return nil,fb end
        local a,b=ffi.new("double[1]",fa),ffi.new("double[1]",fb)
        local aw,bw=ffi.cast("uint32_t*",a),ffi.cast("uint32_t*",b)
        if expected_a~=nil and (not coordinate(expected_a) or expected_a<1 or expected_a>65535) then return nil,"invalid expected material A" end
        if expected_b~=nil and (not coordinate(expected_b) or expected_b<1 or expected_b>65535) then return nil,"invalid expected material B" end
        if pair_submit(x,y,aw[0],aw[1],bw[0],bw[1],axis,expected_a or 0,expected_b or 0)~=1 then return nil,"busy or rejected" end
        return true
    end
    function provider.exchange_pair(x,y,ca,cb,G,seconds,expected_a,expected_b)
        return exchange_pair(x,y,ca,cb,G,seconds,0,expected_a,expected_b)
    end
    function provider.exchange_pair_vertical(x,y,ca,cb,G,seconds,expected_a,expected_b)
        return exchange_pair(x,y,ca,cb,G,seconds,1,expected_a,expected_b)
    end
    -- Material scan: read IDs on native visits, not direct world memory from Lua.
    function provider.scan_materials(x,y,w,h) return request(6,x,y,0,w,h,1,0) end
    function provider.scan_poll(finish)
        local ids=ffi.new("uint16_t[4096]")
        local stats=ffi.new("uint32_t[4]")
        local state=tonumber(scan_collect(ids,stats,finish and 1 or 0))
        local status=({[0]="idle",[1]="pending",[2]="complete",[6]="partial"})[state] or "invalid"
        local result={remaining=tonumber(stats[0]),valid=tonumber(stats[1]),
            unsupported=tonumber(stats[2]),unset=tonumber(stats[3])}
        if state==2 or state==6 then return status,ids,result end
        return status,nil,result
    end
    -- A batch is a bounded sequence of independently validated pair transactions.
    function provider.exchange_batch(entries,seconds)
        if type(entries)~="table" or #entries<1 or #entries>64 then return nil,"invalid batch size" end
        local count=#entries
        local buf=ffi.new("uint32_t[?]",count*9)
        local function valid_id(id)
            return coordinate(id) and id>=1 and id<=65535
        end
        for i=1,count do
            local j=entries[i]
            if type(j)~="table" or not coordinate(j.x) or not coordinate(j.y)
                or (j.axis~=0 and j.axis~=1) or not valid_id(j.a) or not valid_id(j.b) then
                return nil,"invalid batch entry"
            end
            local along=j.axis==1 and j.y or j.x
            if along==2147483647 or along%512==511 then return nil,"cross-chunk pair" end
            local fa,fb=physics.pair_fractions(j.ca,j.cb,j.G,seconds)
            if fa==nil then return nil,fb end
            local a,b=ffi.new("double[1]",fa),ffi.new("double[1]",fb)
            local aw,bw=ffi.cast("uint32_t*",a),ffi.cast("uint32_t*",b)
            local o=(i-1)*9
            buf[o],buf[o+1],buf[o+2]=j.x%U32,j.y%U32,j.axis
            buf[o+3],buf[o+4]=j.a,j.b
            buf[o+5],buf[o+6],buf[o+7],buf[o+8]=aw[0],aw[1],bw[0],bw[1]
        end
        if batch_submit(buf,count)~=1 then return nil,"busy or rejected" end
        return true
    end
    function provider.batch_poll(finish,skip_remaining)
        skip_remaining=skip_remaining or 0
        if not coordinate(skip_remaining) or skip_remaining<0 or skip_remaining>64 then
            return "invalid"
        end
        local stats=ffi.new("uint32_t[7]")
        local state=tonumber(batch_collect(stats,finish and 1 or 0,skip_remaining))
        return ({[0]="idle",[1]="pending",[2]="complete",[6]="partial"})[state] or "invalid",
            {remaining=tonumber(stats[0]),ok=tonumber(stats[1]),capacity=tonumber(stats[2]),
                unsupported=tonumber(stats[3]),unset=tonumber(stats[4]),numeric=tonumber(stats[5]),
                skipped=tonumber(stats[6])}
    end
    -- One-shot revalidation of the immediately preceding transition proposal.
    -- Own the mailbox exclusively; a new request/cancel/reset invalidates it.
    function provider.revalidate_transition()
        if revalidate_submit()~=1 then return nil,"no eligible transition proposal" end
        return true
    end
    -- Optional same-class gas transition. Capacity is supplied by the configured
    -- destination profile. Revalidates the proposal again at the writing visit.
    function provider.commit_gas_transition(capacity)
        if not finite(capacity) or capacity<=0 then return nil,"invalid destination capacity" end
        local bits=ffi.new("double[1]",capacity)
        local words=ffi.cast("uint32_t*",bits)
        if gas_submit(words[0],words[1])~=1 then return nil,"no eligible transition proposal" end
        return true
    end
    -- Read-only eligibility for the next cross-class transaction. Not a
    -- reservation or authorization; consumes the preceding proposal once.
    -- Read-only solid eligibility is deferred to the owning world phase.
    -- V28 uses a separate, synchronized mode-6 path for explicit commits.
    function provider.preflight_cross_class()
        if cross_submit(0,0)~=1 then return nil,"no eligible transition proposal" end
        return true
    end
    -- Deferred cross-class conversion at the world-update phase, opt-in.
    -- Use only from the exclusive main-thread mailbox owner.
    function provider.commit_cross_transition(capacity,allow_gas)
        if not finite(capacity) or capacity<=0 then return nil,"invalid destination capacity" end
        local bits=ffi.new("double[1]",capacity)
        local words=ffi.cast("uint32_t*",bits)
        local submitter=allow_gas and commit_both or commit_cross
        if submitter(words[0],words[1])~=1 then return nil,"no eligible transition proposal" end
        return true
    end
    local function collect(finish)
        if tonumber(control[1])==2 or (tonumber(control[2])~=0 and tonumber(mailbox[0x458/4])==6) then
            return "converted_unconfirmed"
        end
        local result=ffi.new("uint32_t[16]")
        local state=tonumber(poll(result,finish and 1 or 0))
        -- Irreversible uncertainty takes priority over the payload layout.
        if state==14 then return "converted_unconfirmed" end
        if state~=0 and result[2]==2 then
            if state==2 then
                local left,right=ffi.new("double[1]"),ffi.new("double[1]")
                ffi.copy(left,result,8)
                ffi.copy(right,ffi.cast("uint32_t*",result)+9,8)
                if result[11]==1 then return "ok",{top=tonumber(left[0]),bottom=tonumber(right[0])} end
                return "ok",{left=tonumber(left[0]),right=tonumber(right[0])}
            end
            return ({[1]="pending",[3]="unset",[4]="capacity",[5]="unsupported",[7]="numeric"})[state] or "invalid"
        end
        if state~=0 and result[2]==1 then
            local stats={remaining=tonumber(result[3]),ok=tonumber(result[4]),
                capacity=tonumber(result[5]),unsupported=tonumber(result[6]),
                unset=tonumber(result[7]),numeric=tonumber(result[8])}
            stats.visited=stats.ok+stats.capacity+stats.unsupported+stats.unset+stats.numeric
            return ({[1]="pending",[2]="complete",[6]="partial"})[state] or "invalid",stats
        end
        if state==15 and result[2]==4 then
            return "phase_charged",{from=tonumber(result[12]),to=tonumber(result[11]),
                conversion_status=tonumber(result[7])}
        end
        if state==13 then
            return "cross_class_eligible",{from=tonumber(result[12]),to=tonumber(result[11]),
                from_class=tonumber(result[9]),to_class=tonumber(result[10])}
        end
        if state==12 then
            local value=ffi.new("double[1]")
            ffi.copy(value,result,8)
            return "converted",{from=tonumber(result[12]),to=tonumber(result[11]),
                temperature=tonumber(value[0]),latent_j=0}
        end
        if state==9 or state==10 then
            local threshold,excess=ffi.new("double[1]"),ffi.new("double[1]")
            ffi.copy(threshold,result,8)
            ffi.copy(excess,ffi.cast("uint32_t*",result)+13,8)
            -- State 10 confirms a new visit only, not a reservation or committed conversion.
            return state==10 and "transition_revalidated" or "transition_required",{from=tonumber(result[12]),to=tonumber(result[11]),
                threshold=tonumber(threshold[0]),excess_j=tonumber(excess[0]),
                direction=tonumber(ffi.cast("int32_t",result[15]))}
        end
        if state==2 then
            local value=ffi.new("double[1]")
            ffi.copy(value,result,8)
            local latent=ffi.new("double[1]")
            ffi.copy(latent,ffi.cast("uint32_t*",result)+13,8)
            local direction=tonumber(ffi.cast("int32_t",result[15]))
            return "ok",tonumber(value[0]),tonumber(result[12]),{latent_j=tonumber(latent[0]),direction=direction~=0 and direction or nil}
        end
        return ({[0]="idle",[1]="pending",[3]="unset",[4]="capacity",[5]="unsupported",[7]="numeric",[9]="transition_required",[11]="stale_transition"})[state] or "invalid"
    end
    local expire_offset=runtime.entry("fusion_expire_freeze")
    if not expire_offset then return nil,"missing deferred solidification entry" end
    local expire_freeze=ffi.cast("int (__cdecl *)(void*)",code+expire_offset)
    -- Native expiry owns the same gate and side lock as the dispatcher.
    -- Only deferred ordinary<->solid mode-6 tickets can be canceled this way.
    function provider.expire_deferred_solid_transition()
        return tonumber(expire_freeze(ptr(storage)))==1
    end
    provider.expire_deferred_solidification=provider.expire_deferred_solid_transition
    function provider.poll() return collect(false) end
    function provider.finish_batch() return collect(true) end
    function provider.cancel()
        if session_control(base,ptr(storage),0)~=1 then return nil,"thermal cancellation rejected" end
        return true
    end
    function provider.reset()
        if session_control(base,ptr(storage),1)~=1 then return nil,"thermal reset rejected" end
        return true
    end
    return provider
end
function M.install() return open(true) end
function M.attach() return open(false) end
return M
