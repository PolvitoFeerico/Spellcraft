-- EXT-003: physical profiles, recurring contacts and bounded discovery.
-- Keys in materials are exact Noita material names. Fields: temperature (C),
-- conductivity (W/(m K)), heat_capacity (J/K per cell).
-- contacts: dense array of at most 256 entries. Common: x, y, seconds,
-- interval_frames, timeout_frames (optional). Seconds is physical contact duration.
-- Pair: kind="pair", axis="horizontal" or "vertical", material_a, material_b,
-- area (m^2), distance (m). A is left/top; B is right/bottom.
-- Source: kind="source", material, target (C), conductance (W/K),
-- width and height (optional; 1..64). Native material filter required.
-- Region: kind="region", width, height (1..64, at least two cells), area, distance.
-- Samples material IDs in a region, then submits up to 64 filtered contacts per batch.
-- Samples are not a world snapshot; each contact revalidates materials. Cross-chunk edges skipped.
-- Region processing is incremental, not simultaneous or global.
-- Automatic: enabled=true follows a living non-spirit player; radius_tiles 0 or 1
-- (default 1), area, distance, seconds, interval_frames, timeout_frames (optional).
-- At least one physical material profile is required. No world-wide activation.
-- Automatically selected windows share the existing mailbox and work budgets.
-- Phase rules: immutable native registration at world start; opt-in gas->gas and liquid<->gas conversions.
-- phase_transitions: dense array; from/to are names of configured materials.
-- direction="heating" or "cooling", threshold (C), latent_heat (J per cell, >=0).
-- One outgoing rule per source/direction. Reverse thresholds may differ.
-- Contact kind="energy": x,y,material,heat_j (signed J per application, nonzero),
-- interval_frames, timeout_frames (optional); no seconds required. Conversion is opt-in.
-- Contact kind="phase_retry": x,y,material,interval_frames,timeout_frames (optional).
-- Requires an enabled conversion option; no heat_j or seconds needed. Retries a
-- fully charged liquid/gas phase only; no new heat, no automatic region retries.
-- Configured sources for phase-managed materials require width=height=1 and use a
-- phase-aware reservoir step. Filtered pairs/batches may mix phase and ordinary
-- materials using registered heat capacities; up to eight reductions of Q if a
-- phase boundary would be crossed. Compatible gas->gas conversion is permitted
-- within a pair only when in_place_gas_conversion is enabled. Explicit liquid/gas
-- pairs may also use the deferred cross-class path below.
-- A transition_required result is a proposal only; opt-in conversions revalidate it.
-- in_place_gas_conversion=true permits compatible gas->gas rules, no allocation,
-- both for individual energy/source requests and for joint pair transactions.
-- cross_class_conversion=true enables bounded experimental liquid<->gas conversion
-- and V28 solid static 1x1 -> liquid fusion on explicit compatible phase rules.
-- No unconfigured vanilla material is assigned an invented phase rule.
-- Explicit pairs may complete one positive latent heat transition before a deferred
-- zero-excess replacement; regional batches still do not replace instances.
-- Both options may be enabled together. The world-update phase processes one request.
-- First ordinary gameplay integration: two vanilla physical solids and
-- hot-material reservoirs. Experimental normalized per-cell capacities/latent
-- energies; Noita does not define a real mass/size per pixel. No test content.
-- Automatic reservoir mode scans local 64x64 windows, rechecks the hot
-- material, and applies a one-sided phase-aware source to the neighbor.
return {
    materials={
        ice_glass={temperature=-10,conductivity=2.2,heat_capacity=0.0021},
        water={temperature=20,conductivity=0.6,heat_capacity=0.00418},
        rock_box2d={temperature=20,conductivity=2.5,heat_capacity=0.001},
        lava={temperature=1400,conductivity=1.5,heat_capacity=0.0012},
        fire={temperature=850,conductivity=0.12,heat_capacity=0.001},
    },
    contacts={},
    automatic={
        enabled=true,radius_tiles=1,area=0.000001,distance=0.001,
        seconds=1,interval_frames=1,timeout_frames=180,
        reservoirs={lava=true,fire=true},
        melting={ice_glass=true,rock_box2d=true},
    },
    phase_transitions={
        {from="ice_glass",to="water",direction="heating",threshold=0,latent_heat=0.334},
        {from="rock_box2d",to="lava",direction="heating",threshold=1100,latent_heat=0.4},
    },
    in_place_gas_conversion=false,
    cross_class_conversion=true,
}
