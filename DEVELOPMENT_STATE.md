# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-28. Rama única: main.

## Tarea activa

Mecánica de muerte y reaparición, etapa 1 completada y funcionamiento confirmado manualmente por el autor el 2026-11-28. Etapa 2: checkpoints de cinco vidas en Montañas Sagradas implementados; pendiente de confirmación manual del autor. EXT-002 y Arcángel: etapa anterior completada y funcionamiento confirmado el 2026-11-28.

## Plan de reaparición confirmado por el autor

1. Hacer funcional la reaparición en el mismo mundo.
2. Checkpoints automáticos en Montañas Sagradas, cinco vidas; quinta muerte devuelve a la zona inicial y desactiva el checkpoint. Inicio sin límite.
3. Según la decisión anterior, decidir recuperación del cadáver u otra mecánica complementaria.
4. Interfaz cerrable con entidad causante, tipo de daño/hechizo y pantalla de muerte original estilo soulslike; diseñar al llegar a esa etapa.

Etapa 1 confirmada. Etapa 2 implementada, sin validación todavía. Las etapas 3 y 4 siguen pendientes. La recuperación de HP máximo continúa provisional.

## Decisiones confirmadas

- El autor autoriza una extensión nativa propia y reutilizable de EXT-002; NoitaPatcher es solo referencia técnica.

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese impacto, hasta el HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % provisionales.
- Trabajar exclusivamente en el mod principal y main. El autor prueba manualmente jugando. No añadir automatizaciones de prueba, sondas, diagnósticos, scripts de test ni modificaciones de laboratorio sin petición explícita.

## Estado del código

- Reaparición etapa 2: spellcraft/mechanics/checkpoint.lua detecta el bioma de Montaña Sagrada, identifica regiones contiguas y guarda un checkpoint activo con cinco vidas mediante GlobalsSetValue. Primera a cuarta muerte retornan a la montaña; quinta retorna al inicio y limpia el checkpoint. Entrar a otra montaña concede cinco vidas; la misma activa no se recarga. Puede reactivarse al volver tras agotar las vidas. Posición de activación guardada; no se restaura terreno ni contenido. Ver docs/RESPAWN.md.

- Reaparición etapa 1: módulo spellcraft/mechanics/respawn.lua y callbacks encadenados en init.lua. Espera nativa de eliminación, HP <= 0, traslado de la misma entidad en el mundo actual, restauración de HP; sin cadáver, interfaz ni reglas de pérdida de inventario. Ver docs/RESPAWN.md. Funcionamiento general confirmado por el autor.

- EXT-001: categorías nativas/Hestiagores; no repetir ingeniería inversa anterior. Pluma angelical y Apoteosis incorporadas al catálogo natural.
- EXT-002: proveedor nativo propio en spellcraft/extensions/damage/native.lua, conectado a la API normalizada mediante cola ordenada. Se verificó estáticamente el ejecutable aportado (SHA-256 registrado). Funcionamiento de la integración con Arcángel confirmado por el autor jugando en Noita.
- Arcángel: lógica, controlador, aura e iconos existentes; conectado en init.lua y registrado mediante append condicional al catálogo nativo cuando EXT-002 se instala. Sin entrega inicial.
- Se retiró la infraestructura de pruebas añadida específicamente para EXT-002 y Arcángel, incluidos los hooks automáticos en init.lua. Se restauraron init.lua y el test previo de inicio a sus versiones anteriores a 020c2fe. Las pruebas y el laboratorio de funcionalidades anteriores se conservan.

## Validación y límites

- Reaparición etapa 1: el autor confirma «funciona, podemos continuar» sobre el commit cfedf6c; confirmación funcional general, sin cobertura exhaustiva comunicada. Se conservan los límites de docs/RESPAWN.md.

- El autor confirma «comprobe y funciona» respecto de la implementación cfbbfd8. Confirmación funcional general; no se comunicaron resultados individuales ni cobertura exhaustiva. Esta confirmación corresponde a la etapa anterior, no a la reaparición.
- Limitaciones vigentes: entrega al final de la actualización; máscara sagrada combinada no desglosable se descarta, aunque la ruta de daño por tipos estudiada separa los impactos. No se aplica un límite adicional de overkill a la resta nativa. Ver docs/DAMAGE_API.md.

## Próximo paso

- Etapa 2: confirmación manual del autor jugando. Después, decidir la etapa 3 según sus instrucciones. No añadir interfaz, cadáver ni otras reglas por iniciativa propia.

## Referencias

- AGENTS.md: instrucciones permanentes.
- ENGINE_EXTENSIONS.md: historial técnico.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- CATALOGO.md: contenidos disponibles.
- docs/RESPAWN.md: plan, implementación y límites de reaparición.
