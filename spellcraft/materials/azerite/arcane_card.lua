-- Production card: deliberate, indirect primordial channeling.
local arcane=dofile("mods/spellcraft/materials/azerite/arcane.lua")
table.insert(actions,{
    id="SPELLCRAFT_AZERITE_CHANNEL",
    name="Canalización primordial",
    description="Canaliza Azerita de un recipiente transportado a la varita. Puede pagar maná y potenciar los proyectiles del hechizo siguiente; también utiliza reservas biológicas existentes.",
    sprite="data/ui_gfx/gun_actions/damage.png",
    type=ACTION_TYPE_MODIFIER,
    spawn_level="2,3,4,5,6",
    spawn_probability="0.3,0.5,0.6,0.6,0.6",
    price=160,
    mana=0,
    action=function()
        if reflecting then return end
        local next_action=deck and deck[1]
        local cost=next_action and (next_action.mana or ACTION_MANA_DRAIN_DEFAULT)
        if not next_action or next_action.uses_remaining==0 or type(cost)~="number" then
            draw_actions(1,true)
            return
        end
        local ok,result=pcall(arcane.prepare,GetUpdatedEntityID(),math.max(0,cost))
        if not ok or not result then draw_actions(1,true);return end
        local before=mana
        if result.factor>1 then
            local path="mods/spellcraft/materials/azerite/arcane_damage_"..result.factor..".xml"
            local extra=c.extra_entities or ""
            if not (","..extra..","):find(","..path..",",1,true) then
                if extra~="" and extra:sub(-1)~="," then extra=extra.."," end
                c.extra_entities=extra..path..","
            end
        end
        mana=before+result.mana_credit
        local drawn,why=pcall(draw_actions,1,true)
        -- Unused credit cannot replenish conventional mana. Energy spent
        -- on an aborted/invalid shot is not refunded automatically.
        mana=math.min(before,mana)
        if not drawn then error(why,0) end
    end
})
