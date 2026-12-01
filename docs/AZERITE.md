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

Registro mediante ModMaterialsFileAdd en init.lua, después del material de checkpoint y antes de inicializar EXT-003; cinco CellData independientes en materials/azerite/materials.xml, sin herencia de reacciones ni reglas nuevas. El tag propio agrupa identidad; los tags de clase se limitan a los necesarios para representación. Las reacciones genéricas del motor u otros mods siguen siendo posibles; no se garantiza inmunidad a ellos. La etapa 001 usaba colores temporales y no calibraba parámetros físicos; las aproximaciones nativas se incorporan en 002. La pólvora no arde hasta su reacción especial. Los IDs son nombres estables, no números persistentes. Se exponen en el modo creativo nativo si este está disponible, sin añadir laboratorio, obtención natural ni entrega inicial.

Contrato de datos: `local az=dofile("mods/spellcraft/materials/azerite/definition.lua")`; `az.describe(nombre)` devuelve una copia plana con datos comunes y particulares, o nil si no pertenece a Azerita; `az.list()` devuelve las cinco descripciones en orden estable. `az.register()` registra el XML una vez desde init.lua. Las referencias SI por kg, m³ y K son datos, no parámetros de celdas; no hay estado energético mutable por píxel ni cálculos propios.

EXT-003 V44: catálogo universal material_catalog.lua, configuración por clase y punto de extensión material_definitions.lua mediante ModLuaFileAppend y SpellCraftRegisterThermalMaterial. Ver docs/THERMODYNAMICS_API.md, secciones catálogo V29 y plasma V39. Se preserva el proveedor y sus guardas. Por ahora no se declaran perfiles térmicos específicos ni transiciones: el catálogo podrá enumerar los portadores y aplicar sus defaults de clase; el plasma será reconocido como líquido por EXT-003 hasta su declaración explícita en la etapa 004. No se convierte calor específico J/(kg K) a J/K por celda sin acordar masa efectiva. No se cambian detours, offsets ni políticas de guardado. La incorporación de materiales puede cambiar IDs numéricos de mods cargados después; no se garantiza compatibilidad de guardados preexistentes sin prueba manual.

## Etapa 002 — propiedades físicas y visuales

Se mantienen IDs, portadores y colores wang. Las cinco texturas RGBA originales de 32×32 se generan por patrones de píxel diferenciados (facetas/vetas, corrientes, gas difuso, filamentos plasmáticos, granos) y se distribuyen en materials/azerite/textures/. Los canales alfa distinguen transparencia; gfx_glow y gfx_glow_color aplican emisión nativa global por material. No se mide espectro ni radiancia física. La luminosidad no se apaga aún por agotamiento, y las corrientes/filamentos son patrones visuales muestreados por el motor, no una simulación óptica ni un shader animado. Se registran claves de interfaz en common.csv por el mismo punto de inicialización, con texto español para todos los idiomas como fallback; no se modifica init.lua.

| Forma | Densidad nativa | Flujo nativo | Brillo | Conductividad |
| --- | ---: | ---: | ---: | ---: |
| Sólido | 16,8 | estático | 105 | 0 |
| Líquido | 15,6 | 0,65 | 95 | 0 |
| Gas | 1 | transporte gaseoso | 55 | 0 |
| Plasma | 7,2 | 0,35 | 220 | 1 |
| Polvo | 10,08 | 1 | 90 | 0 |

Se usa agua vanilla density=4 como referencia relativa para densidad (4 × kg/m³ / 1000); polvo usa densidad aparente y gas usa mínimo práctico 1, no el valor SI. No representa masa física calibrada. HP 600000, durability 14, crackability 1 para sólido: resistencia extrema, no inmunidad absoluta ni escala Mohs real. Se mantiene Box2D estático, fricción 0,8, restitución 0,02. Liquid_flow_speed, liquid_viscosity (8 líquido, 25 plasma) y gravedad son parámetros de ajuste experimental, no Pa·s; su respuesta necesita validación en Noita. Gas sin caducidad explícita, sin pretender resolver conservación/dispersión molecular. Plasma fluido más lento, conductor nativo booleano; no se simula ionización, calor ni daño por temperatura todavía. No se utiliza always_ignites_damagemodel ni se heredan reacciones de lava para evitar daño o transformaciones desligados de EXT-003. Todos los materiales quedan sin combustión nativa en esta etapa: la deflagración granular corresponde a 007. Inmiscibilidad, capilaridad, tensión superficial, abrasión, fragmentación, densidad/viscosidad dependientes de temperatura y presión requieren etapas posteriores; no se afirma que estén implementadas. No se cambia EXT-003 ni se crean hooks.

Referencias: [CellData y Graphics](https://noita.wiki.gg/wiki/Modding:Making_a_custom_material), [materiales de referencia](https://github.com/WUOTE/noita-builds-data/blob/main/Builds-data-contents/2432204065973118473/materials.xml). Los atributos son documentados/observados; su balance y comportamiento exacto no se han validado en el build del autor. No se modifica el ejecutable. Revisión estática de los IDs, rangos documentados, referencias PNG y claves de traducción; no se ejecutó Noita. Para revertir 002, restaurar los archivos de etapa 001 del commit 343d6f5, conservar IDs y cerrar el juego antes de actualizar.

## Etapas siguientes (no ejecutadas)

003 transiciones controladas reutilizando contratos disponibles, sin segundo sistema térmico; 004 perfiles e integración EXT-003 (capacidad por celda, presión cuando exista, latentes y umbrales); 005 física extendida; 006 energía primordial; 007 reacciones especiales; 008 biología; 009 magia; 010 validación integral. Mantener reglas irreversibles: sólido/polvo→líquido 6000 °C, líquido→gas 9000 °C, gas→líquido por condensación, gas→plasma referencia 30000 °C, plasma→sólido referencia provisional 6000 °C; sublimación y contacto de recristalización pendientes. No habilitar inversas no autorizadas. La pulverización es mecánica, no cambio de fase.

## Método y verificación

El patrón de registro ya se utiliza en mechanics/checkpoint/materials.xml; la distinción CellData, cell_type y liquid_sand está documentada en https://noita.wiki.gg/wiki/Modding:Making_a_custom_material. El soporte de identidad plasmática está documentado internamente en THERMODYNAMICS_API.md. No se requiere nuevo análisis de ejecutable ni firma PE. Revisión estática de nombres, portadores, orden de registro y alcance; sin ejecución en Noita. Validación manual del autor pendiente. Para revertir, retirar la llamada en init.lua y el directorio materials/azerite antes de iniciar una partida nueva; no retirar IDs de partidas que los contengan sin migración. Próximo paso: etapa 003 cuando el autor lo indique; validación manual de 001/002 pendiente.
