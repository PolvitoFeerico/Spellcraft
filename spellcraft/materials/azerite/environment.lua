-- Azerite prototype boundary condition, fixed at world initialization.
-- NOT a measurement of local pressure or an atmospheric simulation.
-- Changing this value changes the thermal catalogue/persistence signature;
-- close the game and use a new world for a different reference pressure.
return {reference_pressure_pa=101325}
