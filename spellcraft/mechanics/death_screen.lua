-- Stage 4: modal death screen. Only an explicit choice dismisses the modal.
local M={}
local ROOT="mods/spellcraft/mechanics/death_screen/assets/"
local OPEN="spellcraft_death_screen_open"
local REPORT="spellcraft_death_report_visible"
local END="spellcraft_run_surrendered"
local DATA="spellcraft_death_report_"
local pending={}
local gui, armed=false,false
local paths={background=ROOT.."defeated.png",left=ROOT.."surrender.png",
    right=ROOT.."resurrection.png",left_glow=ROOT.."surrender_glow.png",
    right_glow=ROOT.."resurrection_glow.png",flame=ROOT.."flame.png",black=ROOT.."black.png"}
-- File availability is determined in init.lua, not while drawing.
local available={}
for k,path in pairs(paths) do available[k]=ModDoesFileExist(path) end
dofile_once("data/scripts/lib/utilities.lua")
local kinds={
    DAMAGE_MELEE="Cuerpo a cuerpo",DAMAGE_PROJECTILE="Proyectil",
    DAMAGE_EXPLOSION="Explosión",DAMAGE_BITE="Mordedura",DAMAGE_FIRE="Fuego",
    DAMAGE_MATERIAL="Material",DAMAGE_FALL="Caída",DAMAGE_ELECTRICITY="Electricidad",
    DAMAGE_DROWNING="Ahogamiento",DAMAGE_PHYSICS_BODY_DAMAGED="Daño físico",
    DAMAGE_DRILL="Perforación",DAMAGE_SLICE="Corte",DAMAGE_ICE="Hielo",
    DAMAGE_HEALING="Curación",DAMAGE_PHYSICS_HIT="Impacto físico",
    DAMAGE_RADIOACTIVE="Radiación",DAMAGE_POISON="Veneno",
    DAMAGE_MATERIAL_WITH_FLASH="Material",DAMAGE_OVEREATING="Sobrealimentación",
    DAMAGE_CURSE="Maldición",DAMAGE_HOLY="Sagrado",MIXED="Mixto"
}
local UNKNOWN="No identificado"
local function alive(e)
    return type(e)=="number" and e>0 and EntityGetIsAlive(e)
end
local function clean(s)
    if type(s)~="string" then return nil end
    s=s:gsub("[%c]"," ")
    if s=="" or s=="$" then return nil end
    return s
end
local function name(e,allow_file)
    if not alive(e) then return nil end
    local n=clean(EntityGetName(e))
    if n and not n:match("^DEBUG_NAME:") then
        if n:sub(1,1)=="$" then n=clean(GameTextGetTranslatedOrNot(n)) end
        if n and n:sub(1,1)~="$" then return n end
    end
    if allow_file then
        local f=EntityGetFilename(e)
        if type(f)=="string" then
            return clean(f:match("([^/\\]+)%.xml$"))
        end
    end
end
function M.observe(event)
    -- Only a verified transition from positive HP to nonpositive HP is lethal.
    if event.lethal~=true or not alive(event.target)
        or not EntityHasTag(event.target,"player_unit")
        or EntityHasTag(event.target,"spellcraft_spirit") then return end
    local attacker=event.attacker==event.target and "El propio jugador"
        or name(event.attacker,true)
    local projectile=name(event.projectile,true)
    local action
    if alive(event.projectile) then
        local c=EntityGetFirstComponentIncludingDisabled(event.projectile,"ItemActionComponent")
        if c then action=clean(ComponentGetValue2(c,"action_id")) end
    end
    pending[event.target]={frame=event.frame,attacker=attacker or UNKNOWN,
        kind=kinds[event.kind] or event.kind or UNKNOWN,
        projectile=action or projectile or UNKNOWN,
        amount=string.format("%.2f",event.amount*25)}
end
function M.reset_events() pending={} end
function M.is_open()
    return GameHasFlagRun(OPEN) and not GameHasFlagRun(END)
end
function M.open(player)
    local r=pending[player]
    local now=GameGetFrameNum()
    if not r or now-r.frame<0 or now-r.frame>1 then r={} end
    pending[player]=nil
    for _,key in ipairs({"attacker","kind","projectile","amount"}) do
        GlobalsSetValue(DATA..key,r[key] or UNKNOWN)
    end
    GameAddFlagRun(OPEN)
    GameAddFlagRun(REPORT)
    armed=false
end
local function close()
    GameRemoveFlagRun(OPEN)
    GameRemoveFlagRun(REPORT)
    armed=false
end
local function centered(text,x,y,max_width)
    local w=GuiGetTextDimensions(gui,text)
    if max_width and w>max_width then
        -- Preserve UTF-8 boundaries when shortening a long entity name.
        local short=text
        while #short>1 and GuiGetTextDimensions(gui,short.."...")>max_width do
            short=short:gsub("[\128-\191]*$","")
            short=short:sub(1,-2)
        end
        text=short.."..."
        w=GuiGetTextDimensions(gui,text)
    end
    GuiText(gui,x-w/2,y,text)
end
local function image_fit(id,key,x,y,w,h,alpha)
    if not available[key] then return end
    local iw,ih=GuiGetImageDimensions(gui,paths[key])
    if not iw or not ih or iw<=0 or ih<=0 then return end
    GuiOptionsAddForNextWidget(gui,GUI_OPTION.NonInteractive)
    GuiImage(gui,id,x,y,paths[key],alpha or 1,w/iw,h/ih,0)
