-- Read-only lives HUD, below the native wand bar.
local H={}
local C=dofile("mods/spellcraft/mechanics/checkpoint.lua")
local ROOT="mods/spellcraft/mechanics/checkpoint/"
local LIFE=ROOT.."heart_life.png"
local INFINITE=ROOT.."heart_infinite.png"
local X,Y=23,48
local STEP=20
local gui

function H.draw(hidden)
    gui=gui or GuiCreate()
    GuiStartFrame(gui)
    if hidden then return end
    local players=EntityGetWithTag("player_unit") or {}
    if #players==0 and #(EntityGetWithTag("polymorphed_player") or {})==0 then return end
    local lives=C.remaining()
    if lives then
        -- Fixed slots. Consumed lives leave their positions empty (right to left).
        for slot=1,5 do
            if slot<=lives then
                GuiImage(gui,100+slot,X+(slot-1)*STEP,Y,LIFE,1,1,1,0)
            end
        end
    else
        -- One distinct permanent heart, including after the fifth death.
        GuiImage(gui,106,X-1,Y-1,INFINITE,1,0.75,0.75,0)
    end
end
return H
