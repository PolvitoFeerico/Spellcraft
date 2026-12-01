# Azerita — desarrollo por etapas

## Alcance de la etapa 001: fundamentos

Autorizada por el autor en el chat de Azerita. Cinco formas de una identidad elemental (Az, número atómico mágico 80): sólido cristalino, líquido, gas, plasma y polvo cristalino (forma granular del sólido, no quinta fase). Fuente de diseño: las cinco fichas técnicas aportadas por el autor (Azerita solida(3).md, Azerita liquida.md, Azerita gaseosa.md, Azerita plasmatica.md y Azerita pulverizada.md). No se alteran sus valores. El módulo conserva los datos de referencia necesarios para esta etapa, no sustituye las fichas completas.

| ID nativo | Fase semántica | Transporte nativo |
| --- | --- | --- |
| spellcraft_azerite_solid | solid | solid / Box2D estático |
| spellcraft_azerite_liquid | liquid | liquid |
| spellcraft_azerite_gas | gas | gas |
| spellcraft_azerite_plasma | plasma | liquid |
| spellcraft_azerite_powder | solid (granular) | powder / liquid_sand |

Registro mediante ModMaterialsFileAdd en init.lua, después del material de checkpoint y antes de inicializar EXT-003; cinco CellData independientes en materials/azerite/materials.xml, sin herencia de reacciones ni reglas nuevas. El tag propio agrupa identidad; los tags de clase se limitan a los necesarios para representación. Las reacciones genéricas del motor u otros mods siguen siendo posibles; no se garantiza inmunidad a ellos. Los colores son temporales. No se calibra densidad, dureza, viscosidad, electricidad, luminosidad ni reacción al fuego todavía. La pólvora no arde en esta etapa. Los IDs son nombres estables, no números persistentes. Se exponen en el modo creativo nativo si este está disponible, sin añadir laboratorio, obtención natural ni entrega inicial.

Contrato de datos: `local az=dofile("mods/spellcraft/materials/azerite/definition.lua")`; `az.describe(nombre)` devuelve una copia plana con datos comunes y particulares, o nil si no pertenece a Azerita; `az.list()` devuelve las cinco descripciones en orden estable. `az.register()` registra el XML una vez desde init.lua. Las referencias SI por kg, m³ y K son datos, no parámetros de celdas; no hay estado energético mutable por píxel ni cálculos propios.

EXT-003 V44: catálogo universal material_catalog.lua, configuración por clase y punto de extensión material_definitions.lua mediante ModLuaFileAppend y SpellCraftRegisterThermalMaterial. Ver docs/THERMODYNAMICS_API.md, secciones catálogo V29 y plasma V39. Se preserva el proveedor y sus guardas. Por ahora no se declaran perfiles térmicos específicos ni transiciones: el catálogo podrá enumerar los portadores y aplicar sus defaults de clase; el plasma será reconocido como líquido por EXT-003 hasta su declaración explícita en la etapa 004. No se convierte calor específico J/(kg K) a J/K por celda sin acordar masa efectiva. No se cambian detours, offsets ni políticas de guardado. La incorporación de materiales puede cambiar IDs numéricos de mods cargados después; no se garantiza compatibilidad de guardados preexistentes sin prueba manual.

## Etapas siguientes (no ejecutadas)

002 propiedades físicas y visuales de las cinco formas; 003 transiciones controladas reutilizando contratos disponibles, sin segundo sistema térmico; 004 perfiles e integración EXT-003 (capacidad por celda, presión cuando exista, latentes y umbrales); 005 física extendida; 006 energía primordial; 007 reacciones especiales; 008 biología; 009 magia; 010 validación integral. Mantener reglas irreversibles: sólido/polvo→líquido 6000 °C, líquido→gas 9000 °C, gas→líquido por condensación, gas→plasma referencia 30000 °C, plasma→sólido referencia provisional 6000 °C; sublimación y contacto de recristalización pendientes. No habilitar inversas no autorizadas. La pulverización es mecánica, no cambio de fase.

## Método y verificación

El patrón de registro ya se utiliza en mechanics/checkpoint/materials.xml; la distinción CellData, cell_type y liquid_sand está documentada en https://noita.wiki.gg/wiki/Modding:Making_a_custom_material. El soporte de identidad plasmática está documentado internamente en THERMODYNAMICS_API.md. No se requiere nuevo análisis de ejecutable ni firma PE. Revisión estática de nombres, portadores, orden de registro y alcance; sin ejecución en Noita. Validación manual del autor pendiente. Para revertir, retirar la llamada en init.lua y el directorio materials/azerite antes de iniciar una partida nueva; no retirar IDs de partidas que los contengan sin migración. Próximo paso: etapa 002, tras validación del registro.