end
local function hitbox(id,x,y,w,h)
    GuiOptionsAddForNextWidget(gui,GUI_OPTION.AlwaysClickable)
    GuiOptionsAddForNextWidget(gui,GUI_OPTION.DrawNoHoverAnimation)
    GuiImageNinePiece(gui,id,x,y,w,h,0)
    local clicked,_,hovered=GuiGetPreviousWidgetInfo(gui)
    -- Native nine-piece widgets expose hover; direct mouse edge is a fallback.
    return hovered and (clicked or InputIsMouseButtonJustDown(1)),hovered
end
local function fire(id,x,y,w,h,cold,frame)
    if not available.flame then return end
    local r,g,b=cold and 0.25 or 1,cold and 0.72 or 0.48,cold and 1 or 0.08
    -- Deterministic UI-only particles; do not touch the game's RNG or world.
    for i=1,26 do
        local age=((frame+i*17)%64)/64
        local px=x+w*(0.04+0.92*((i*37)%97)/97)
        local py=y+h*(0.25+0.66*((i*23)%41)/41)-age*h*0.78
        px=px+math.sin(age*8+i)*w*0.018
        local scale=(1-age)*0.23+0.08
        GuiColorSetForNextWidget(gui,r+(1-r)*age,g+(1-g)*age,b+(1-b)*age,(1-age)^1.6*0.9)
        GuiOptionsAddForNextWidget(gui,GUI_OPTION.NonInteractive)
        GuiImage(gui,id+i,px,py,paths.flame,1,scale,scale,math.sin(i+age*6)*0.2)
    end
end
local function button(id,key,x,y,w,h,cold,frame)
    if not available[key] then
        local label=cold and "Rendición" or "Resurrección"
        local tw=GuiGetTextDimensions(gui,label)
        GuiColorSetForNextWidget(gui,cold and 0.45 or 1,cold and 0.8 or 0.5,cold and 1 or 0.12,1)
        return GuiButton(gui,id,x+(w-tw)/2,y+h/2,label)
    end
    GuiZSet(gui,-20003)
    local clicked,hover=hitbox(id,x,y,w,h)
    GuiZSet(gui,-20001)
    if hover and available[key.."_glow"] then
        local a=0.58+0.20*math.sin(frame*0.13)
        GuiColorSetForNextWidget(gui,cold and 0.18 or 1,cold and 0.65 or 0.39,cold and 1 or 0.05,a)
        image_fit(id+100,key.."_glow",x-w*0.025,y-h*0.07,w*1.05,h*1.14,1)
    end
    GuiZSet(gui,-20002)
    if hover then
        GuiColorSetForNextWidget(gui,cold and 0.87 or 1,cold and 0.98 or 0.89,cold and 1 or 0.72,1)
    end
    image_fit(id+200,key,x,y,w,h,1)
    if hover then
        GuiZSet(gui,-20004)
        fire(id+300,x,y,w,h,cold,frame)
    end
    return clicked
end
function M.draw(surrender)
    gui=gui or GuiCreate()
    GuiStartFrame(gui)
    if not M.is_open() then return end
    local player
    for _,e in ipairs(EntityGetWithTag("spellcraft_spirit") or {}) do
        if alive(e) then player=e; break end
    end
    if not player then return end
    -- Wait for release of the input that may have caused the death.
    if not InputIsMouseButtonDown(1) then armed=true end
    local w,h=GuiGetScreenDimensions(gui)
    if w<=0 or h<=0 then return end
    GuiZSet(gui,-20000)
    if available.black then
        image_fit(10,"black",0,0,w,h,1)
    else
        GuiOptionsAddForNextWidget(gui,GUI_OPTION.NonInteractive)
        GuiColorSetForNextWidget(gui,0,0,0,1)
        GuiImageNinePiece(gui,10,0,0,w,h,1)
    end
    GuiZSet(gui,-20001)
    local aw=math.min(w,h*0.68*16/9)
    local ah=aw*9/16
    if available.background then
        image_fit(11,"background",(w-aw)/2,math.max(0,(h*0.68-ah)/2),aw,ah,1)
    else
        centered("DERROTADO",w/2,h*0.30)
        centered("¿Seguirás esforzándote?",w/2,h*0.42)
    end
    if GameHasFlagRun(REPORT) then
        local a=GlobalsGetValue(DATA.."attacker",UNKNOWN)
        local k=GlobalsGetValue(DATA.."kind",UNKNOWN)
        local p=GlobalsGetValue(DATA.."projectile",UNKNOWN)
        local d=GlobalsGetValue(DATA.."amount",UNKNOWN)
        local y=h*0.665
        local _,th=GuiGetTextDimensions(gui,"Daño")
        local line=th+2
        GuiZSet(gui,-20002)
        GuiColorSetForNextWidget(gui,0.88,0.85,0.82,1)
        centered("Causante: "..a,w/2,y,w*0.82)
        GuiColorSetForNextWidget(gui,0.88,0.85,0.82,1)
        centered("Tipo: "..k.."   |   Daño: "..d,w/2,y+line,w*0.82)
        GuiColorSetForNextWidget(gui,0.88,0.85,0.82,1)
        centered("Hechizo / proyectil: "..p,w/2,y+line*2,w*0.82)
        GuiZSet(gui,-20003)
        if GuiButton(gui,12,w*0.92,y,"X") and armed then
            GameRemoveFlagRun(REPORT)
        end
    end
    local bw=math.min(w*0.37,h*0.175*2020/778)
    local bh=bw*778/2020
    local by=h-bh-3
    local left=button(1000,"left",w*0.25-bw/2,by,bw,bh,true,GameGetFrameNum())
    local right=button(2000,"right",w*0.75-bw/2,by,bw,bh,false,GameGetFrameNum())
    if armed and left then
        -- End the current run only on the explicit Rendición selection.
        if surrender(player) then close() end
    elseif armed and right then
        close()
    end
end
return M
