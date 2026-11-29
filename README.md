# SpellCraft

Proyecto de hechizos inspirado en World of Warcraft para Noita, con un núcleo de ampliación del motor. EXT-002 incorpora un proveedor experimental propio de eventos de daño para Arcángel. EXT-001 añade Hestiagores (ID 8), con modalidades de manifestación, adaptadores de proyectiles y activación diferida (API v4). La primera carta propia es Pluma angelical y el primer perk propio es Apoteosis.

[Consultar el catálogo de hechizos y perks](CATALOGO.md).

## Instalación de desarrollo

Con Noita cerrado, copiar la carpeta `spellcraft/` al directorio `mods/` del juego. Desactivar Engine Lab antes de activar SpellCraft; no cargar ambos simultáneamente. Usar una partida nueva para la primera prueba de migración. El parche nativo requiere Windows x86, la compilación de Noita ya documentada y permiso para API inseguras. No modifica Noita.exe en disco.

## Organización

- `spellcraft/core/`: registro y parche nativo.
- `spellcraft/api/`: API de Hestiagores y eventos de daño.
- `spellcraft/extensions/hestiagores/`: modalidades, adaptadores y manifiesto virtual.
- `spellcraft/spells/`: catálogo de producción, con Pluma angelical.
- `spellcraft/perks/`: catálogo aditivo de perks, Apoteosis y Arcángel.
- `spellcraft/laboratory/`: edición libre y varita inicial For Azeroth (un proyectil aleatorio, sin mezcla de cartas).
- `spellcraft/assets/`: recursos propios.
- `tests/`: pruebas simuladas e integración Lua; las cartas experimentales y sus adaptadores viven exclusivamente en `tests/fixtures/hestiagores/`.

Los IDs históricos de las cartas y modalidades experimentales solo se cargan en las pruebas. Iniciar una partida nueva al actualizar desde la versión que contenía esas cartas. La carpeta instalable `spellcraft/` no requiere `tests/`. El laboratorio permanece activo en esta versión de desarrollo. La categoría nativa ID 8 incluye Pluma angelical, sin entrega inicial. Se declara en el catálogo aleatorio con niveles 1–5, pesos 0.6/0.6/0.8/0.6/0.6 y precio base 140; balance provisional. El maná permanece en 0. La aparición efectiva en las distintas fuentes nativas aún requiere confirmación en Noita.

Apoteosis se incorpora al catálogo nativo de perks sin entrega inicial. No acumulable; se activa automáticamente al 30 % de salud o menos, dura 20 s y requiere 60 s completos de reutilización tras finalizar. Inmunidad sin atravesar obstáculos, coste de maná −70 %, tiempos positivos de lanzamiento y recarga reducidos a un tercio, intento de reinicio de recarga al activar, +10 % de daño sagrado y curación nativa de proyectiles y áreas compatibles lanzados durante el efecto, transformación etérea animada. La regeneración mediante estados y curaciones directas por scripts no están cubiertas. La aparición aleatoria efectiva en el motor queda por verificar.

Arcángel se registra en el catálogo natural si EXT-002 se instala en la compilación compatible. El autor confirmó su funcionamiento general en Noita el 2026-11-28; se mantienen los límites técnicos documentados. Consultar [la API de daño](docs/DAMAGE_API.md) y [la API de Hestiagores v4](docs/HESTIAGORES_API.md) para desarrollar modalidades, y [ENGINE_EXTENSIONS.md](ENGINE_EXTENSIONS.md) para el registro técnico y las limitaciones conocidas.

## Muerte y reaparición

Primera etapa implementada: reaparición en el mismo mundo sin reiniciar la partida, mediante una muerte lógica con eliminación diferida de la entidad jugador. Funcionamiento general confirmado manualmente por el autor el 2026-11-28. Etapa 2 revisada tras el fallo de la activación automática: estatuas físicas junto al corazón de las Montañas Sagradas, activables con la tecla de interacción (E por defecto), cinco vidas y HUD de vidas. La quinta muerte retorna al inicio y desactiva el checkpoint; sin checkpoint, el inicio es ilimitado. Funcionamiento general de las estatuas y del HUD de corazones consumibles e infinito confirmado por el autor; etapa 2 completada. La recuperación de vida máxima sigue provisional. Etapa 3 implementada: estado espiritual, vuelo libre, recuperación del cadáver con E, guía direccional y filtro etéreo; funcionamiento general confirmado por el autor tras la corrección de ControlsComponent. Etapa 3 completada. Etapa 4: código del modal Derrotado, informe de impacto letal y botones Rendición/Resurrección implementado. Rendición finaliza la partida y utiliza el menú nativo para comenzar otra; Resurrección continúa como alma. Los recursos PNG originales y máscaras se prepararon en un ZIP aparte; black.png y flame.png están publicados en Git, los cinco PNG restantes no; se requiere incorporarlos a spellcraft/mechanics/death_screen/assets/ para el aspecto completo. El autor confirmó el funcionamiento general de la etapa 4 tras la entrega del ZIP; las cuatro etapas funcionales quedan completadas. La publicación de cinco recursos gráficos en Git sigue pendiente. Consultar [plan y límites de reaparición](docs/RESPAWN.md).
