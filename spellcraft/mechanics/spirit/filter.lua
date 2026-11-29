-- Add a private uniform to the existing final shader, without overriding
-- native blindness, damage flashes or other post-processing parameters.
local path="data/shaders/post_final.frag"
local source=ModTextFileGetContent(path)
local uniform="uniform vec4 spellcraft_spirit_mode;"
if source and not source:find(uniform,1,true) then
    local anchor="uniform sampler2D tex_bg;"
    local output="gl_FragColor.rgb  = color;"
    local p=source:find(anchor,1,true)
    local q=source:find(output,1,true)
    if p and q then
        source=source:sub(1,q-1)..[[float sc_luma = dot(color.rgb, vec3(0.299, 0.587, 0.114));
    vec3 sc_ethereal = mix(vec3(0.14,0.27,0.43), vec3(0.95,0.99,1.0), clamp(sc_luma,0.0,1.0));
    gl_FragColor.rgb = mix(color.rgb, sc_ethereal, 0.82 * clamp(spellcraft_spirit_mode.x,0.0,1.0));]]..source:sub(q+#output)
        source=source:sub(1,p-1)..uniform.."\n"..source:sub(p)
        ModTextFileSetContent(path,source)
    end
end
