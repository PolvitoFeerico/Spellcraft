-- Stage 3: preserve the player entity and inventory while travelling as a soul.
-- Only components enabled at suspension are marked and restored.
local S={}
local ROOT="mods/spellcraft/mechanics/spirit/"
local TAG="spellcraft_spirit"
local SUSPENDED="spellcraft_spirit_suspended"
local VISUAL="spellcraft_spirit_visual"
local CONTROL_SNAPSHOT="spellcraft_spirit_controls_snapshot"
local CONTROL_WAS_ENABLED="spellcraft_spirit_controls_was_enabled"
local CORPSE="spellcraft_spirit_corpse"
local KEY="spellcraft_spirit_death_v1"
local SPEED=4
local RADIUS=14
local last_move=-1
local gui
-- The native player renderer dereferences an active ControlsComponent.
-- Keep it registered; suppress its input via its own enabled member instead.
local keep={ControlsComponent=true,Inventory2Component=true,WalletComponent=true,GameStatsComponent=true,
    StreamingKeepAliveComponent=true,AudioListenerComponent=true,LightComponent=true,
    VariableStorageComponent=true,HotspotComponent=true,InheritTransformComponent=true}
local child_keep={VariableStorageComponent=true,ItemComponent=true,ItemActionComponent=true,
    MaterialInventoryComponent=true,HotspotComponent=true,InheritTransformComponent=true}
local target_tags={"mortal","human","hittable","peasant","prey","teleportable","homing_target","polymorphable"}
local function alive(e) return type(e)=="number" and e>0 and EntityGetIsAlive(e) end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function death_position()
    local a,b=GlobalsGetValue(KEY,""):match("^([^|]+)|([^|]+)$")
    local x,y=tonumber(a),tonumber(b)
    if finite(x) and finite(y) then return x,y end
end
local function walk(e,fn,root)
    if not alive(e) then return end
    fn(e,root)
    for _,child in ipairs(EntityGetAllChildren(e) or {}) do walk(child,fn,false) end
end
local function suspend_controls(player)
    for _,c in ipairs(EntityGetComponentIncludingDisabled(player,"ControlsComponent") or {}) do
        if ComponentGetIsEnabled(c) or ComponentHasTag(c,SUSPENDED) then
            if not ComponentHasTag(c,CONTROL_SNAPSHOT) then
                if ComponentGetValue2(c,"enabled") then ComponentAddTag(c,CONTROL_WAS_ENABLED) end
                ComponentAddTag(c,CONTROL_SNAPSHOT)
            end
            ComponentSetValue2(c,"enabled",false)
            -- Recover components suspended by the previous version, including saved souls.
            if ComponentHasTag(c,SUSPENDED) then
                EntitySetComponentIsEnabled(player,c,true)
                ComponentRemoveTag(c,SUSPENDED)
            end
        end
    end
end
local function suspend(player)
    suspend_controls(player)
    walk(player,function(e,root)
        local allowed=root and keep or child_keep
        for _,c in ipairs(EntityGetAllComponents(e) or {}) do
            if not allowed[ComponentGetTypeName(c)] and not ComponentHasTag(c,VISUAL) and ComponentGetIsEnabled(c) then
                ComponentAddTag(c,SUSPENDED)
                EntitySetComponentIsEnabled(e,c,false)
            end
        end
    end,true)
    for _,t in ipairs(target_tags) do
        if EntityHasTag(player,t) then
            EntityAddTag(player,"spellcraft_spirit_removed_"..t)
            EntityRemoveTag(player,t)
        end
    end
