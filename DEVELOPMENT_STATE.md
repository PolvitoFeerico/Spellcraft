# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-28. Rama única: main.

## Tarea activa

EXT-002: extensión nativa propia de eventos de daño; Arcángel (Archangel), perk pasivo, será su primer consumidor.

## Decisiones confirmadas

- El autor autoriza una extensión nativa propia y reutilizable de EXT-002; NoitaPatcher es solo referencia técnica.

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese impacto, hasta el HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % provisionales.
- Trabajar exclusivamente en el mod principal y main. El autor prueba manualmente jugando. No añadir automatizaciones de prueba, sondas, diagnósticos, scripts de test ni modificaciones de laboratorio sin petición explícita.

## Estado del código

- EXT-001: categorías nativas/Hestiagores; no repetir ingeniería inversa anterior. Pluma angelical y Apoteosis incorporadas al catálogo natural.
- EXT-002: contrato y normalización de eventos en spellcraft/api/damage.lua; proveedor de daño aún no conectado.
- Arcángel: state.lua, controller.lua, controller.xml, visual.lua, aura_tick.lua, aura.png y ambos iconos implementados. Sin registro en perk_list.lua.
- Se retiró la infraestructura de pruebas añadida específicamente para EXT-002 y Arcángel, incluidos los hooks automáticos en init.lua. Se restauraron init.lua y el test previo de inicio a sus versiones anteriores a 020c2fe. Las pruebas y el laboratorio de funcionalidades anteriores se conservan.

## Pendientes

- Punto candidato identificado en código de referencia: TakeDamage_Impl. El hook externo devuelve máscara de tipos, no importe efectivo por tipo. Ver docs/DAMAGE_API.md para anclaje, ABI candidato y límites.
- Bloqueo: no se dispone de noita.exe de la compilación objetivo ni de desensamblado de la función de daño en el entorno actual. Próximo paso: inspeccionar estáticamente esa función y la ruta de aplicación para verificar ABI, importes efectivos, atribución y orden antes de instalar el proveedor. No repetir EXT-001 ni añadir diagnósticos.
- Integrar y registrar Arcángel según las instrucciones del autor; actualizar CATALOGO.md cuando corresponda.
- El autor comprobará el comportamiento y apariencia jugando normalmente. No se ha validado Arcángel en Noita real.

## Referencias

- AGENTS.md: instrucciones permanentes.
- ENGINE_EXTENSIONS.md: historial técnico.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- CATALOGO.md: contenidos disponibles.
