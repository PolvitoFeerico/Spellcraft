-- Stage 2: one active Holy Mountain checkpoint, five lives per activation.
local C = {}
local KEY = "spellcraft_respawn_checkpoint_v1"
local MOUNTAIN = "$biome_holymountain"
local CHUNK = 512
local LIVES = 5
local MAX_REGION = 128
local regions = {}

local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function cell_key(x,y)
    return tostring(x)..":"..tostring(y)
end
local function mountain_cell(x,y)
    return BiomeMapGetName(x*CHUNK+CHUNK/2,y*CHUNK+CHUNK/2)==MOUNTAIN
end
-- A connected band of Holy Mountain chunks is one checkpoint, not one
-- checkpoint per portal or per chunk. Resolve on first visit and cache it.
local function region_at(x,y)
    if BiomeMapGetName(x,y)~=MOUNTAIN then return nil end
    local cx,cy=math.floor(x/CHUNK),math.floor(y/CHUNK)
    local key=cell_key(cx,cy)
    if regions[key]~=nil then return regions[key] or nil end
    if not mountain_cell(cx,cy) then return nil end
    local queue,seen={{cx,cy}},{[key]=true}
    local min_x,min_y=cx,cy
    local cursor=1
    while cursor<=#queue do
        local p=queue[cursor]
        cursor=cursor+1
        if p[1]<min_x or (p[1]==min_x and p[2]<min_y) then
            min_x,min_y=p[1],p[2]
        end
        for _,d in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
            local nx,ny=p[1]+d[1],p[2]+d[2]
            local nk=cell_key(nx,ny)
            if not seen[nk] then
                seen[nk]=true
                if mountain_cell(nx,ny) then
                    queue[#queue+1]={nx,ny}
                    if #queue>MAX_REGION then
                        -- Unknown/custom oversized biome: do not invent an ID.
                        regions[key]=false
                        return nil
                    end
                end
            end
        end
    end
    local id=cell_key(min_x,min_y)
    for _,p in ipairs(queue) do regions[cell_key(p[1],p[2])]=id end
    return id
end

local function encode(id,x,y,lives)
    return string.format("%s|%.17g|%.17g|%d",id,x,y,lives)
end
local function read()
    local raw=GlobalsGetValue(KEY,"")
    local id,x,y,lives=raw:match("^([%-]?%d+:[%-]?%d+)|([^|]+)|([^|]+)|(%d+)$")
    x,y,lives=tonumber(x),tonumber(y),tonumber(lives)
    if not id or not finite(x) or not finite(y) or not lives
        or lives<1 or lives>LIVES then return nil end
    return {id=id,x=x,y=y,lives=lives}
end
function C.observe(player)
    local x,y=EntityGetTransform(player)
    if not finite(x) or not finite(y) then return end
    local id=region_at(x,y)
    if not id then return end
    local active=read()
    -- Returning to the currently active mountain (including a respawn)
    -- never moves the anchor or replenishes lives.
    if active and active.id==id then return end
    GlobalsSetValue(KEY,encode(id,x,y,LIVES))
end
function C.destination(start_x,start_y)
    local active=read()
    if not active then return start_x,start_y,nil end
    local remaining=active.lives-1
    -- Death number five returns to the initial zone, not the mountain.
    if remaining==0 then return start_x,start_y,"" end
    return active.x,active.y,encode(active.id,active.x,active.y,remaining)
end
function C.commit(next_state)
    if next_state~=nil then GlobalsSetValue(KEY,next_state) end
end
return C