end
local function restore(player)
    for _,c in ipairs(EntityGetComponentIncludingDisabled(player,"ControlsComponent") or {}) do
        if ComponentHasTag(c,CONTROL_SNAPSHOT) then
            ComponentSetValue2(c,"enabled",ComponentHasTag(c,CONTROL_WAS_ENABLED))
            ComponentRemoveTag(c,CONTROL_WAS_ENABLED)
            ComponentRemoveTag(c,CONTROL_SNAPSHOT)
        end
    end
    walk(player,function(e)
        for _,c in ipairs(EntityGetAllComponents(e) or {}) do
            if ComponentHasTag(c,SUSPENDED) then
                ComponentRemoveTag(c,SUSPENDED)
                EntitySetComponentIsEnabled(e,c,true)
            end
        end
    end,true)
    for _,t in ipairs(target_tags) do
        local marker="spellcraft_spirit_removed_"..t
        if EntityHasTag(player,marker) then
            EntityAddTag(player,t)
            EntityRemoveTag(player,marker)
        end
    end
end
local function add_visual(player)
    if EntityGetFirstComponentIncludingDisabled(player,"SpriteComponent",VISUAL) then return end
    EntityAddComponent2(player,"SpriteComponent",{
        _tags=VISUAL,image_file=ROOT.."soul.xml",rect_animation="idle",
        next_rect_animation="idle",offset_x=12,offset_y=12,alpha=1,
        emissive=true,z_index=0.9
    })
end
local function remove_visual(player)
    for _,c in ipairs(EntityGetComponentIncludingDisabled(player,"SpriteComponent",VISUAL) or {}) do
        EntityRemoveComponent(player,c)
    end
end
local function ensure_corpse(x,y)
    for _,e in ipairs(EntityGetInRadiusWithTag(x,y,32,CORPSE) or {}) do
        if alive(e) then return e end
    end
    local e=EntityLoad(ROOT.."corpse.xml",x,y)
    if alive(e) then
        EntitySetTransform(e,x,y,math.pi/2,1,1)
        return e
    end
end
local function set_filter(on)
    GameSetPostFxParameter("spellcraft_spirit_mode",on and 1 or 0,0,0,0)
end
local function restore_body(player,x,y)
    local model=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    if not model then return false end
    local max_hp=ComponentGetValue2(model,"max_hp")
    if not finite(max_hp) or max_hp<=0 then return false end
    -- Move before enabling collisions/controls and restore only marked components.
    EntityApplyTransform(player,x,y,0,1,1)
    ComponentSetValue2(model,"hp",max_hp)
    remove_visual(player)
    restore(player)
    local character=EntityGetFirstComponentIncludingDisabled(player,"CharacterDataComponent")
    if character then ComponentSetValue2(character,"mVelocity",0,0) end
    local inventory=EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
    if inventory then ComponentSetValue2(inventory,"mForceRefresh",true) end
    EntityRemoveTag(player,TAG)
    GlobalsSetValue(KEY,"")
    GameSetCameraFree(false)
    GameSetCameraPos(x,y)
    set_filter(false)
    return true
end
-- Native key constants, loaded from the installed game. No guessed codes.
local keys
local function resolve_keys()
    if keys then return keys end
    dofile_once("data/scripts/debug/keycodes.lua")
    local function key(c) return _G["Key_"..c] or _G["Key_"..c:upper()] end
    local k={w=key("w"),a=key("a"),s=key("s"),d=key("d"),e=key("e")}
    for _,name in ipairs({"w","a","s","d","e"}) do
        if type(k[name])~="number" then return nil end
    end
    keys=k
    return keys
end
function S.active(player) return alive(player) and EntityHasTag(player,TAG) end
function S.enter(player,model,x,y)
    local k=resolve_keys()
    if not k then return false end
    local dx,dy=EntityGetTransform(player)
    if not finite(dx) or not finite(dy) then return false end
    local corpse=ensure_corpse(dx,dy)
    if not corpse then return false end
    local max_hp=ComponentGetValue2(model,"max_hp")
    if not finite(max_hp) or max_hp<=0 then EntityKill(corpse); return false end
    -- A hidden positive HP prevents the native terminal game-over transition.
    -- It does not make the player corporeal: the damage component is suspended.
    GlobalsSetValue(KEY,string.format("%.17g|%.17g",dx,dy))
    EntityAddTag(player,TAG)
    local ok=pcall(function()
        ComponentSetValue2(model,"hp",max_hp)
        suspend(player)
        add_visual(player)
        EntityApplyTransform(player,x,y,0,1,1)
        GameSetCameraFree(true)
        GameSetCameraPos(x,y)
        set_filter(true)
    end)
    if not ok then
        restore_body(player,dx,dy)
        EntityKill(corpse)
        return false
    end
    last_move=GameGetFrameNum()
    return true
