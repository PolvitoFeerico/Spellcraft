# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-28. Rama única de trabajo: main.
Referencia del último avance de código: 7df910f (lógica aislada de Arcángel). El commit de este protocolo actualiza solo documentación.

## Tarea activa

Arcángel (Archangel), perk pasivo. Continuar con su implementación sin repetir los trabajos anteriores.

## Decisiones confirmadas

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese segundo impacto, limitado al HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada, translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % son propuestas visuales pendientes de ajuste.
- Reutilizar EXT-002, independiente de listas de hechizos y sin dependencias externas nuevas. No activar Arcángel hasta disponer de una conexión de daño fiable.
- Trabajar únicamente en main y conservar las mecánicas existentes.

## Estado comprobable en el repositorio

- EXT-001: categorías nativas/Hestiagores ya desarrolladas; no repetir su ingeniería inversa. Pluma angelical y Apoteosis ya incorporadas al catálogo natural; aparición aleatoria real pendiente según su documentación.
- EXT-002: contrato v1, normalización, secuencias ordenadas y deduplicación; módulo `spellcraft/api/damage.lua`, documentación `docs/DAMAGE_API.md`, sonda aislada `tests/manual_damage_probe/`. No se carga en producción.
- Arcángel: reglas puras de carga/consumo y límite de curación en `spellcraft/perks/archangel/state.lua`. Pruebas escritas en `tests/archangel_mock.lua`. Sin controlador, aura, iconos ni registro en perk_list.lua.

## Verificación

- EXT-002 etapa 1 (9ee707d): 4 grupos de API y 1 de diagnóstico simulados registrados como PASS; sintaxis Lua/XML comprobada según el registro histórico. No prueba en motor real.
- Arcángel (7df910f): 5 grupos de pruebas escritos; ejecución NO verificada. Las afirmaciones anteriores de PASS para estos grupos se corrigen en los documentos técnicos.
- Noita real: diagnóstico EXT-002 y funcionamiento de Arcángel pendientes. No confundir los casos simulados de daño con detección nativa confirmada.

## Bloqueo técnico (solo integración final)

El proveedor de daño nativo de EXT-002 no está en el árbol publicado: falta confirmar tipo y porción sagrada efectiva de cada impacto. La API estándar no garantiza esa información. La ingeniería inversa anterior no debe repetirse; comprobar primero los resultados disponibles y ejecutar la sonda existente. No solicitar el ejecutable para implementar componentes independientes. Si más adelante resulta indispensable verificar una firma/ABI, justificarlo con evidencia antes de pedir insumos. No inventar un proveedor ni asumir que existe.

## Próximos pasos, en orden

- [ ] Ejecutar `texlua tests/archangel_mock.lua spellcraft` y las pruebas de EXT-002; registrar resultados reales.
- [ ] Implementar controlador persistente y adaptación de curación sin activar el perk.
- [ ] Implementar aura pulsante e iconos originales.
- [ ] Validar la sonda de EXT-002 en una partida de prueba de Noita; resolver el proveedor con base en resultados.
- [ ] Integrar proveedor, registrar perk y verificar funcionamiento y regresiones en el juego.
- [ ] Actualizar catálogo y documentación de disponibilidad cuando corresponda.

## Documentos de referencia

- AGENTS.md: reglas permanentes.
- ENGINE_EXTENSIONS.md: historial técnico y evidencia de extensiones.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- docs/HESTIAGORES_API.md: contrato de Hestiagores.
- CATALOGO.md: contenido disponible al jugador, no tareas pendientes.
