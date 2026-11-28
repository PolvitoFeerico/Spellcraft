# Cómo añadir nuevas categorías de hechizos

Guía breve para desarrolladores de SpellCraft.

## 1. Definir la categoría

Cada categoría necesita un identificador numérico único, una constante Lua, un nombre visible, una clave de traducción, un color y una imagen de fondo para las cartas. También debe tener una función mecánica propia.

Ejemplo de referencia: Hestiagores, la novena categoría ya implementada.

```lua
{
    id = 8,
    constant = "ACTION_TYPE_HESTIAGORES",
    label = "Hestiagores",
    color = "#EA7317",
    key = "$inventory_actiontype_hestiagores",
    background = "mods/spellcraft/assets/item_bg_hestiagores.png",
}
```

Noita utiliza los IDs 0 a 7 para sus ocho categorías originales. SpellCraft utiliza el ID 8 para Hestiagores. El ID 9 sería el siguiente candidato, pero todavía no está habilitado.

## 2. Habilitar la categoría en el motor

Actualmente este paso requiere desarrollo del núcleo. No basta con declarar una constante Lua.

En [native_category.lua](spellcraft/core/native_category.lua) existen dos parches nativos independientes: uno para el nombre de la categoría y otro para el fondo gráfico. Ambos están limitados al ID 8. Para admitir más categorías hay que generalizar las tablas de selección, los límites, los datos y los stubs por categoría, así como sus comprobaciones de instalación y reinicio. Conservar las ocho entradas originales y Hestiagores.

El backend actual corresponde a una compilación concreta de Noita para Windows x86 y modifica memoria del proceso, no Noita.exe en disco. No copiar direcciones a otra compilación sin validarlas. La capacidad reservada de las tablas (256 entradas) no equivale a 256 categorías utilizables; el límite de la comparación inmediata actual requiere atención al ampliar el rango.

## 3. Registrar la definición y sus recursos

Una vez habilitado el nuevo ID en el backend:

- En [categories.lua](spellcraft/core/categories.lua), añadir la vinculación admitida en supported, registrar la definición mediante EngineLabCategories.register y exportar su constante Lua. El registro actual rechaza IDs sin vinculación nativa validada.
- Crear el PNG de fondo en spellcraft/assets/. El color declarado es metadato: no genera automáticamente la imagen.
- Generalizar [init.lua](spellcraft/init.lua) para añadir y comprobar las traducciones de todas las categorías, no solo la del ID 8.
- Garantizar que las constantes estén disponibles mediante el append de gun_enums.lua antes de cargar las cartas. Actualmente [export_enum.lua](spellcraft/extensions/hestiagores/export_enum.lua) carga categories.lua.

No reutilizar los IDs ni las claves de categorías existentes.

## 4. Implementar la mecánica y los hechizos

Separar el comportamiento de la nueva categoría de sus cartas. Crear su módulo bajo spellcraft/extensions/ y, si corresponde, una API bajo spellcraft/api/. Registrar las cartas en el catálogo de producción [actions.lua](spellcraft/spells/actions.lua), asignando su nueva constante al campo type y definiendo su comportamiento.

El reconocimiento visual de una categoría no implementa por sí mismo sus reglas de lanzamiento. Hestiagores tiene su propia API de modalidades; no es una API universal para otras categorías. Consultar [HESTIAGORES_API.md](docs/HESTIAGORES_API.md) como ejemplo de arquitectura, no como requisito para todas las categorías.

## 5. Validar

- Comprobar que las nueve categorías existentes conservan sus nombres, fondos y comportamiento.
- Probar una carta de la nueva categoría: nombre, fondo, lanzamiento, costes, interacción con otras cartas y manejo de casos no compatibles.
- Comprobar reinicio del proceso, partida nueva y reanudación.
- Mantener las cartas de prueba separadas del catálogo definitivo y documentar los resultados en ENGINE_EXTENSIONS.md.

## Estado actual

Hestiagores (ID 8) es la única categoría adicional implementada. La generalización del backend nativo y del registro de categorías es la siguiente etapa del proyecto. Los pasos anteriores describen qué debe hacerse para incorporar otra categoría; todavía no existe un procedimiento de registro exclusivamente declarativo para el ID 9 o superiores.

Esta guía es exclusivamente informativa. No modifica el motor ni añade categorías o hechizos.
