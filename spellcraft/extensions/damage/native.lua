-- EXT-002, native HP commit capture for the recorded Windows x86 build.
-- Original instructions are replayed exactly; no calls to Lua from native hooks.
-- Three guarded sites in TakeDamage_Impl; RVAs are relative to the executable.
local N = {}
local D = dofile("mods/spellcraft/api/damage.lua")
local CAP, RECORD_SIZE, DATA_SIZE, CODE_SIZE = 8192, 48, 0x61000, 0x1000
local MAGIC = "SPELLCRAFT_EXT002_HP_V1\0"
local U32 = 4294967296
local function hex(s)
    return (s:gsub("%s+", ""):gsub("%x%x", function(b) return string.char(tonumber(b,16)) end))
end
local function u32(n)
    n = n % U32
    local a,b,c,d = n%256,math.floor(n/256)%256,math.floor(n/65536)%256,math.floor(n/16777216)%256
    return string.char(a,b,c,d)
end
local function get32(s,offset)
    local a,b,c,d = s:byte(offset+1,offset+4)
    return a+b*256+c*65536+d*16777216
end
-- Templates: pushfd/pushad; atomic xchg lock; append fixed-size record; replay
-- the displaced movsd [esi+48h],xmmN; unlock; popad/popfd; jmp continuation.
-- Protection branches have eight more bytes on the original stack.
local regular = hex[[
9c 60 b8 01 00 00 00 87 05 44 33 22 11 85 c0 74 04 f3 90 eb f2 a1 55 44 33 22 3d 00 20 00 00 73
61 8b 15 88 77 66 55 85 d2 74 57 6b c0 30 05 77 66 55 44 8b 0a 89 08 8b 54 24 38 8b 0a 89 48 04
8b 54 24 6c 8b 4a 58 89 48 08 8b 4a 64 89 48 0c 8b 4d 0c 89 48 10 c7 40 14 00 00 00 00 8b 4e 48
89 48 18 8b 4e 4c 89 48 1c f2 0f 11 48 20 8b 4e 50 89 48 28 8b 4e 54 89 48 2c ff 05 55 44 33 22
eb 0a c7 05 66 55 44 33 01 00 00 00 f2 0f 11 4e 48 c7 05 44 33 22 11 00 00 00 00 61 9d e9 99 88
77 66]]
local protection = hex[[
9c 60 b8 01 00 00 00 87 05 44 33 22 11 85 c0 74 04 f3 90 eb f2 a1 55 44 33 22 3d 00 20 00 00 73
61 8b 15 88 77 66 55 85 d2 74 57 6b c0 30 05 77 66 55 44 8b 0a 89 08 8b 54 24 40 8b 0a 89 48 04
8b 54 24 74 8b 4a 58 89 48 08 8b 4a 64 89 48 0c 8b 4d 0c 89 48 10 c7 40 14 08 00 00 00 8b 4e 48
89 48 18 8b 4e 4c 89 48 1c f2 0f 11 40 20 8b 4e 50 89 48 28 8b 4e 54 89 48 2c ff 05 55 44 33 22
eb 0a c7 05 66 55 44 33 01 00 00 00 f2 0f 11 46 48 c7 05 44 33 22 11 00 00 00 00 61 9d e9 99 88
77 66]]
-- uint32 __cdecl drain(void*): copies the batch under the same lock and clears it.
-- 0xffffffff means incomplete batch; no partial results are delivered.
local drain_template = hex[[
56 57 9c b8 01 00 00 00 87 05 44 33 22 11 85 c0 74 04 f3 90 eb f2 a1 55 44 33 22 83 3d 66 55 44
33 00 75 18 3d 00 20 00 00 77 11 8b 7c 24 10 be 77 66 55 44 6b c8 0c fc f3 a5 eb 05 b8 ff ff ff
ff c7 05 55 44 33 22 00 00 00 00 c7 05 66 55 44 33 00 00 00 00 c7 05 44 33 22 11 00 00 00 00 9d
5f 5e c3]]
local sites = {
    {rva=0x6bb45e, slot=0x000, body=regular, original=hex"f2 0f 11 4e 48",
     before=hex"f3 0f 10 44 24 18 f2 0f 10 4e 48 0f 5a c0 f2 0f 5c c8",
     after=hex"f2 0f 10 46 48 f2 0f 10 4e 50 66 0f 2f c8"},
    {rva=0x6bb1de, slot=0x200, body=protection, original=hex"f2 0f 11 46 48",
     before=hex"ba 50 00 00 00 8b 4c 24 14 6a 00 6a 01",
     after=hex"e8 58 a9 04 00 83 c4 08 85 c0 74 0b"},
    {rva=0x6bb34f, slot=0x400, body=protection, original=hex"f2 0f 11 46 48",
     before=hex"8b 44 24 34 6a 00 6a 01 0f 5a c0",
     after=hex"ff 80 f4 00 00 00 8b 4c 24 1c e8 dd a7 04 00"},
}
local DRAIN_SLOT = 0x600
local names = {
    [0x1]="DAMAGE_MELEE",[0x2]="DAMAGE_PROJECTILE",[0x4]="DAMAGE_EXPLOSION",
    [0x8]="DAMAGE_BITE",[0x10]="DAMAGE_FIRE",[0x20]="DAMAGE_MATERIAL",
    [0x40]="DAMAGE_FALL",[0x80]="DAMAGE_ELECTRICITY",[0x100]="DAMAGE_DROWNING",
    [0x200]="DAMAGE_PHYSICS_BODY_DAMAGED",[0x400]="DAMAGE_DRILL",[0x800]="DAMAGE_SLICE",
    [0x1000]="DAMAGE_ICE",[0x2000]="DAMAGE_HEALING",[0x4000]="DAMAGE_PHYSICS_HIT",
    [0x8000]="DAMAGE_RADIOACTIVE",[0x10000]="DAMAGE_POISON",[0x20000]="DAMAGE_MATERIAL_WITH_FLASH",
    [0x40000]="DAMAGE_OVEREATING",[0x80000]="DAMAGE_CURSE",[0x100000]="DAMAGE_HOLY",
}
local function relocate(body, substitutions)
    local parts, start = {}, 1
    while start <= #body do
        local nearest, replacement
        for marker,value in pairs(substitutions) do
            local p = body:find(u32(marker),start,true)
            if p and (not nearest or p<nearest) then nearest,replacement=p,value end
        end
        if not nearest then parts[#parts+1]=body:sub(start); break end
        parts[#parts+1]=body:sub(start,nearest-1)
        parts[#parts+1]=u32(replacement)
        start=nearest+4
    end
    return table.concat(parts)
end
local function codes(base,storage)
    local codebase = storage+DATA_SIZE
    local values = {
        [0x11223344]=storage+32, [0x22334455]=storage+36,
        [0x33445566]=storage+40, [0x44556677]=storage+64,
        [0x55667788]=base+0xe2374c,
    }
    local result = {}
    for i,s in ipairs(sites) do
        local address = codebase+s.slot
        values[0x66778899]=(base+s.rva+5)-(address+#s.body)
        result[i]=relocate(s.body,values)
    end
    values[0x66778899]=nil
    return result, relocate(drain_template,values)
end
local function finite(v)
    return v==v and math.abs(v)<math.huge
end
function N.install()
    local ffi = require("ffi")
    if ffi.arch~="x86" or ffi.os~="Windows" then return nil,"unsupported platform" end
    ffi.cdef[[
        void* __stdcall GetModuleHandleA(const char*);
        void* __stdcall GetCurrentProcess(void);
        void* __stdcall VirtualAlloc(void*, size_t, uint32_t, uint32_t);
        int __stdcall VirtualFree(void*, size_t, uint32_t);
        int __stdcall VirtualProtect(void*, size_t, uint32_t, uint32_t*);
        int __stdcall FlushInstructionCache(void*, const void*, size_t);
        int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);
    ]]
    local k = ffi.load("kernel32")
    local module, process = k.GetModuleHandleA(nil), k.GetCurrentProcess()
    if module==nil then return nil,"module unavailable" end
    local base=tonumber(ffi.cast("uintptr_t",module))
    local function read(addr,n)
        local buf,count=ffi.new("uint8_t[?]",n),ffi.new("size_t[1]")
        if k.ReadProcessMemory(process,ffi.cast("const void*",addr),buf,n,count)==0
            or tonumber(count[0])~=n then return nil end
        return ffi.string(buf,n)
    end
    local dos=read(base,64)
    if not dos or dos:sub(1,2)~="MZ" or get32(dos,0x3c)~=0x130 then return nil,"unknown PE" end
    local pe=read(base+0x130,0x60)
    if not pe or pe:sub(1,6)~=hex"50 45 00 00 4c 01"
        or get32(pe,8)~=0x6794ee3c or get32(pe,40)~=0x9fd290
        or get32(pe,80)~=0xee9000 then return nil,"unknown executable build" end
    local signatures = {
        {0x6b9a90,hex"55 8b ec 83 e4 f8 6a ff"},
        {0x6b9acf,hex"f3 0f 11 54 24 20 8b f2 89 74 24 44"},
        {0x6b9d83,hex"f3 0f 10 86 a4 00 00 00 eb 12"},
        {0x6b9573,hex"68 00 00 10 00 50 e8 12 05 00 00"},
        {0x5d727,hex"b8 00 00 10 00 5f 5e 59 c3"},
        {0x39bd5,hex"a1"..u32(base+0xe2374c)..hex"85 c0 75 3e"},
        {0x3bf579,hex"e8 32 a6 c7 ff 6a 01 57 8b 30"},
        {0x394081,hex"8b 30 6a 01 57"},
    }
    for _,sig in ipairs(signatures) do
        if read(base+sig[1],#sig[2])~=sig[2] then return nil,"damage signature mismatch" end
    end
    local record_t=ffi.typeof([[struct {
        int32_t frame, target, attacker, projectile;
        uint32_t mask, protection;
        double before_hp, after_hp, max_hp;
    }]])
    if ffi.sizeof(record_t)~=RECORD_SIZE or ffi.offsetof(record_t,"before_hp")~=24
        or ffi.offsetof(record_t,"after_hp")~=32 or ffi.offsetof(record_t,"max_hp")~=40 then
        return nil,"record layout mismatch"
    end
    local buffer=ffi.new("uint8_t[?]",CAP*RECORD_SIZE)
    local records=ffi.cast(ffi.typeof("$ *",record_t),buffer)
    local current, installed, storage={}, false, nil
    for i,s in ipairs(sites) do
        local addr=base+s.rva
        if read(addr-#s.before,#s.before)~=s.before or read(addr+5,#s.after)~=s.after then
            return nil,"damage site context mismatch"
        end
        local data=read(addr,5)
        if not data then return nil,"damage site unreadable" end
        current[i]=data
        if data~=s.original then
            if data:byte(1)~=0xe9 then return nil,"unknown damage patch" end
            local dest=(addr+5+get32(data,1))%U32
            local candidate=dest-DATA_SIZE-s.slot
            if candidate<=0 or candidate%0x1000~=0 or (storage and storage~=candidate) then
                return nil,"unknown damage jump"
            end
            storage,installed=candidate,true
        end
    end
    local bodies,drain_body
    if installed then
        -- A process can outlive a Lua state. Reattach only to our complete,
        -- byte-identical installation; never replace another mod's detour.
        if read(storage,#MAGIC)~=MAGIC then return nil,"unknown damage storage" end
        bodies,drain_body=codes(base,storage)
        for i,s in ipairs(sites) do
            local addr=base+s.rva
            local dest=storage+DATA_SIZE+s.slot
            if current[i]~="\233"..u32(dest-(addr+5)) or read(dest,#bodies[i])~=bodies[i] then
                return nil,"incomplete or incompatible damage patch"
            end
        end
        if read(storage+DATA_SIZE+DRAIN_SLOT,#drain_body)~=drain_body then
            return nil,"damage drain mismatch"
        end
    else
        local allocation=k.VirtualAlloc(nil,DATA_SIZE+CODE_SIZE,0x3000,0x04)
        if allocation==nil then return nil,"damage allocation failed" end
        storage=tonumber(ffi.cast("uintptr_t",allocation))
        local ptr=ffi.cast("uint8_t*",allocation)
        local code=ptr+DATA_SIZE
        bodies,drain_body=codes(base,storage)
        ffi.copy(ptr,MAGIC,#MAGIC)
        for i,s in ipairs(sites) do ffi.copy(code+s.slot,bodies[i],#bodies[i]) end
        ffi.copy(code+DRAIN_SLOT,drain_body,#drain_body)
        local prot=ffi.new("uint32_t[1]")
        if k.VirtualProtect(code,CODE_SIZE,0x20,prot)==0
            or k.FlushInstructionCache(process,code,CODE_SIZE)==0 then
            k.VirtualFree(allocation,0,0x8000)
            return nil,"damage code protection failed"
        end
        -- All three original instructions are on the same executable page.
        -- Install during mod initialization, before world simulation.
        local page=ffi.cast("uint8_t*",base+0x6bb000)
        if k.VirtualProtect(page,0x1000,0x40,prot)==0 then
            k.VirtualFree(allocation,0,0x8000)
            return nil,"damage page protection failed"
        end
        for i,s in ipairs(sites) do
            local addr=base+s.rva
            local jump="\233"..u32(storage+DATA_SIZE+s.slot-(addr+5))
            ffi.copy(ffi.cast("uint8_t*",addr),jump,5)
        end
        local previous=ffi.new("uint32_t[1]")
        local restored=k.VirtualProtect(page,0x1000,prot[0],previous)
        local flushed=k.FlushInstructionCache(process,page,0x1000)
        -- Published storage cannot be released while native jumps reference it.
        if restored==0 or flushed==0 then return nil,"damage patch protection/cache failure" end
        for i,s in ipairs(sites) do
            local addr=base+s.rva
            if read(addr,5)~="\233"..u32(storage+DATA_SIZE+s.slot-(addr+5)) then
                return nil,"damage patch publication incomplete"
            end
        end
    end
    local drain=ffi.cast("uint32_t (__cdecl *)(void*)",storage+DATA_SIZE+DRAIN_SLOT)
    local sequence,failed=0,false
    local provider={}
    function provider.reset()
        drain(buffer)
        sequence,failed=0,false
    end
    function provider.poll()
        local count=tonumber(drain(buffer))
        if count>CAP then failed=true end
        if failed then return nil,"incomplete damage session" end
        local out={}
        for i=0,count-1 do
            sequence=sequence+1
            local r=records[i]
            local mask=tonumber(r.mask)
            local kind=names[mask]
            -- Known combined non-holy masks have exactly zero holy damage.
            -- Never guess the holy contribution of an unresolved combined mask.
            if not kind and mask>0 and mask<0x100000 then kind="MIXED" end
            local before,after,max=tonumber(r.before_hp),tonumber(r.after_hp),tonumber(r.max_hp)
            if kind and finite(before) and finite(after) and finite(max) then
                local amount=before-after
                if amount<0 then
                    amount=math.min(0,before-math.min(after,max))
                    if r.protection~=0 then amount=0 end
                end
                if amount~=0 then
                    local e=D.normalize({
                        sequence=sequence,frame=tonumber(r.frame),target=tonumber(r.target),
                        attacker=math.max(0,tonumber(r.attacker)),projectile=math.max(0,tonumber(r.projectile)),
                        kind=kind,amount=amount,holy_amount=kind=="MIXED" and 0 or nil,
                    })
                    if e then
                        -- Optional metadata from the already captured HP write.
                        -- A later hit on a dead entity must not replace the lethal hit.
                        e.lethal=amount>0 and before>0 and after<=0
                        out[#out+1]=e
                    end
                end
            end
        end
        return out
    end
    provider.reset()
    return provider
end
return N
