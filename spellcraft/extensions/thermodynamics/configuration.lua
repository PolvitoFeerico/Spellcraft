-- EXT-003: world-start thermal defaults. Every simulated material is
-- enumerated from CellFactory, including materials registered by other mods.
-- Defaults are experimental normalized per-cell values, not measured Noita
-- constants. Specific properties/phase destinations belong to declarations.
return {
    catalog={defaults={
        solid={temperature=20,conductivity=2.5,heat_capacity=0.001},
        powder={temperature=20,conductivity=0.3,heat_capacity=0.001},
        liquid={temperature=20,conductivity=0.6,heat_capacity=0.002},
        gas={temperature=20,conductivity=0.03,heat_capacity=0.0001},
        fire={temperature=850,conductivity=0.12,heat_capacity=0.001,reservoir=true},
    }},
    -- Optional local overrides and explicit rules; normal declarations are
    -- in material_definitions.lua (also an extension point for other mods).
    materials={},
    phase_transitions={},
    contacts={},
    automatic={
        enabled=true,radius_tiles=1,area=0.000001,distance=0.001,
        seconds=1,interval_frames=1,timeout_frames=180,
    },
    in_place_gas_conversion=true,
    cross_class_conversion=true,
}
