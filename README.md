# SpellCraft

Proyecto de hechizos inspirado en World of Warcraft para Noita, con un núcleo experimental de ampliación del motor. EXT-001 añade Hestiagores (ID 8), con modalidades de manifestación y adaptadores de proyectiles.

## Instalación de desarrollo

Con Noita cerrado, copiar la carpeta `spellcraft/` al directorio `mods/` del juego. Desactivar Engine Lab antes de activar SpellCraft; no cargar ambos simultáneamente. Usar una partida nueva para la primera prueba de migración. El parche nativo requiere Windows x86, la compilación de Noita ya documentada y permiso para API inseguras. No modifica Noita.exe en disco.

## Organización

- `spellcraft/core/`: registro y parche nativo.
- `spellcraft/api/`: API de Hestiagores.
- `spellcraft/extensions/hestiagores/`: modalidades, adaptadores y manifiesto virtual.
- `spellcraft/spells/`: cartas experimentales.
- `spellcraft/laboratory/`: cartas de prueba, edición libre y varita inicial.
- `spellcraft/assets/`: recursos propios.
- `tests/`: prueba simulada; ejecutar `texlua tests/auto_adapter_mock.lua spellcraft`.

Se conservan los IDs históricos `ENGINE_LAB_*`, `engine_lab.fuse`, `engine_lab.drop`, las banderas de partida y los marcadores nativos para evitar cambios de contrato durante la migración. No se garantiza compatibilidad de partidas anteriores al renombrar el mod. El laboratorio permanece activo en esta versión de desarrollo.

Consultar [ENGINE_EXTENSIONS.md](ENGINE_EXTENSIONS.md) para el registro técnico y las limitaciones conocidas.
