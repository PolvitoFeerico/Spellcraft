# Mecánica de muerte y reaparición

## Etapas definidas por el autor — 2026-11-28

1. Implementar la reaparición funcional en el mismo mundo tras morir.
2. Decidir si la reaparición utilizará checkpoints o siempre la zona inicial.
3. Según la decisión anterior, considerar la recuperación del propio cadáver u otra mecánica complementaria. No se ha aprobado ninguna de estas variantes todavía.
4. Crear una interfaz de muerte que se pueda cerrar, que explique quién mató al jugador y cómo (entidad, tipo de daño y/o hechizo cuando se pueda identificar), y una pantalla de muerte original de estilo soulslike. Diseñar su estética y comportamiento al llegar a esta etapa.

## Etapa 1 — implementación

Se emplea el campo nativo `DamageModelComponent.wait_for_kill_flag_on_death` para diferir la eliminación definitiva de la entidad jugador. El campo está documentado en la API de Noita y existe un precedente público de reaparición con ese mecanismo. No se copia código de terceros ni se modifica el ejecutable.

El ejecutable aportado por el autor (SHA-256 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD) confirma estáticamente que la ruta normal de daño en TakeDamage_Impl compara el HP con cero en RVA 0x6BB47E y salta sobre el tratamiento letal si es positivo. El módulo comprueba HP <= 0, después del procesamiento del daño, sin impedir que el impacto reduzca el HP a cero. No toma el indicador fatal del callback como criterio, porque puede preceder a protecciones nativas.

`spellcraft/mechanics/respawn.lua` prepara el campo de espera en el jugador normal y comprueba su vida en los callbacks de actualización, incluyendo la aparición. Si la vida llega a cero o menos, traslada la misma entidad a un destino y restaura su HP. Se conserva el mundo actual, no se crea una nueva entidad ni se reinicia la partida. Se conserva implícitamente el inventario y el progreso ligados a esa entidad; no se implementan reglas de pérdida ni recompensas. Se pone a cero la velocidad del personaje al trasladarlo, sin modificar otros estados. Los callbacks se encadenan con los ya existentes, incluido EXT-002 y el laboratorio anterior.

**Valores provisionales exclusivamente para hacer funcionar la etapa 1:** coordenadas de inicio definidas por las Magic Numbers nativas DESIGN_PLAYER_START_POS_X/Y y recuperación hasta la vida máxima. No representan una decisión definitiva de checkpoints, destino, salud de reaparición ni penalizaciones. No se crean checkpoints, cadáveres ni interfaces. No se regeneran cargas de hechizos, no se limpia el terreno y no se otorga invulnerabilidad.

**Límites:** es una muerte lógica con HP letal y reaparición de la misma entidad antes de su eliminación, no una muerte nativa irreversible con ragdoll y recreación del jugador. Se excluyen las formas polimórficas, los kills explícitos y el final completado; no se garantiza cobertura de otras rutas de eliminación directa. Un destino provisional puede estar modificado o resultar peligroso. El mod no elimina efectos persistentes; podrían volver a causar daño después del traslado. No se confirma guardado/carga, interacción con mods ajenos ni cobertura exhaustiva de casos en el motor real. No se añade infraestructura de pruebas.

Fuentes: [DamageModelComponent](https://noita.wiki.gg/wiki/DamageModelComponent); [precedente público de espera de muerte y reaparición](https://steamcommunity.com/app/881100/discussions/3/1749023254245163127/). Análisis estático propio del ejecutable aportado: RVA 0x6BB479–0x6BB482.

## Validación de la etapa 1 — 2026-11-28

El autor confirma «funciona, podemos continuar» respecto de la implementación publicada en cfedf6c7677548385aedf09913df3d02134d0bf2. Se cierra la etapa 1 con confirmación funcional general en el juego; se conservan los límites técnicos y no se atribuyen resultados individuales no comunicados. No se modifica el código.

## Etapa 2 — decisión pendiente

El autor decidirá entre reaparición en la zona inicial o checkpoints. Hasta entonces se conserva el destino provisional de la etapa 1. La recuperación del cadáver y la interfaz se mantienen para las etapas 3 y 4, respectivamente.