end
local function down(k) return InputIsKeyDown(k) and 1 or 0 end
function S.surrender(player)
    if not S.active(player) then return false end
    local x,y=EntityGetTransform(player)
    local dx,dy=death_position()
    if not finite(x) or not finite(y) or not restore_body(player,x,y) then return false end
    -- Restore the engine's required components before invoking its terminal path.
    GameAddFlagRun("spellcraft_run_surrendered")
    if dx then
        for _,e in ipairs(EntityGetInRadiusWithTag(dx,dy,32,CORPSE) or {}) do
            if alive(e) then EntityKill(e) end
        end
    end
    local model=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    if model then ComponentSetValue2(model,"wait_for_kill_flag_on_death",false) end
    GameDestroyInventoryItems(player)
    EntityKill(player)
    GameTriggerGameOver()
    return true
end
function S.update(player)
    if not S.active(player) then return end
    suspend_controls(player)
    local dx,dy=death_position()
    local k=resolve_keys()
    local x,y=EntityGetTransform(player)
    if not finite(x) or not finite(y) then return end
    if not dx or not k then
        -- Recover the suspended player if persisted state is unavailable.
        restore_body(player,x,y)
        return
    end
    if GameHasFlagRun("spellcraft_death_screen_open") then
        last_move=GameGetFrameNum()
        add_visual(player)
        GameSetCameraFree(true)
        GameSetCameraPos(x,y)
        set_filter(true)
        return
    end
    local frame=GameGetFrameNum()
    if frame~=last_move then
        last_move=frame
        local vx=down(k.d)-down(k.a)
        local vy=down(k.s)-down(k.w)
        local length=math.sqrt(vx*vx+vy*vy)
        if length>0 then
            x,y=x+vx*SPEED/length,y+vy*SPEED/length
            EntityApplyTransform(player,x,y,0,1,1)
        end
        -- Re-suspend any newly enabled inventory or perk components.
        suspend(player)
        add_visual(player)
        local distance2=(dx-x)^2+(dy-y)^2
        if distance2<=64^2 then
            local corpse=ensure_corpse(dx,dy)
            if corpse and distance2<=RADIUS^2 and InputIsKeyJustDown(k.e) then
                if restore_body(player,dx,dy) then
                    for _,e in ipairs(EntityGetInRadiusWithTag(dx,dy,32,CORPSE) or {}) do
                        if alive(e) then EntityKill(e) end
                    end
                    GamePrint("Has resucitado")
                end
                return
            end
        end
    end
    GameSetCameraFree(true)
    GameSetCameraPos(x,y)
    set_filter(true)
end
function S.draw(hidden)
    gui=gui or GuiCreate()
    GuiStartFrame(gui)
    if hidden then return end
    local player
    for _,e in ipairs(EntityGetWithTag(TAG) or {}) do
        if alive(e) then player=e; break end
    end
    if not player then return end
    local dx,dy=death_position()
    if not dx then return end
    local x,y=EntityGetTransform(player)
    local vx,vy=dx-x,dy-y
    local dist=math.sqrt(vx*vx+vy*vy)
    local w,h=GuiGetScreenDimensions(gui)
    if dist<=RADIUS then
        GuiText(gui,w*0.5-28,h*0.5+20,"E: Resucitar")
        return
    end
    local scale=math.max(0.25,math.min(1,dist/500))
    local cx,cy=w*0.5+vx/dist*48,h*0.5+vy/dist*48
    GuiImage(gui,701,cx-24*scale,cy-16*scale,ROOT.."arrow.png",1,scale,scale,math.atan2(vy,vx))
end
return S
