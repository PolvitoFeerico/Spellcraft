# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-28. Rama única de trabajo: main.
Último avance: prueba temporal de EXT-002 incorporada al laboratorio del mod principal.

## Tarea activa

Arcángel (Archangel), perk pasivo. Continuar con su implementación sin repetir los trabajos anteriores.

## Decisiones confirmadas

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese segundo impacto, limitado al HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada, translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % son propuestas visuales pendientes de ajuste.
- Reutilizar EXT-002, independiente de listas de hechizos y sin dependencias externas nuevas. No activar Arcángel hasta disponer de una conexión de daño fiable.
- Trabajar únicamente en main y conservar las mecánicas existentes. Pruebas dentro del mod principal, sin instalaciones alternativas ni manipulación de guardados.

## Estado comprobable en el repositorio

- EXT-001: categorías nativas/Hestiagores ya desarrolladas; no repetir su ingeniería inversa. Pluma angelical y Apoteosis ya incorporadas al catálogo natural; aparición aleatoria real pendiente según su documentación.
- EXT-002: contrato v1, normalización, secuencias ordenadas y deduplicación; módulo `spellcraft/api/damage.lua`, documentación `docs/DAMAGE_API.md`, sonda aislada `tests/manual_damage_probe/`. El consumidor no se carga en producción; el diagnóstico temporal se ejecuta desde el laboratorio del mod principal.
- Arcángel: reglas puras de carga/consumo y límite de curación en `spellcraft/perks/archangel/state.lua`. Controlador aislado en `spellcraft/perks/archangel/controller.lua` y `controller.xml`, con carga en VariableStorageComponent y adaptación de HP. Pruebas en `tests/archangel_mock.lua` y `tests/archangel_controller_mock.lua`. Aura e iconos originales implementados en la misma carpeta: visual.lua, aura_tick.lua, aura.png, perk_ui.png y perk_world.png. Sin proveedor conectado ni registro en perk_list.lua.

## Verificación

- EXT-002 etapa 1 (9ee707d): 4 grupos de API y 1 de diagnóstico simulados registrados como PASS; sintaxis Lua/XML comprobada según el registro histórico. No prueba en motor real.
- Verificación anterior (28aa558): 15/15 grupos PASS registrados con texlua: 5 lógica de Arcángel, 4 API, 1 sonda y 5 controlador. Los siete Lua originales coinciden por hash con los blobs de main; los nuevos Lua pasan texluac -p y XML bien formado. Simulación de recarga Lua y conservación de estado en entidad, no guardado/carga real en Noita.
- Verificación actual: `texlua tests/archangel_visual_mock.lua spellcraft` (3/3 PASS); sintaxis de los dos Lua nuevos y prueba con texluac -p; XML bien formado; PNG de 40x48 y dos de 16x16. No se volvieron a ejecutar los 15 grupos anteriores. La posición (20,29), tamaño y legibilidad son provisionales.
- Noita real: diagnóstico EXT-002 y funcionamiento de Arcángel pendientes. No confundir los casos simulados de daño con detección nativa confirmada.

- Diagnóstico integrado: código adaptado de la sonda existente, revisión estática pendiente de ejecución Lua y Noita; no hay resultados reales nuevos.

## Bloqueo técnico (solo integración final)

El proveedor de daño nativo de EXT-002 no está en el árbol publicado: falta confirmar tipo y porción sagrada efectiva de cada impacto. La API estándar no garantiza esa información. La ingeniería inversa anterior no debe repetirse; comprobar primero los resultados disponibles y ejecutar la sonda existente. No solicitar el ejecutable para implementar componentes independientes. Si más adelante resulta indispensable verificar una firma/ABI, justificarlo con evidencia antes de pedir insumos. No inventar un proveedor ni asumir que existe.

## Próximos pasos, en orden

- [ ] Actualizar SpellCraft y entrar al juego. La prueba temporal muestra S (sagrado), P (proyectil), R (resistencia), B (bloqueo), D (doble), N (sin dueño), con daño/atribución/tipo de GetDamageDetails. Recoger captura de los mensajes; no solicitar guardados. Resolver proveedor con los resultados y retirar hook temporal.
- [ ] Integrar proveedor, registrar perk y verificar funcionamiento y regresiones en el juego.
- [ ] Actualizar catálogo y documentación de disponibilidad cuando corresponda.

## Documentos de referencia

- AGENTS.md: reglas permanentes.
- ENGINE_EXTENSIONS.md: historial técnico y evidencia de extensiones.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- docs/HESTIAGORES_API.md: contrato de Hestiagores.
- CATALOGO.md: contenido disponible al jugador, no tareas pendientes.
