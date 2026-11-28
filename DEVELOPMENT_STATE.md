# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-28. Rama única: main.

## Tarea activa

EXT-002 y Arcángel (Archangel): implementación completada y funcionamiento confirmado manualmente por el autor el 2026-11-28. Próxima tarea: esperar instrucciones explícitas del autor.

## Decisiones confirmadas

- El autor autoriza una extensión nativa propia y reutilizable de EXT-002; NoitaPatcher es solo referencia técnica.

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese impacto, hasta el HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % provisionales.
- Trabajar exclusivamente en el mod principal y main. El autor prueba manualmente jugando. No añadir automatizaciones de prueba, sondas, diagnósticos, scripts de test ni modificaciones de laboratorio sin petición explícita.

## Estado del código

- EXT-001: categorías nativas/Hestiagores; no repetir ingeniería inversa anterior. Pluma angelical y Apoteosis incorporadas al catálogo natural.
- EXT-002: proveedor nativo propio en spellcraft/extensions/damage/native.lua, conectado a la API normalizada mediante cola ordenada. Se verificó estáticamente el ejecutable aportado (SHA-256 registrado). Funcionamiento de la integración con Arcángel confirmado por el autor jugando en Noita.
- Arcángel: lógica, controlador, aura e iconos existentes; conectado en init.lua y registrado mediante append condicional al catálogo nativo cuando EXT-002 se instala. Sin entrega inicial.
- Se retiró la infraestructura de pruebas añadida específicamente para EXT-002 y Arcángel, incluidos los hooks automáticos en init.lua. Se restauraron init.lua y el test previo de inicio a sus versiones anteriores a 020c2fe. Las pruebas y el laboratorio de funcionalidades anteriores se conservan.

## Validación y límites

- El autor confirma «comprobe y funciona» respecto de la implementación cfbbfd8. Confirmación funcional general; no se comunicaron resultados individuales ni cobertura exhaustiva. No queda otra tarea autorizada.
- Limitaciones vigentes: entrega al final de la actualización; máscara sagrada combinada no desglosable se descarta, aunque la ruta de daño por tipos estudiada separa los impactos. No se aplica un límite adicional de overkill a la resta nativa. Ver docs/DAMAGE_API.md.

## Referencias

- AGENTS.md: instrucciones permanentes.
- ENGINE_EXTENSIONS.md: historial técnico.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- CATALOGO.md: contenidos disponibles.
