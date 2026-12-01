-- Azerite prototype boundary conditions, immutable during a world session.
-- Effective cell mass normalizes sensible and latent energy, not native volume.
-- Both settings affect thermal profile signatures. Change only with Noita
-- closed and use a new world; no automatic migration of saved heat is assumed.
return {
    reference_pressure_pa=101325,
    reference_cell_mass_kg=1e-6,
}
