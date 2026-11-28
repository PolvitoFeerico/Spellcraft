# SpellCraft

Proyecto de hechizos inspirado en World of Warcraft para Noita, con un núcleo de ampliación del motor. EXT-001 añade Hestiagores (ID 8), con modalidades de manifestación y adaptadores de proyectiles.

## Instalación de desarrollo

Con Noita cerrado, copiar la carpeta `spellcraft/` al directorio `mods/` del juego. Desactivar Engine Lab antes de activar SpellCraft; no cargar ambos simultáneamente. Usar una partida nueva para la primera prueba de migración. El parche nativo requiere Windows x86, la compilación de Noita ya documentada y permiso para API inseguras. No modifica Noita.exe en disco.

## Organización

- `spellcraft/core/`: registro y parche nativo.
- `spellcraft/api/`: API de Hestiagores.
- `spellcraft/extensions/hestiagores/`: modalidades, adaptadores y manifiesto virtual.
- `spellcraft/spells/`: catálogo de producción, inicialmente vacío de cartas propias.
- `spellcraft/laboratory/`: edición libre y varita inicial aleatoria.
- `spellcraft/assets/`: recursos propios.
- `tests/`: pruebas simuladas e integración Lua; las cartas experimentales y sus adaptadores viven exclusivamente en `tests/fixtures/hestiagores/`.

Los IDs históricos de las cartas y modalidades experimentales solo se cargan en las pruebas. Iniciar una partida nueva al actualizar desde la versión que contenía esas cartas. La carpeta instalable `spellcraft/` no requiere `tests/`. El laboratorio permanece activo en esta versión de desarrollo. La categoría nativa ID 8 se conserva aunque no haya cartas propias disponibles.

Consultar [la API de Hestiagores v3](docs/HESTIAGORES_API.md) para desarrollar modalidades, y [ENGINE_EXTENSIONS.md](ENGINE_EXTENSIONS.md) para el registro técnico y las limitaciones conocidas.
