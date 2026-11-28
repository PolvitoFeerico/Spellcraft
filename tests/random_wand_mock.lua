local file = (arg[1] or "spellcraft") .. "/laboratory/player.lua"
local raw_dofile = dofile
local seed, fail, next_id, entities, fields, flags, messages, prior
local function reset(s, should_fail)
    seed, fail, next_id, flags, messages, prior = s, should_fail, 100, {}, {}, 0
    entities = {[1]={children={2}}, [2]={name="inventory_quick",children={3,4}},
        [3]={children={5,6}}, [4]={children={7}}, [5]={}, [6]={}, [7]={}}
    fields = {[1]={Inventory2Component={}},[3]={AbilityComponent={use_gun_script=true},ItemComponent={inventory_slot={0,0}}},
        [4]={AbilityComponent={use_gun_script=true},ItemComponent={inventory_slot={1,0}}},
        [5]={ItemActionComponent={action_id="OLD"}}, [6]={}, [7]={ItemActionComponent={action_id="SECOND"}}}
    flags.PERK_PICKED_EDIT_WANDS_EVERYWHERE = true
    ACTION_TYPE_PROJECTILE=0
    actions = {}
    for i=1,30 do actions[i]={id="P"..i,type=0,max_uses=i%2==0 and -1 or nil} end
    actions[#actions+1]={id="LIMITED",type=0,max_uses=3}
    actions[#actions+1]={id="MODIFIER",type=2}
    actions[#actions+1]={id="ENGINE_LAB_TEST",type=0}
    actions[#actions+1]={id="P1",type=0}
    OnPlayerSpawned=function() prior=prior+1 end
end
function dofile_once() end
function GameHasFlagRun(f) return flags[f] or false end
function GameAddFlagRun(f) flags[f]=true end
function GamePrint(s) messages[#messages+1]=s end
function EntityGetAllChildren(e) return entities[e].children end
function EntityGetName(e) return entities[e].name end
function EntityGetTransform() return 10,20 end
function SetRandomSeed() math.randomseed(seed) end
function Random(a,b) return math.random(a,b) end
function EntityGetFirstComponentIncludingDisabled(e,c) return fields[e] and fields[e][c] end
function ComponentGetValue2(c,k) if k=="inventory_slot" then return table.unpack(c[k]) end return c[k] end
function ComponentSetValue2(c,k,...) if k=="inventory_slot" then c[k]={...} else c[k]=(...) end end
function ComponentObjectSetValue2(c,o,k,v) c[o]=c[o] or {}; c[o][k]=v end
function CreateItemActionEntity(id) next_id=next_id+1; if fail and next_id==101 then return 0 end; entities[next_id]={}; fields[next_id]={ItemComponent={},ItemActionComponent={action_id=id}}; return next_id end
function EntitySetComponentsWithTagEnabled(e,t,v) entities[e].disabled=not v end
function EntityRemoveFromParent(e) for _,parent in pairs(entities) do for i=#(parent.children or {}),1,-1 do if parent.children[i]==e then table.remove(parent.children,i) end end end end
function EntityKill(e) entities[e].dead=true end
function EntityAddChild(e,c) entities[e].children[#entities[e].children+1]=c end
local function run(s, failure)
    reset(s,failure); raw_dofile(file).wrap_spawn(); OnPlayerSpawned(1)
    assert(prior==1)
    if failure then assert(not flags.spellcraft_lab_wand_configured and not entities[5].dead and not fields[3].AbilityComponent.gun_config); assert(not fields[3].AbilityComponent.ui_name and not fields[3].ItemComponent.item_name); return end
    assert(flags.spellcraft_lab_wand_configured and entities[5].dead and not entities[6].dead and not entities[7].dead)
    local ability=fields[3].AbilityComponent
    assert(ability.gun_config.deck_capacity==26 and ability.mana_max==1000000 and ability.mana_charge_speed==1000000 and ability.mana==1000000)
    assert(ability.gun_config.shuffle_deck_when_empty==false)
    assert(ability.gun_config.actions_per_round>=1 and ability.gun_config.actions_per_round<=3)
    assert(ability.gun_config.reload_time>=12 and ability.gun_config.reload_time<=60)
    assert(ability.gunaction_config.speed_multiplier>=0.8 and ability.gunaction_config.speed_multiplier<=1.2)
    assert(ability.gunaction_config.fire_rate_wait>=3 and ability.gunaction_config.fire_rate_wait<=30)
    assert(ability.gunaction_config.spread_degrees>=-5 and ability.gunaction_config.spread_degrees<=15)
    assert(not fields[4].AbilityComponent.gun_config and #entities[3].children==2)
    assert(ability.ui_name=="For Azeroth" and fields[3].ItemComponent.item_name=="For Azeroth" and fields[3].ItemComponent.always_use_item_name_in_ui)
    assert(not fields[4].AbilityComponent.ui_name and not fields[4].ItemComponent.item_name)
    local seen, selected={},{}
    for i=101,101 do local c=fields[i]; local id=c.ItemActionComponent.action_id; assert(id:match("^P%d+$") and not seen[id] and c.ItemComponent.uses_remaining==-1 and c.ItemComponent.inventory_slot[1]==i-101 and entities[i].disabled); seen[id]=true; selected[#selected+1]=id end
    OnPlayerSpawned(1); assert(prior==2 and next_id==101)
    return table.concat(selected,",")
end
assert(run(1)~=run(2)); print("PASS one random unlimited projectile, original stat ranges, no shuffle, custom name, other wand, resume")
run(3,true); print("PASS failed card creation preserves original wand")
