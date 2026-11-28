# Extensiones del motor de Noita

**Nomenclatura vigente de EXT-001:** Hestiagores (ID 8). Las menciones a Transmutador son antecedentes históricos; consultar la decisión de denominación al final del documento.

Última actualización: 2026-11-27. Estado vigente: identificación nativa textual y gráfica de EXT-001 (Hestiagores, ID 8) implementada en Engine Lab y validada por el autor; arquitectura funcional y API pública pendientes. Las secciones iniciales y entradas cronológicas conservan el estado histórico de cada ensayo; prevalecen las decisiones y resultados posteriores.

## 1. Propósito y alcance

Documento técnico vivo para reproducir las ampliaciones del motor y del sistema de hechizos de Noita. Está dirigido tanto a desarrolladores de otros mods como a agentes de IA que deban continuar el trabajo sin depender del historial de conversaciones.

SpellCraft es un consumidor de estas extensiones, no un requisito para que existan. El desarrollo de hechizos concretos del mod queda separado de la investigación y ampliación del motor. Se pretende ofrecer capacidades reutilizables mediante una interfaz documentada cuando estén verificadas.

No presentar propuestas como funcionalidades disponibles. Antes de modificar código, comprobar la versión del juego, las dependencias y el estado registrado aquí. No alterar partes ajenas al objetivo. No redistribuir ejecutables ni archivos originales del juego como parte de este registro.

## 2. Método de trabajo

1. Extraer los recursos y estudiar la implementación original.
2. Identificar las funciones, estructuras y dependencias entre Lua y C++.
3. Registrar la versión exacta del ejecutable y determinar sus restricciones.
4. Probar cambios mínimos y reversibles en un entorno experimental separado de SpellCraft, con copia de seguridad de las partidas.
5. Verificar el comportamiento, registrar resultados y fallos, y preservar la compatibilidad con las categorías originales.
6. Documentar la implementación efectiva, los requisitos, la instalación, la reversión y la API pública cuando existan.

Para cada ampliación registrar identificador, objetivo, versión compatible, archivos y funciones afectados, procedimiento reproducible, cambios exactos o referencias a commits, pruebas realizadas, resultado, limitaciones y siguiente paso. Conservar los intentos fallidos como evidencia; distinguir lo confirmado, lo propuesto y lo pendiente.

## 3. Extracción de recursos originales — confirmada

Entorno utilizado: Windows, instalación de Steam. Cerrar Noita antes de la extracción. Abrir PowerShell en la carpeta principal de Noita; ajustar la ruta si Steam se instaló en otra ubicación.

```powershell
cd "C:\Program Files (x86)\Steam\steamapps\common\Noita"
.\noita.exe -wizard_unpak
```

La herramienta oficial `tools_modding/data_wak_unpack.bat` invoca el ejecutable con ese argumento. Al ejecutarla desde `tools_modding` en el entorno probado, no encontró `noita.exe`. Ejecutar directamente desde la raíz resolvió el problema. PowerShell requiere el prefijo `.\` para invocar un ejecutable de la carpeta actual.

La extracción se verificó en:

```text
%USERPROFILE%\AppData\LocalLow\Nolla_Games_Noita\data
```

Se observaron, entre otros, los directorios `scripts`, `entities`, `ui_gfx` y `projectiles_gfx`. La instalación también contiene `noita_dev.exe`, cuya utilidad para las pruebas está pendiente de verificar. No se ha modificado el código ni el ejecutable originales.

## 4. Arquitectura del sistema de hechizos — análisis confirmado

Rutas relativas al directorio de recursos extraídos:

| Archivo | Función |
|---|---|
| `scripts/gun/gun_enums.lua` | Enumeración de categorías. |
| `scripts/gun/gun_actions.lua` | Definiciones de hechizos y sus funciones Lua. |
| `scripts/gun/gun.lua` | Procesamiento de cartas, lanzamiento, estado y recarga. |
| `scripts/gun/gunaction_generated.lua` | Inicialización, copia y transferencia de propiedades de acciones entre Lua y C++. |
| `scripts/gun/gun_generated.lua` | Configuración de varitas. |
| `scripts/gun/gunshoteffects_generated.lua` | Transferencia de efectos de disparo, concretamente retroceso. |

### Categorías originales

| ID | Constante |
|---:|---|
| 0 | ACTION_TYPE_PROJECTILE |
| 1 | ACTION_TYPE_STATIC_PROJECTILE |
| 2 | ACTION_TYPE_MODIFIER |
| 3 | ACTION_TYPE_DRAW_MANY |
| 4 | ACTION_TYPE_MATERIAL |
| 5 | ACTION_TYPE_OTHER |
| 6 | ACTION_TYPE_UTILITY |
| 7 | ACTION_TYPE_PASSIVE |

El comentario inicial de `gun_enums.lua` indica que esta enumeración debe mantenerse sincronizada con `GunActionType` de `gun_component.h`. Esto confirma la existencia de una enumeración correspondiente en el código C++ según la documentación interna, no el acceso a dicho código fuente ni sus límites efectivos en el binario.

### Puntos de integración

Referencias de línea de la copia local analizada; pueden variar entre versiones.

- `gun.lua:65-68`: `register_action()` transmite el estado mediante `ConfigGunActionInfo_PassToGame()`.
- `gun.lua:76-106`: `set_current_action()` asigna `action.type` a `c.action_type`.
- `gun.lua:109-120`: `clone_action()` copia la categoría y otras propiedades de la carta.
- `gun.lua:154-165`: `draw_shot()` procesa las acciones, registra el estado y llama a `SetProjectileConfigs()`.
- `gun.lua:202-234`: `play_action()` ejecuta la acción y distingue proyectiles, proyectiles estáticos y materiales para aplicar modificadores adicionales.
- `gun.lua:325-371`: `add_projectile()` y sus variantes con temporizador, impacto o muerte llaman a funciones como `BeginProjectile()` y `EndProjectile()`. La rama de reflexión registra el proyectil sin ejecutarlo.
- `gun.lua:389-431`: `move_hand_to_discarded()` contiene condiciones por categoría y gestiona usos e identificación.
- `gun.lua:449-484`: funciones exportadas hacia C++; `_start_shot()` inicializa el disparo.
- `gunaction_generated.lua:69-137`: `ConfigGunActionInfo_PassToGame()` llama a `RegisterGunAction()`; la categoría es su sexto argumento (línea 76).
- `gunaction_generated.lua:138-205`: `ConfigGunActionInfo_ReadToLua()` recibe el estado desde el motor.
- `gunaction_generated.lua:206-273`: `ConfigGunActionInfo_Copy()` copia las propiedades conocidas, incluida la categoría.
- `gun_actions.lua`: contiene comprobaciones explícitas de categorías en ciertos hechizos que manipulan otras cartas; por ejemplo, la lógica observada de `I_SHOT` y otras acciones que recorren el mazo. No se ha completado una auditoría de todas estas comprobaciones.

La función Lua que llama a `RegisterGunAction()` no restringe explícitamente `action_type` al intervalo 0–7. La aceptación, rechazo, conversión o posible fallo del valor 8 dentro de C++ sigue sin comprobarse.

## 5. EXT-001 — Novena categoría: transmutador

Estado: propuesta; sin código ni pruebas de funcionamiento.

Objetivo: una categoría independiente que transforme exclusivamente la modalidad de manifestación de un hechizo proyectil, sin alterar sus propiedades intrínsecas. Se busca el reconocimiento nativo por el juego y no simplemente una etiqueta que oculte una categoría existente.

Identificador provisional:

```lua
ACTION_TYPE_TRANSMUTER = 8
```

Reglas de diseño:

- Preservar daño, tipos de daño, efectos y demás propiedades originales que no sean inherentes a la modalidad de manifestación.
- Cambiar únicamente la manera en que se manifiesta o se entrega el hechizo. Ejemplo: convertir una bola de fuego en una trampa rúnica con las propiedades del hechizo original.
- Mantener la compatibilidad con los modificadores convencionales.
- Permitir como máximo un transmutador efectivo por hechizo. Si coinciden varios, debe prevalecer el de mayor prioridad, sin provocar acumulación de modalidades ni errores. El criterio exacto de prioridad y el coste de los transmutadores desplazados todavía no están definidos.
- No modificar los identificadores de las ocho categorías existentes.

La distinción entre las propiedades intrínsecas y las de manifestación deberá definirse con precisión. No se presupone que todos los proyectiles originales sean transformables de forma genérica: algunos efectos dependen del XML, scripts y comportamiento físico de la entidad.

## 6. Siguiente paso — identificación de la compilación

Procedimiento ejecutado y confirmado:

```powershell
cd "C:\Program Files (x86)\Steam\steamapps\common\Noita"
Get-Content .\_version_hash.txt
Get-Content .\_branch.txt
Get-FileHash .\noita.exe -Algorithm SHA256
```

Resultados proporcionados por el usuario el 2026-11-27:

- `_version_hash.txt`: `9dbd52ced019a643169a2db02f46c77f8766c6e5`
- `_branch.txt`: `master`
- SHA-256 de `noita.exe`: `808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD`

Estos identificadores corresponden a la instalación examinada; no establecen compatibilidad con otras compilaciones. Investigar luego el tratamiento del ID 8 mediante una prueba aislada y verificar registro, inventario, interfaz, generación de cartas, guardado/carga y lanzamiento. Comprobar asimismo la interacción con modificadores, multilanzamientos, activadores y hechizos que consultan categorías. Si el motor impone restricciones, estudiar puntos concretos de ampliación sin asumir que una herramienta existente los resuelve. NoitaPatcher es un candidato de investigación, no una dependencia adoptada ni una solución comprobada.

## 7. Registro de avances

| Fecha | Trabajo | Estado |
|---|---|---|
| 2026-11-27 | Extracción de data.wak; resolución del error de directorio de trabajo. | Confirmado |
| 2026-11-27 | Inspección de los seis scripts Lua; identificación de la enumeración y del puente hacia C++. | Confirmado |
| 2026-11-27 | Diseño conceptual de EXT-001. | Propuesto |
| 2026-11-27 | Identificación exacta de la compilación (hash de versión, rama y SHA-256 del ejecutable). | Confirmado |
| — | Prueba del ID 8, extensión nativa, implementación de transmutación y API reutilizable. | Pendiente |

No existen todavía parches del motor, una API pública, una implementación de EXT-001 ni resultados de pruebas que acrediten su funcionamiento.


## 8. Laboratorio de pruebas — Engine Lab

Fecha: 2026-11-27. Entorno aislado del contenido de SpellCraft, sin modificaciones al ejecutable.

### EXT-001 / prueba de control (ID 0)

Crear `mods/engine_lab/files` en la raíz de Noita. Crear los siguientes tres archivos:

**mod.xml**

```xml
<Mod name="Engine Lab" description="Noita engine extension laboratory" request_no_api_restrictions="0" />
```

**init.lua**

```lua
ModLuaFileAppend("data/scripts/gun/gun_actions.lua", "mods/engine_lab/files/actions.lua")

function OnPlayerSpawned(player)
    if GameHasFlagRun("engine_lab_spawned") then return end
    GameAddFlagRun("engine_lab_spawned")
    local x, y = EntityGetTransform(player)
    CreateItemActionEntity("ENGINE_LAB_CONTROL", x + 20, y)
end
```

**files/actions.lua**

```lua
table.insert(actions, {
    id = "ENGINE_LAB_CONTROL",
    name = "Engine Lab - Control",
    description = "Experimental control spell",
    sprite = "data/ui_gfx/gun_actions/light_bullet.png",
    type = ACTION_TYPE_PROJECTILE,
    spawn_level = "0",
    spawn_probability = "0",
    price = 0,
    mana = 0,
    action = function()
        add_projectile("data/entities/projectiles/deck/light_bullet.xml")
    end,
})
```

Antes de probar, cerrar Noita y copiar los directorios de partidas `save*` de `%USERPROFILE%/AppData/LocalLow/Nolla_Games_Noita` a una ubicación externa fechada. El usuario indicó que realizó el paso de respaldo; su integridad no fue comprobada independientemente. Durante la edición de init.lua ocurrió un error de PowerShell al concatenar el comando anterior con el inicio de un here-string; se resolvió cancelando el comando y ejecutando el bloque por separado.

Activar exclusivamente Engine Lab, reiniciar el juego y comenzar una partida nueva. Recoger la carta generada al lado del jugador, colocarla en una varita y disparar. Resultado: el usuario confirmó que funciona. No se recibieron capturas ni registros detallados de los cuatro criterios por separado.

### EXT-001 / prueba de categoría 8 (pendiente)

Con el juego cerrado, cambiar exclusivamente `type = ACTION_TYPE_PROJECTILE,` por `type = 8,` en `mods/engine_lab/files/actions.lua`. Mantener las restantes propiedades e ID de carta. Reiniciar e iniciar una partida nueva. Registrar arranque, generación de carta, apariencia y categoría, equipamiento y disparo. Si falla, restaurar la línea original con ID 0 y comprobar la recuperación. La prueba no implementa aún la transmutación ni demuestra por sí sola soporte nativo completo. No se ha recibido su resultado.

### EXT-001 / observación inicial del ID 8 — 2026-11-27

En la captura aportada tras el protocolo de prueba se observa el juego iniciado, la carta ENGINE LAB - CONTROL equipada en una varita y el tooltip con nombre, descripción, icono, coste de maná 0, daño 3 y velocidad 800. El campo Tipo carece de texto de categoría y la carta conserva un fondo similar al de los proyectiles. No se observa un fallo de arranque, registro, generación, equipamiento o presentación básica. El valor 8 se solicitó en el código de prueba, pero no se ha verificado independientemente el archivo modificado ni su conservación dentro de C++. La captura no demuestra que el hechizo se dispare ni que exista soporte nativo completo. Próximo paso: disparar con una varita que contenga exclusivamente la carta experimental, comprobar el resultado y posteriormente verificar persistencia y representación de categoría. No se ha modificado el ejecutable.

### EXT-001 / confirmación del lanzamiento — 2026-11-27

El usuario confirmó que la carta experimental de la prueba ID 8 también dispara correctamente. Queda superada la prueba funcional básica de registro, generación, equipamiento y lanzamiento según las observaciones comunicadas. El campo Tipo continúa vacío en la captura anterior. No se ha demostrado todavía que C++ conserve el valor 8, ni que funcione la persistencia, ni que todos los subsistemas reconozcan la categoría. Próxima investigación: localizar la representación de categorías en traducciones, recursos de interfaz y código, y comprobar la persistencia. La transmutación sigue sin implementarse.

### EXT-001 / traducciones de categorías — 2026-11-27

En la instalación analizada, la búsqueda en `data/translations/common.csv` encontró la etiqueta `inventory_actiontype` (línea 219) y las ocho claves `inventory_actiontype_projectile`, `inventory_actiontype_staticprojectile`, `inventory_actiontype_modifier`, `inventory_actiontype_drawmany`, `inventory_actiontype_material`, `inventory_actiontype_other`, `inventory_actiontype_utility` e `inventory_actiontype_passive` (líneas 250–257, en orden de IDs 0–7). Se propone `inventory_actiontype_transmuter` para el ID 8; no se ha creado ni asociado aún. La existencia de una traducción no garantiza que el motor la consulte. Siguiente prueba de solo lectura: buscar las claves en los scripts y XML extraídos y en las cadenas ASCII del ejecutable, para orientar la investigación de la asociación entre ID y clave. La presencia de una cadena en el binario no demuestra por sí sola dónde ni cómo se usa.

### EXT-001 / localización de las claves en el binario — 2026-11-27

La búsqueda recursiva de `inventory_actiontype_` en los Lua y XML extraídos no devolvió coincidencias. La lectura de `noita.exe` como ASCII y extracción de coincidencias mediante la expresión regular `inventory_actiontype_[a-z_]+` devolvió exactamente las ocho claves originales. Esto orienta la investigación hacia el ejecutable; no se ha localizado todavía la función de asociación ni se ha determinado su implementación. Se selecciona Ghidra para análisis estático de una copia local del ejecutable (sin alterar el original). Instalación y análisis pendientes; consultar https://github.com/NationalSecurityAgency/ghidra/releases y la guía de la versión correspondiente. No se ha creado la traducción ni el parche.

### EXT-001 / función de traducción de categorías localizada — 2026-11-27

Ghidra 12.2, proyecto local no compartido `Noita_Engine_Lab`. Se importó `noita.exe` y se ejecutó Auto Analysis con Standard Defaults. Advertencia: PDB no encontrado; el análisis continúa con símbolos inferidos. En Window > Defined Strings, filtrando `inventory_actiontype_`, se localizaron las ocho cadenas. La cadena `$inventory_actiontype_projectile` en `0103a3b8` tiene una referencia en `00b5f6ad` (PUSH, case 0). Al seguirla se identificó `FUN_00b5f650`, cuya descompilación muestra un switch de categoría con claves de traducción. Instrucciones observadas: `00b5f6a1 CMP EDX,0x7`, `00b5f6a4 JA default`, `00b5f6a6 JMP dword ptr [EDX*0x4 + 0x00b5f6fc]`. Esta comparación sin signo desvía los valores superiores a 7 al caso predeterminado; explica el campo Tipo vacío observado para ID 8, a reserva de inspeccionar el cuerpo del default. Direcciones virtuales correspondientes únicamente al ejecutable identificado en sección 6, no offsets de archivo ni garantías para otras versiones. No modificar solo la comparación: la tabla necesita una entrada válida y la lógica de retorno debe preservarse. Próximo paso: examinar case 7, default, epílogo y límites de la tabla; no se ha aplicado parche alguno ni localizado aún el sistema de color de cartas.

### EXT-001 / confirmación del caso predeterminado — 2026-11-27

El fragmento descompilado proporcionado por el usuario confirma que los casos 6 y 7 asignan `$inventory_actiontype_utility` y `$inventory_actiontype_passive`. El `default` salta directamente a `switchD_00b5f6a6_default`, omitiendo `FUN_00439530(pcVar1)`; restaura `ExceptionList` y devuelve `param_1`, cuya inicialización previa corresponde a una cadena vacía. Esto explica la etiqueta de tipo vacía para categorías fuera del intervalo. Se propone estudiar una interceptación exclusiva del ID 8 antes de la selección original, como alternativa a extender la tabla de saltos, preservando el comportamiento de los IDs 0–7 y de otros IDs desconocidos. La clave propuesta es `$inventory_actiontype_transmuter`. Próximo paso: examinar instrucciones del tramo común desde `00b5f6e3`, epílogo y tabla de saltos, y verificar registros y convenciones de llamada antes de decidir un método de extensión reversible. No se ha aplicado ningún parche ni se ha confirmado el papel exacto de `FUN_00439530`.

### EXT-001 / decisión de arquitectura — 2026-11-27

Por decisión expresa del autor, se prioriza la libertad y la extensibilidad frente a la simplicidad de implementación. Se selecciona la ampliación escalable de la tabla de saltos frente a la interceptación exclusiva del ID 8. La propuesta anterior se conserva como antecedente, no como estrategia vigente. Se mantendrán los IDs 0–7 y el comportamiento predeterminado para valores no registrados. Se estudiará posteriormente un registro dinámico mediante una API reutilizable por terceros, sujeto a viabilidad y pruebas; no constituye una implementación confirmada. Antes de diseñar el parche, inspeccionar el tramo común y epílogo desde 00b5f6e3, la tabla desde 00b5f6fc y los datos o instrucciones contiguos. No asumir espacio disponible para una novena entrada ni modificar el límite sin verificar la capacidad de la tabla. Considerar una tabla reubicada si procede. Investigar por separado los demás subsistemas que usan categorías (presentación, generación, persistencia y lanzamiento). No se ha aplicado ningún parche.

### EXT-001 / inspección de tabla y epílogo — 2026-11-27

La captura de Listing confirma ocho punteros de 4 bytes (32 bytes totales) desde `00b5f6fc` hasta `00b5f71b` inclusive. Entradas por ID 0–7: `00b5f6fc` → `00b5f6ad`, `00b5f700` → `00b5f6b4`, `00b5f704` → `00b5f6bb`, `00b5f708` → `00b5f6c2`, `00b5f70c` → `00b5f6c9`, `00b5f710` → `00b5f6d0`, `00b5f714` → `00b5f6d7`, `00b5f718` → `00b5f6de`. Tramo común: `00b5f6e3 MOV ECX,ESI`; `00b5f6e5 CALL FUN_00439530`; epílogo/default desde `00b5f6ea`, RET en `00b5f6fb`. El byte inmediatamente posterior a la tabla (`00b5f71c`) es CC; podría ser relleno, pero la captura no permite determinar su extensión ni autoriza sobrescribirlo. Inspeccionar a continuación desde `00b5f71c` hasta el comienzo de la siguiente función para conocer el espacio contiguo. La reubicación o un mecanismo dinámico siguen como alternativas de ampliación escalable. No se ha aplicado ningún parche.

### EXT-001 / límite físico de la tabla — 2026-11-27

La captura de Ghidra confirma cuatro bytes CC consecutivos entre `00b5f71c` y `00b5f71f`, seguidos del comienzo de `FUN_00b5f720`. Solo hay espacio contiguo aparente para un puntero adicional; no para una ampliación escalable ni para el código y la cadena de una categoría nueva. No se ha demostrado que el relleno pueda reutilizarse con seguridad y se decide no utilizarlo. Se investigará una tabla reubicada que preserve las ocho entradas originales, el control de límites y la ruta predeterminada. Como siguiente paso se inspeccionará el mapa de memoria PE en Ghidra, incluidas las secciones y sus permisos, para valorar la ampliación mediante una sección adicional o almacenamiento asignado en tiempo de ejecución. La segunda alternativa facilitaría un futuro registro dinámico, pero aún no se ha elegido ni probado el mecanismo concreto. Las direcciones registradas son virtuales de esta compilación, no offsets de archivo. No se ha aplicado ningún parche.

### EXT-001 / mapa de memoria y estrategia de ampliación — 2026-11-27

Memory Map de Ghidra: base de imagen `00400000`; `.text` R-X, `.rdata` R--, `.data` RW-, `.reloc` R--. Se prioriza investigar almacenamiento dinámico durante la ejecución y una extensión nativa reversible que no modifique `noita.exe` en disco. NoitaPatcher es una referencia; también existen precedentes de extensiones mediante LuaJIT FFI (https://github.com/kylegrover/noita-lag-fixer). Se propone verificar primero si Engine Lab puede cargar FFI y consultar la arquitectura del proceso con permisos de mod explícitamente habilitados. Esta prueba no escribe memoria nativa. No se ha elegido una capacidad fija de categorías, adoptado una dependencia externa ni verificado compatibilidad con la compilación. Se deberán validar direcciones relativas a la base efectiva del proceso, firmas de instrucciones, ciclo de vida del registro y compatibilidad antes de modificar memoria.

### EXT-001 / acceso FFI confirmado — 2026-11-27

Se habilitó `request_no_api_restrictions="1"` en `mods/engine_lab/mod.xml`, y se autorizó el mod sin restricciones desde Noita. Mediante `pcall(require, "ffi")` y los campos `ffi.arch`, `ffi.os` y `ffi.sizeof("void *")`, el usuario confirmó FFI OK, x86, Windows y punteros de 4 bytes. No se escribió memoria. Próximo paso: comprobar en ejecución, mediante `GetModuleHandleA(NULL)`, la base real del módulo y la firma de las instrucciones en RVA `0x75f6a1` (VA estática `0x00b5f6a1` menos base de imagen `0x00400000`). Comparar los primeros 8 bytes `83 FA 07 77 44 FF 24 95` y comprobar que el operando absoluto de la tabla resuelve a la base real más RVA `0x75f6fc`. La prueba será de solo lectura, sobre la compilación registrada. No se ha validado aún el resultado ni implementado una extensión dinámica.

### EXT-001 / firma binaria en ejecución confirmada — 2026-11-27

La captura de Engine Lab confirma base `00400000`, dirección `00B5F6A1`, bytes `83 FA 07 77 44 FF 24 95` y mensaje `SIGNATURE OK`. La lectura mediante FFI y `GetModuleHandleA(NULL)` coincide con el análisis estático para esta ejecución. Aún no se ha comprobado el operando de 4 bytes de la instrucción JMP en RVA `0x75F6A9` ni los ocho punteros de la tabla en RVA `0x75F6FC`. Próxima prueba: verificar el operando contra la base real más RVA esperado antes de leer las ocho entradas; comparar cada destino con su RVA registrado. No escribir memoria si hay discrepancias. No se ha aplicado ningún parche, reubicación ni modificación del ejecutable.

### EXT-001 / tabla de saltos en ejecución validada — 2026-11-27

La captura de Engine Lab confirma `SIGNATURE OK`, `Table: 00B5F6FC`, `Valid entries: 8/8` y `TABLE OK`. Se verificó el operando de la instrucción de salto y los ocho destinos respecto de la base real del módulo. Quedan confirmadas las correspondencias con Ghidra para esta compilación.

Siguiente prueba: únicamente después de validar las ocho entradas, usar `VirtualAlloc(NULL, 1024, 0x3000, 0x04)` para reservar una tabla experimental de 256 punteros de 4 bytes con permisos de lectura y escritura, sin ejecución. Copiar los ocho destinos originales e inicializar las restantes entradas con el destino predeterminado `base + 0x75F6EA`. Verificar los 256 valores y liberar la región con `VirtualFree(buffer, 0, 0x8000)`. La capacidad de 256 es exclusivamente experimental y no un límite aprobado de la API futura. Documentación de Win32: https://learn.microsoft.com/es-es/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc y https://learn.microsoft.com/es-es/windows/win32/api/memoryapi/nf-memoryapi-virtualfree. La prueba escribe exclusivamente en memoria nueva propia y no cambia el salto, la tabla original, permisos del código ni el ejecutable en disco. No hay aún resultados de asignación ni reubicación activa.

### EXT-001 / asignación dinámica validada — 2026-11-27

Captura de Engine Lab: `ALLOCATION OK`, `Capacity: 256`, `Valid entries: 256/256`, `RELEASE OK`. Se confirma la reserva, inicialización, lectura y liberación de la tabla experimental; no se ha redirigido el motor todavía.

Siguiente ensayo: reubicación activa sin ampliar aún el límite. Con el hash SHA-256 de la compilación validado y únicamente Engine Lab habilitado, comprobar nuevamente FFI x86/Windows, firma de 8 bytes y operando original en RVA `0x75F6A9`, además de las ocho entradas. Reservar 1024 bytes RW mediante VirtualAlloc, copiar los ocho punteros y completar con el destino default. Cambiar únicamente los 4 bytes del operando absoluto del JMP a la dirección de la nueva tabla mediante VirtualProtect temporal (PAGE_EXECUTE_READWRITE), restaurar la protección anterior y llamar a FlushInstructionCache. Conservar CMP EDX,7 sin cambios: ID 8 sigue sin etiqueta en esta prueba. Mantener la memoria nueva hasta el cierre completo del proceso, nunca liberarla mientras el salto la referencie. Si la firma, tabla o permisos no coinciden, abortar; si falla alguna operación posterior a la publicación, cerrar completamente el proceso para revertir. Verificar tooltips de los tipos originales y disparo experimental. La prueba está prevista para una partida desechable al inicio, no es un parche general seguro frente a concurrencia, y no se ha confirmado el resultado. Referencias: https://learn.microsoft.com/es-es/windows/win32/api/memoryapi/nf-memoryapi-virtualprotect y https://learn.microsoft.com/windows/win32/api/processthreadsapi/nf-processthreadsapi-flushinstructioncache. No modificar el ejecutable en disco.

### EXT-001 / reubicación activa: resultado inicial — 2026-11-27

La captura de Engine Lab muestra `Old table: 00B5F6FC`, una nueva dirección dinámica distinta y `Engine Lab: RELOCATION OK`. El juego continúa ejecutándose y aparece la carta experimental. El código de prueba informa éxito de la escritura del operando del JMP, restauración de protección y FlushInstructionCache. La tabla nueva permanece asignada durante la vida del proceso; el límite CMP EDX,7 se mantiene intacto. No se modificó el archivo noita.exe en disco. Resultado inicial favorable; falta verificar visualización y lanzamiento de las categorías originales y que el ID 8 todavía conserve el campo Tipo vacío. No se considera aún superada la regresión funcional ni demostrada la seguridad frente a concurrencia. Próximo paso: comprobar esos comportamientos en la partida actual antes de aumentar el límite o introducir un nuevo destino.

### EXT-001 / regresión funcional inicial y prueba de novena entrada — 2026-11-27

El usuario confirma que ambas varitas disparan sus proyectiles, que los proyectiles originales muestran el tipo Proyectil y que la carta experimental se recoge, equipa y dispara según las capacidades de la varita. La captura confirma que el campo Tipo del ID 8 continúa vacío, como se esperaba mientras CMP EDX,7 conserve su límite. Resultado favorable para los tipos y funciones examinados; no equivale a una regresión exhaustiva de los ocho tipos.

Siguiente ensayo, aún pendiente: cerrar completamente Noita y modificar el init.lua de Engine Lab para que la tabla dinámica tenga en el índice 8 una copia del puntero original del caso 7 (Pasiva), solo como marcador de diagnóstico. Después de validar las firmas y preparar la tabla, cambiar temporalmente los permisos de los 12 bytes del tramo de selección, publicar primero el nuevo puntero de tabla y luego escribir 8 en el inmediato de CMP EDX,7 (RVA 0x75F6A3), restaurar permisos y vaciar caché de instrucciones. Mantener los demás destinos y el default, y no liberar la tabla mientras esté referenciada. Verificar que la carta experimental muestre temporalmente Pasiva y que los proyectiles originales mantengan su etiqueta y comportamiento. No se cambia la definición Lua del tipo de la carta. Esto solo comprueba el despacho de la función de traducción; no constituye una nueva categoría nativa integral ni una modificación de comportamiento. La instrucción CMP usa un inmediato de 8 bits con extensión de signo, por lo que ampliar el límite directamente más allá de 127 no es válido para este diseño; la capacidad de la reserva no equivale al rango admitido. Un registro general requerirá revisar el mecanismo de despacho. Continúa sin validarse la seguridad frente a concurrencia; ensayo local al inicio de una partida desechable, con reinicio completo para revertir cambios en memoria.

### EXT-001 / denominación oficial Hestiagores — 2026-11-27

Por decisión expresa del autor, la novena categoría (ID 8) se denomina oficialmente **Hestiagores**, sustituyendo la denominación provisional Transmutador para conferirle una identidad mágica propia y evitar una terminología industrial o modernizada. Se conserva el alcance funcional aprobado: modificar la modalidad de manifestación de un hechizo sin alterar sus propiedades intrínsecas, con exclusión mutua de modalidades y resolución por prioridad. Se propone utilizar `ACTION_TYPE_HESTIAGORES` como constante Lua y `$inventory_actiontype_hestiagores` como clave de traducción en el motor (`inventory_actiontype_hestiagores` en el CSV). Las referencias históricas a Transmutador y a sus identificadores provisionales se conservan como antecedentes, no como nomenclatura vigente. EXT-001 mantiene su identificador y estado. La prueba de despacho del ID 8 con la etiqueta temporal Pasiva sigue pendiente y no requiere cambios por esta decisión. No se modifica código ni se ha implementado la denominación en el juego.

### EXT-001 / novena entrada accesible y registro de traducción — 2026-11-27

El autor confirma que el hechizo experimental ID 8 muestra «Pasiva» y dispara tras redirigir el índice 8 al destino original del caso 7 y modificar el inmediato del CMP de 7 a 8. Se valida la ampliación funcional de la selección de etiquetas, no la integración nativa completa de la categoría. Próxima prueba: añadir virtualmente `inventory_actiontype_hestiagores` a `data/translations/common.csv` mediante ModTextFileGetContent y ModTextFileSetContent durante init.lua, utilizando las 11 columnas de idiomas originales con el nombre Hestiagores y conservando el número de separadores de la fila de referencia Pasiva. Consultar `GameTextGet("$inventory_actiontype_hestiagores")` en OnPlayerSpawned y comprobar que devuelve Hestiagores. Mantener la etiqueta temporal Pasiva en la tabla nativa hasta validar la traducción por separado. No sobrescribir el CSV original en disco. Posteriormente preparar un destino nativo independiente para el ID 8. Referencias: https://noita.wiki.gg/wiki/Modding:Utilities y https://noita.wiki.gg/wiki/Modding:Lua_API. La traducción y su enlace nativo están pendientes de prueba; no se ha implementado la mecánica de Hestiagores.

### EXT-001 / traducción no resuelta y reinicio de partida — 2026-11-27

El autor aporta dos pruebas. En el primer inicio, aparece `Translation:` sin texto, `RELOCATION OK` y la carta conserva la etiqueta temporal Pasiva; la traducción nueva no se ha resuelto. En una nueva partida iniciada sin cerrar el proceso aparece `SIGNATURE ERROR` y no se genera la carta. Hipótesis principal: el parche del primer inicio persiste en el proceso y la validación espera la firma original con CMP EDX,7, aunque ya se escribió 8. El retorno anticipado explica la ausencia de la carta. No se ha leído aún la firma del segundo inicio para confirmar la hipótesis. No reinstalar ni liberar tablas activas a ciegas. Se requiere una instalación idempotente con detección verificable del estado ya instalado y separación de la generación por partida.

Próximo ensayo aislado: corregir el bloque de traducciones de init.lua según la metodología documentada en https://noita.wiki.gg/wiki/Modding:Utilities (normalizar CR y líneas vacías al combinar CSV, conservar columnas de la fila Pasiva), informar presencia de la fila y comparar GameTextGet de una clave original y la nueva. Cerrar completamente el proceso antes del ensayo para recuperar las instrucciones originales. No cambiar todavía el destino nativo temporal del ID 8. La falta de normalización es una hipótesis, no una causa comprobada. La corrección de reinicio dentro del mismo proceso queda pendiente. Ningún cambio adicional de código nativo se ha ensayado.

### EXT-001 / traducción personalizada validada — 2026-11-27

Tras normalizar CR y líneas vacías en el CSV combinado, la captura del usuario confirma `Translation: Hestiagores`, `RELOCATION OK` y la aparición de la carta. Se valida la consulta de la clave mediante GameTextGet en un arranque nuevo; la etiqueta nativa aún apunta temporalmente a Pasiva. El usuario no reinició la partida en esta prueba. La normalización resolvió el fallo observado, aunque no se aisló cuál de los cambios del CSV era determinante.

Siguiente prueba: hacer idempotente la instalación experimental. Antes de comprobar la firma original, detectar la firma esperada ya modificada `83 FA 08 77 44 FF 24 95`, leer el operando de la tabla y comprobar mediante ReadProcessMemory del propio proceso los 1024 bytes de la reserva; verificar los ocho destinos originales, el índice 8 igual al caso 7 temporal y los índices 9–255 iguales al destino predeterminado. Si coincide, reutilizar la tabla sin reservar ni escribir memoria adicional y generar la carta de control de la nueva partida. Si no coincide, abortar sin adoptar ni liberar memoria desconocida. Esta validación describe el estado experimental conocido, no constituye una prueba de propiedad de la reserva ni un registro general compatible con otros parches. Probar arranque completo y dos partidas nuevas dentro del mismo proceso. No se enlaza todavía la etiqueta Hestiagores al despacho nativo. Resultado del reinicio pendiente.

### EXT-001 / reinicio dentro del mismo proceso validado — 2026-11-27

La captura del autor muestra `Translation: Hestiagores`, `Engine Lab: ALREADY INSTALLED`, `Engine Lab: RESTART OK` y la carta experimental junto al personaje. Se confirma la detección y reutilización del estado experimental tras un reinicio de partida; no se observa el error de firma anterior. La rama de reutilización verifica los 256 punteros sin reasignar ni escribir memoria. La prueba no acredita todavía compatibilidad general con otros mods o reinicios de configuraciones distintas.

Siguiente paso: consolidar la versión efectiva de `mods/engine_lab/init.lua` antes de introducir un destino independiente para el ID 8. Diseñar la entrada que seleccione `$inventory_actiontype_hestiagores` y llegue al tramo común nativo en RVA `0x75F6E3`, preservando el ABI, los destinos originales y el caso predeterminado. Adaptar la detección de reinicio para validar también el nuevo destino y la vida útil de sus datos; no liberar memoria referenciada. La etiqueta temporal Pasiva sigue vigente hasta completar el ensayo. No se ha aplicado aún esta ampliación de código.

### EXT-001 / preparación de destino nativo independiente — 2026-11-27

Se recibió y revisó el init.lua efectivo de Engine Lab (244 líneas). Conserva el CSV normalizado, el límite 8, el destino temporal Pasiva y la validación de los 256 punteros tras reinicio. Se preparó un reemplazo consolidado de init.lua para la siguiente prueba, preservando el bloque de traducción y el hechizo de control. Diseño experimental: reserva contigua de 8192 bytes, primera página RW con tabla de 256 punteros, clave `$inventory_actiontype_hestiagores` terminada en NUL en offset 0x400 y marcador `ENGINE_LAB_EXT001_V1` en offset 0x440; segunda página con el destino del índice 8 en offset 0x1000, que pasa de RW a RX antes de publicar. El destino reproduce el patrón observado de los casos originales: PUSH imm32 de la clave seguido de JMP rel32 al tramo común en RVA 0x75F6E3; no introduce una llamada ni altera el epílogo original. Los IDs 0–7 y los destinos default permanecen iguales. El inmediato del CMP sigue limitado a 8. La validación de reinicio comprueba los 256 punteros, clave, marcador y los 10 bytes esperados del destino independiente mediante ReadProcessMemory. El código valida también la firma inicial y el operando original; mantiene viva la reserva una vez publicada y nunca libera memoria todavía referenciada. Se exige traducción correcta antes de instalar. Se comprobó la sintaxis con el parser Lua 5.4, no se ejecutó FFI ni se probó la integración en Windows/Noita. Se mantiene la limitación de concurrencia del parche experimental; cerrar completamente el proceso antes de sustituir init.lua y para revertir la modificación en memoria. Probar primero el arranque nuevo y la etiqueta Hestiagores, después reinicio en el mismo proceso, lanzamiento y etiquetas originales. No se ha confirmado aún la ejecución de este destino ni la mecánica de Hestiagores; color, API general y demás subsistemas siguen pendientes.

### EXT-001 / identificación textual nativa confirmada — 2026-11-27

El autor confirma que la carta experimental muestra su tipo Hestiagores con la nueva versión de init.lua. Se valida el despacho nativo de la novena entrada hacia su clave de traducción independiente; se alcanza el primer hito funcional de EXT-001. Queda pendiente comprobar el reinicio dentro del mismo proceso con esta versión, lanzamiento tras la modificación y regresión de etiquetas originales. La confirmación no implica aún integración del color, persistencia en guardados, generación general de cartas, API de registro para terceros ni mecánica de modificación de modalidad. Próximo paso: comprobar esos primeros criterios en la partida de prueba antes de investigar la presentación gráfica. No se modificó el ejecutable en disco.

### EXT-001 / reanudación de una partida guardada — 2026-11-27

El autor confirma que los hechizos originales funcionan y conservan su identificación; al cerrar Noita y reanudar una partida guardada, la carta experimental pierde el nombre de su categoría. Se revisó la versión consolidada de init.lua entregada anteriormente: OnPlayerSpawned comienza con `if GameHasFlagRun("engine_lab_spawned") then return end`, antes de consultar traducción e instalar/validar el parche. La documentación de callbacks (https://noita.wiki.gg/wiki/Modding:Lua_Callbacks) indica que OnPlayerSpawned también se ejecuta al cargar una partida. La causa más probable es que la bandera de la partida guardada sobreviva al proceso y provoque el retorno anticipado mientras el parche en memoria se ha perdido. Próxima prueba: trasladar únicamente esa comprobación al final de OnPlayerSpawned, después de la instalación/validación exitosa, inmediatamente antes de GameAddFlagRun y la creación de la carta. Si la bandera existe, imprimir `Engine Lab: SAVE RESUME OK` y no generar una carta duplicada. Así se separa la instalación por proceso del control de aparición por partida. No cambiar bytes, tabla, traducción, destino nativo ni archivos originales. Verificar cierre completo y reanudación del mismo guardado, nombre Hestiagores, disparo y ausencia de duplicados; comprobar también una nueva partida en el mismo proceso. La hipótesis y la corrección aún no están validadas dentro de Noita.

### EXT-001 / reanudación de partida validada — 2026-11-27

El autor confirma que funciona la corrección que separa la instalación del parche de la bandera de generación de la carta. La reanudación después de cerrar Noita recupera la identificación Hestiagores según la prueba comunicada. No se dispone de un registro desglosado de ausencia de duplicados, lanzamiento y todos los tipos originales en esta última prueba. El reinicio dentro del mismo proceso fue validado anteriormente con la etiqueta temporal Pasiva; conviene repetirlo con la versión final. El siguiente objetivo es identificar los recursos gráficos originales de las categorías y las referencias nativas que seleccionan el fondo de las cartas. Se comenzará por una búsqueda de nombres de archivos en data/ui_gfx y directorios relacionados, sin modificar recursos ni memoria. No se ha decidido aún el color de Hestiagores ni se ha implementado su comportamiento exclusivo o una API general de registro.

### EXT-001 / etapa 6: recursos gráficos localizados — 2026-11-27

El listado del autor confirma que los recursos extraídos de data.wak bajo `data/ui_gfx/inventory/` incluyen ocho PNG independientes denominados `item_bg_projectile.png`, `item_bg_static_projectile.png`, `item_bg_modifier.png`, `item_bg_draw_many.png`, `item_bg_material.png`, `item_bg_other.png`, `item_bg_utility.png` e `item_bg_passive.png`. Se propone `item_bg_hestiagores.png` para ID 8, aún sin crear ni elegir color. Próxima inspección en Ghidra: buscar `item_bg_projectile` en Defined Strings del ejecutable ya analizado y examinar sus referencias (XREF), para determinar si la selección de recursos usa un despacho por tipo, una tabla de datos u otro mecanismo. No se presupone que sea idéntico al de traducciones. No se modificaron recursos ni código en esta etapa.

### EXT-001 / selector gráfico nativo identificado

La cadena `data/ui_gfx/inventory/item_bg_projectile.png` en VA `0x01039BB4` tiene referencias en `0x00B53A64` y `0x00B53B56`, dentro de `FUN_00b53a00`. El decompilado aportado por el autor muestra una función fastcall con selección `switch(*(undefined4 *)(param_2 + 0x7c))`, casos 0–7 que asignan las rutas de los ocho fondos mediante `FUN_00439530`, y caso default que utiliza `FUN_0041dd60` con la ruta de proyectil y longitud 0x2c. Esto identifica el selector y explica el fondo de respaldo para ID 8. La interpretación de la asignación de cadenas se basa en el decompilado; falta comprobar las instrucciones, registros, límites, tabla y destinos reales. Siguiente paso: inspeccionar Listing desde VA `0x00B53A00` y el salto del switch. No se ha aplicado ningún parche gráfico ni creado una textura. Se mantiene el objetivo de una entrada independiente y extensible.

### EXT-001 / etapa 6: despacho gráfico en ensamblador identificado — 2026-11-27

La captura de Ghidra confirma VA 0x00B53A4A `8B 42 7C` (MOV EAX,[EDX+0x7C]); 0x00B53A54 `83 F8 07` (CMP EAX,7); 0x00B53A57 `0F 87 F7 00 00 00` (JA, destino calculado 0x00B53B54); 0x00B53A5D `FF 24 85 74 3B B5 00` (JMP [EAX*4+0x00B53B74]). Caso 0 en 0x00B53A64: PUSH de la ruta original, seguido de MOV ECX,ESI en 0x00B53A69 y CALL FUN_00439530 en 0x00B53A6B; epílogo a partir de 0x00B53A70. Posible reutilización del tramo desde 0x00B53A69 con una ruta propia, todavía no ensayada. Siguiente paso: inspeccionar el default y los ocho punteros reales en 0x00B53B74 antes de diseñar el parche. No se ha modificado memoria ni creado la textura.

### EXT-001 / etapa 6: tabla gráfica original confirmada — 2026-11-27

La captura de Listing confirma el caso predeterminado en VA 0x00B53B54, que carga la longitud 0x2c y la ruta de proyectil, invoca FUN_0041dd60 y retorna en 0x00B53B73. Tabla original en 0x00B53B74–0x00B53B93: destinos 0x00B53A64, 0x00B53A82, 0x00B53AA0, 0x00B53ABE, 0x00B53ADC, 0x00B53AFA, 0x00B53B18, 0x00B53B36 (paso 0x1E). Desde 0x00B53B94 se observa relleno CC; se mantiene la decisión de reubicar la tabla en memoria propia, sin depender de ese relleno. Próximo ensayo propuesto: redirigir temporalmente ID 8 al fondo de Pasiva para comprobar la selección gráfica independientemente de la carga de recursos nuevos. Antes de modificar el laboratorio, revisar el init.lua efectivo que ya incorpora la corrección de reanudación. No se ha instalado aún el parche gráfico ni seleccionado color definitivo.

### EXT-001 / etapa 6: prueba de reubicación gráfica preparada — 2026-11-27

Se revisó el init.lua efectivo adjuntado por el autor, que conserva la traducción normalizada, el destino textual independiente y la corrección de reanudación. Se añadió una función independiente `install_hestiagores_graphics`, llamada después de validar/instalar el selector textual y antes de la bandera de generación de carta. El ensayo usa RVA 0x753A54, firma de 12 bytes `83 F8 07 0F 87 F7 00 00 00 FF 24 85` (excluyendo inmediato variable durante validación), operando de tabla en offset +12, tamaño de instrucciones 16 bytes, tabla original RVA 0x753B74, destinos base+0x753A64+i*0x1E para i=0..7, default RVA 0x753B54 e índice 8 temporal al destino Pasiva RVA 0x753B36. Reserva 4096 bytes RW, 256 punteros y marcador `ENGINE_LAB_GRAPHICS_EXT001_V1` en offset 0x400. Se validan los punteros y marcador mediante ReadProcessMemory, se actualiza el operando y CMP a 8, se restaura protección y se vacía caché; nunca se libera una tabla publicada. La rama de reinicio verifica firma y tabla completa y reutiliza la reserva. No se generan instrucciones nuevas en esta prueba. Se verificó sintaxis con liblua 5.4 y consistencia aritmética de direcciones; no se ejecutó Noita ni FFI en Windows. Sigue siendo un parche experimental de inicio sin garantía frente a concurrencia. Prueba pendiente: cerrar proceso, sustituir init.lua, iniciar partida nueva, comparar fondo de ID8 con Pasiva y verificar nombre, disparo y fondos originales; reiniciar y reanudar guardado. No se crea aún recurso gráfico ni se amplía la mecánica. Los 256 punteros son capacidad reservada, no categorías habilitadas.

### EXT-001 / etapa 6: ampliación gráfica experimental validada — 2026-11-27

El autor comunica que funciona la prueba del selector gráfico con ID 8 redirigido temporalmente al fondo de Pasiva. Se registra como validación comunicada del ensayo, sin evidencia desglosada de cada comprobación de regresión, reinicio y reanudación para esta versión. Siguiente paso: inspeccionar los ocho PNG originales, elegir un color distintivo con el autor y crear un recurso independiente `item_bg_hestiagores.png` en el mod, conservando dimensiones, transparencia y estilo. Posteriormente conectar el destino nativo independiente del ID 8 con la ruta del nuevo recurso. El fondo definitivo, la API de registro y la mecánica siguen pendientes.

### EXT-001 / etapa 6: integración del fondo definitivo aprobada — 2026-11-27

El autor eligió color #EA7317, borde redondeado, textura de papiro antiguo, sin símbolo y acabado sobrio; aprobó el PNG creado. Se verificó que los ocho PNG originales y el recurso aprobado tienen 20×20 píxeles RGBA. Se preparó el ZIP de actualización con init.lua y `files/item_bg_hestiagores.png` (SHA256 del PNG c0a1c7484592c34f0d61fd644d1fb02b8ffed595ce9a2767c7c924bd18a0d62e, idéntico al aprobado). El selector gráfico usa reserva de dos páginas, tabla RW con ruta NUL en +0x400 y marcador `ENGINE_LAB_GRAPHICS_EXT001_V2` en +0x480; destino ID8 en página RX +0x1000 con PUSH imm32 de la ruta `mods/engine_lab/files/item_bg_hestiagores.png` y JMP rel32 hacia RVA 0x753A69 (MOV ECX,ESI y CALL original). Se valida el tramo común de 7 bytes y el destino de llamada RVA 0x39530, los 256 punteros, ruta, marcador y stub; se conserva el límite 8 y los destinos originales. Se preservaron sin cambios el selector textual y OnPlayerSpawned de la versión gráfica de prueba. Se comprobó sintaxis Lua 5.4, aritmética del salto y contenido ZIP; no se ejecutó Noita ni se verificó que el cargador gráfico nativo resuelva esa ruta de mod. Instalar cerrando completamente el proceso, extraer sobre mods/engine_lab sin eliminar archivos existentes. Comprobar fondo, nombre, disparo, fondos originales y reinicio/reanudación. Si no carga la textura, investigar resolución de rutas antes de cambiar el diseño. No se alteró noita.exe en disco. La instalación continúa siendo experimental, no garantiza concurrencia ni compatibilidad arbitraria de terceros. Mecánica y API general pendientes.

### EXT-001 / etapa 6: fondo definitivo validado — 2026-11-27

El autor confirma que funciona la integración del fondo definitivo aprobado de Hestiagores. Se registra como hito de identificación textual y gráfica independiente del ID 8. No se dispone de resultados desglosados de reinicio, reanudación y regresión de todos los tipos originales con este último paquete; conviene mantenerlos como pruebas de regresión pendientes. Se cierra el objetivo de integración visual. Próxima etapa propuesta: diseñar el contrato funcional y la API extensible de Hestiagores antes de implementar su comportamiento, revisando el flujo de evaluación de acciones y generación de proyectiles de gun.lua. Mantener la distinción entre propiedades intrínsecas del hechizo y modalidad de manifestación; permitir una única modalidad efectiva por hechizo, con resolución de prioridades y tratamiento seguro de incompatibilidades. No se ha decidido todavía el algoritmo concreto de prioridad ni la interfaz de registro definitiva. No hay implementación funcional nueva en este commit de documentación.

### EXT-001 / etapa 7: análisis del ciclo funcional de gun.lua — 2026-11-27

Se revisó el gun.lua original aportado por el autor (672 líneas). set_current_action (76–107) establece c.action_type y current_action; clone_action (109–121) copia un conjunto explícito de campos, no metadatos arbitrarios. draw_shot (154–165) sustituye c por shot.state, evalúa cartas, registra el estado y llama SetProjectileConfigs; los tres helpers de triggers (335–372) crean un shot hijo con estado nuevo. play_action (202–234) ejecuta action.action() y luego trata explícitamente los tipos 0, 1 y 4 como proyectiles para got_projectiles y extra_modifiers. draw_action comprueba maná/usos antes de play_action (236–287). add_projectile (325–333) distingue reflexión de emisión y usa BeginProjectile/EndProjectile. _start_shot (454–484) inicializa root_shot; _draw_actions_for_shot (486–518) evalúa y finaliza; _play_permanent_card (575–590) es otra entrada a play_action. move_hand_to_discarded (389–431) condiciona identificación/usos a got_projectiles o categorías OTHER/UTILITY. current_action no se restaura explícitamente al retornar de acciones anidadas. Diseño inicial propuesto: registro de modalidades por ID de acción, contexto por lanzamiento/shot y pila explícita de ejecución; resolución determinista de una única modalidad efectiva antes de emitir cada proyectil; preservar el XML y configuración intrínseca siempre que el adaptador lo permita. No asumir que una modalidad registrada después de emitir un proyectil puede transformarlo retroactivamente ni que todos los mods pasan por add_projectile. Los límites de propagación a triggers, desempate, permanentes y compatibilidad general quedan por definir. Primera prueba propuesta: anexar a gun.lua un script de diagnóstico que envuelve play_action y add_projectile, registra ID/tipo/XML para el control ID8 y proyectiles normales, conserva funciones originales y omite reflexión; no modificar aún el comportamiento ni los recursos, ni sustituir gun.lua original. Validación en el juego pendiente.

## 9. Continuidad de desarrollo local con Codex — EXT-001

El autor decide delegar la finalización integral de EXT-001 a Codex local, con esfuerzo alto previsto. La transferencia no supone que la implementación pendiente se haya iniciado. El objetivo es consolidar una extensión independiente y reutilizable, no crear el catálogo de SpellCraft. La fuente efectiva del código es la instalación local `C:\Program Files (x86)\Steam\steamapps\common\Noita\mods\engine_lab`; verificar su contenido antes de editar. Recursos originales extraídos en `%USERPROFILE%\AppData\LocalLow\Nolla_Games_Noita\data`. Preservar la identidad aprobada (#EA7317, borde redondeado, papiro antiguo, sin símbolo, PNG existente), ID 8 y categorías 0–7. No modificar noita.exe en disco ni redistribuir recursos originales. Verificar versión, respaldar archivos y partidas antes de pruebas, usar partidas desechables, separar herramientas de diagnóstico de la distribución. El último ensayo propuesto de interceptación Lua no tiene resultado confirmado; no asumir que fue instalado. Diseñar contrato funcional, API versionada y ejemplos mínimos, preservando propiedades intrínsecas y modificadores convencionales, una modalidad efectiva por hechizo, prioridad determinista y tratamiento seguro de incompatibilidades. Criterios de prioridad, empate, alcance, consumo y fallback son decisiones técnicas aún abiertas: Codex puede proponer e implementar valores razonables y configurables, documentarlos y distinguirlos de decisiones del autor. Auditar reflexión, disparos múltiples, triggers, permanentes, recursión, copias, maná, usos, generación, guardado y carga y acciones que consultan categorías; no afirmar compatibilidad universal ni que 256 punteros significan 256 categorías habilitadas. Probar arranque, reinicio dentro del proceso y reanudación, regresión de los ocho tipos, caso de modalidad efectiva con proyectil original, conflicto entre modalidades y registro de terceros. Priorizar Lua y ampliar código nativo únicamente con evidencia. Consolidar el código propio en el repositorio si se dispone de acceso autorizado y documentar instalación local, requisitos, API, limitaciones, pruebas reales y pendientes. No realizar cambios ajenos, destructivos, ni publicar datos locales o partidas. Cerrar el objetivo cuando los criterios verificables estén satisfechos; si una prueba interactiva o una limitación del motor no puede resolverse, reportar evidencia y el mínimo paso manual necesario, sin afirmar que está superada. Mantener el historial de ensayos. Este apartado es la consigna de continuidad, no un registro de resultados nuevos.

## 10. Desarrollo funcional en la instalación local

Se consolidó la versión efectiva de Engine Lab como línea de base en `engine_lab/`. Se cotejaron rama, versión, SHA-256 del ejecutable y SHA-256 del papiro con las secciones 6 y 8. Se respaldaron y cotejaron por hash el mod y las carpetas de partidas antes de editar. El único hechizo instalado en esa revisión era la carta de control de tipo 8. La prueba propuesta de interceptación seguía pendiente.

### EXT-001 / recuperación y auditoría inicial tras interrupción de Codex

El autor recuperó `engine_lab_codex.zip` de la instalación y `Spellcraft(1).rar` del espacio de trabajo. Los 15 archivos de engine_lab coinciden byte por byte entre ambos. Se recuperaron api.lua, categories.lua, modes.lua, export_enum.lua, install_gun.lua, actions.lua y seis variantes XML, además de tests/run.py, bridge.lua, behavior.lua y el consumidor/instrumentación ext001_probe. Todos los scripts Lua recuperados pasaron comprobación sintáctica con texluac. La API v1 registra modos, adaptadores por ID de acción y ruta XML, cartas, prioridades numéricas con desempate lexicográfico, contexto por lanzamiento/shot, diagnósticos y fallback; las modalidades de ejemplo fuse (20) y drop (10) cubren chispa, chispa azul y bola de fuego. El registro de categorías continúa restringido al slot 8 validado. En un entorno local de auditoría Linux se ejecutaron los ocho casos de regresión y los nueve grupos de behavior.lua mediante LuaTeX y un cargador equivalente al de run.py, utilizando gun.lua, gun_actions.lua y archivos generados aportados por el autor; se simularon como vacíos gun_action_utils.lua, utilities.lua y gun_extra_modifiers.lua (extra_modifiers={}) por no estar disponibles. Resultado: 17/17 grupos pasaron en esa simulación parcial; no equivale a ejecutar el runner original con LuaJIT ni Noita/FFI/entidades físicas. Próximo paso: ejecutar tests/run.py sin modificaciones con LuaJIT (lupa) y el directorio completo de recursos extraídos en el PC del autor; recuperar salida antes de refactorizar. El probe in-game modifica varitas y exige marcador de copia desechable, no instalar en la partida habitual. No se alteró código del mod ni se publicaron archivos recuperados. La selección de adaptador previa a la emisión y las variantes específicas limitan la cobertura; revisar flexibilidad y semántica para rutas múltiples después de fijar la línea de base.

### EXT-001 / validación del runner original en el PC del autor — 2026-11-27

Tras instalar la dependencia Python `lupa` (el primer intento se detuvo con ModuleNotFoundError), el autor ejecutó `python .\tests\run.py "$env:USERPROFILE\AppData\LocalLow\Nolla_Games_Noita\data"` desde el espacio de trabajo de Codex. La salida aportada muestra 17/17 grupos PASS: ocho regresiones de categorías originales (LIGHT_BULLET, BLACK_HOLE_BIG, DAMAGE, BURST_2, MATERIAL_WATER, OCARINA_A, TEMPORARY_WALL, TORCH) y nueve grupos funcionales (prioridad en ambos órdenes y duplicado; multicast/modificador/aislamiento; tres helpers de trigger y ámbito hijo; permanente/fallback; reflexión; registro externo/desempate/snapshot/definiciones inválidas; error de adaptador y fallback; maná/usos; copia directa/emisiones múltiples). El mensaje `[Hestiagores] broken/LIGHT_BULLET: behavior.lua:71: test error` es el fallo de adaptador provocado por el ensayo, seguido de PASS. Resultado comunicado por el autor; valida el runner LuaJIT con recursos originales completos, no sustituye pruebas del ejecutable, FFI ni comportamiento físico. Se inspeccionó de nuevo el ZIP recuperado: actions.lua registra ENGINE_LAB_FUSE (Mecha inmóvil, prioridad 20) y ENGINE_LAB_DROP (Caída, prioridad 10), init.lua genera ambas cartas y el control una vez por partida. Próxima prueba manual: en partida desechable, varita sin mezcla, una acción por lanzamiento, comparar LIGHT_BULLET solo, cada modalidad y ambas órdenes; comprobar que Mecha inmóvil prevalece. Mantener el código intacto hasta obtener resultados. No activar el probe ni modificar guardados habituales. Los adaptadores siguen limitados a las rutas/acciones registradas y la API general de categorías al ID8; esos requisitos siguen pendientes.

### Decisión de distribución definitiva — SpellCraft

El autor establece que, una vez finalizada y validada EXT-001, el mod distribuido se llamará SpellCraft. Engine Lab conservará su papel de laboratorio experimental; no se renombrará durante las pruebas actuales. El núcleo de extensiones quedará integrado de forma modular en SpellCraft, manteniendo la API reutilizable y evitando dependencias del catálogo de hechizos. Se añade una etapa posterior de empaquetado e instalación mediante un ejecutable Windows (.exe). Nombre de instalador propuesto: SpellCraft_Setup.exe. Requisitos propuestos: detectar la instalación de Noita o permitir seleccionarla, verificar compilación compatible antes de instalar, gestionar archivos propios y actualizaciones con respaldo y recuperación, facilitar desinstalación sin afectar partidas ni otros mods, indicar explícitamente los permisos de mods necesarios para FFI, y no modificar noita.exe en disco ni distribuir archivos originales del juego. La migración de engine_lab a la ruta definitiva deberá revisar todas las referencias a recursos, scripts, identificadores persistentes y marcadores nativos, y repetir pruebas de regresión, reinicio y reanudación. El formato de paquetes, herramienta de instalación, política de versiones y migración de partidas experimentales aún no se han decidido. No se ha construido un instalador ni cambiado archivos del mod. Continúa primero la validación funcional de EXT-001.

### EXT-001 / validación funcional manual y recuperación del lanzamiento

En las primeras pruebas se utilizó ENGINE_LAB_CONTROL como objetivo de las modalidades, por lo que disparaba sin transformación; esa carta de control no es un objetivo registrado de los adaptadores actuales. Se facilitó la generación de LIGHT_BULLET, LIGHT_BULLET_TRIGGER, LIGHT_BULLET_TIMER, LIGHT_BULLET_TRIGGER_2 y FIREBALL mediante CreateItemActionEntity para evitar depender del azar. El autor informó inicialmente que las cartas generadas no disparaban incluso sin modalidades; posteriormente confirmó que todo funciona, incluyendo las chispas y la nueva categoría. Sugiere que pudo deberse a no haber iniciado una partida nueva; causa no comprobada, incidente actualmente no reproducido. Resultado manual general favorable, sin desglose independiente de cada combinación ni medición física adicional. No aplicar una corrección especulativa al sistema de lanzamiento. Próximo objetivo: ampliar la flexibilidad de los adaptadores y estudiar el registro general de categorías, preservando la línea de base de 17/17 pruebas LuaJIT y las modalidades actuales. Mantener las pruebas integrales de reinicio/reanudación, propiedades intrínsecas y compatibilidad como criterios de cierre.

### EXT-001 / etapa 7: ensayo de adaptadores XML generados durante inicialización

Se revisaron nuevamente api.lua, modes.lua e init.lua del ZIP recuperado y la definición original BULLET (gun_actions.lua, líneas 124–143, ruta data/entities/projectiles/deck/bullet.xml, maná 20). La API v1 selecciona adaptadores por ID antes de emitir y sustituye rutas en los cuatro helpers de proyectiles, por lo que todavía no admite generación arbitraria. Próximo ensayo aislado: generar durante init.lua dos XML virtuales nuevos con ModTextFileSetContent, heredando bullet.xml y reproduciendo exactamente los parámetros de las variantes existentes (gravity_y 0/850; speed_min y speed_max 0; die_on_low_velocity 0). Registrar ambas rutas para BULLET al final de modes.lua mediante register_adapter; generar la carta BULLET junto a las de diagnóstico en nueva partida. Respaldar los dos archivos antes de cambiar, cerrar completamente el proceso, probar BULLET solo y con ambos modos, conservar los adaptadores anteriores. Referencia: https://noita.wiki.gg/wiki/Modding:Utilities; la escritura virtual debe realizarse en inicialización, no durante el disparo. Se propone una prueba de generación automática para un solo proyectil, no una implementación universal; falta verificar que el cargador nativo y la validación de registro acepten los archivos virtuales nuevos. No se modifica el ejecutable ni el XML original. La prueba permanece pendiente de ejecución por el autor.

### EXT-001 / generación de adaptadores virtuales validada

El autor confirma que funciona el ensayo con BULLET y las variantes virtuales generadas mediante ModTextFileSetContent durante init.lua. Se registra como confirmación manual de viabilidad de generación y uso del recurso en Noita, sin mediciones independientes de propiedades intrínsecas ni cobertura de otros proyectiles. Siguiente diseño propuesto: generador reutilizable de adaptadores durante la inicialización, con precedencia del adaptador específico sobre el automático y fallback al lanzamiento original para casos no compatibles. Antes de implementar, recuperar los archivos efectivos del mod posteriores al ensayo y revisar el contrato de registro, orden de carga, descubrimiento de rutas y límites del sistema de archivos virtual. No asumir que toda acción o XML es automáticamente compatible ni que se puede crear un recurso durante el disparo. Mantener las 17 pruebas LuaJIT existentes como línea de base, ampliar las pruebas de generación y preservar los XML originales. No se ha implementado todavía el generador general.

### EXT-001 / etapa 7: descubrimiento automático conservador — revisión experimental

Se inspeccionó `engine_lab_current.zip` efectivo (incluye el ensayo BULLET validado). Se preparó `engine_lab_auto_adapters.zip` con cinco archivos: init.lua, files/api.lua, files/install_gun.lua, files/auto_generator.lua y files/auto_manifest.lua. El código nativo, PNG aprobado, modos y adaptadores específicos existentes se conservan. En OnModPostInit se leen las declaraciones literales related_projectiles de gun_actions.lua y los appends registrados que devuelve ModLuaFileGetAppends; no se ejecutan acciones para descubrir rutas. El generador comprueba una estructura XML conservadora: un Entity raíz, VelocityComponent y ProjectileComponent explícitos y únicos en la variante candidata, cadena Base única y acotada, sin ciclos, hijos Entity, LuaComponent ni determinados componentes de movimiento complejo; se rechazan estructuras ambiguas. No es un parser XML universal ni demuestra integridad física. Se crean variantes virtuales con los mismos cambios de movimiento de fuse/drop, nombres deterministas por ruta y comprobación de lectura tras escritura; se reutiliza BULLET previamente validado. Se publica un manifiesto virtual Lua (archivo físico vacío como respaldo). En install_gun.lua, tras cargar acciones, se registran adaptadores automáticos únicamente para cartas ACTION_TYPE_PROJECTILE con todas las rutas related_projectiles declaradas cubiertas. api.lua conserva registro específico independiente, que tiene precedencia dentro de cada modo y cuyo rechazo no activa implícitamente el automático de ese modo; las prioridades originales se mantienen. Rutas de emisión no previstas usan el XML original. No se escribe XML durante el disparo. Los modos nuevos arbitrarios todavía requieren adaptadores explícitos; esta fase automatiza los dos modos experimentales existentes. La cobertura de mods depende de metadatos literales, orden de carga y estructuras admitidas; no se afirma compatibilidad universal. Se añadió diagnóstico de conteo generado/omitido, disponibilidad de BULLET y HEAVY_BULLET, y generación de cartas BULLET_TRIGGER y HEAVY_BULLET en partida nueva. Se verificó sintaxis de los cinco Lua con texluac, integridad ZIP y pruebas simuladas con texlua de descubrimiento original/append externo, exclusión de XML complejos/incompletos, manifiesto estable, precedencia específica, prioridad, fallback, aislamiento. No se ejecutó LuaJIT original ni Noita con esta revisión. Próximo ensayo: respaldar instalación actual, cerrar Noita, extraer actualización sobre engine_lab sin eliminar archivos, nueva partida, recuperar mensajes Auto XML / Auto heavy bullet / Auto bullet variants; probar BULLET_TRIGGER con payload distinto, HEAVY_BULLET si READY y controles originales. Si falla, restaurar ZIP de línea de base. Referencia de APIs: https://noita.wiki.gg/wiki/Modding:Lua_API. Las pruebas completas y la ampliación genérica de categorías permanecen pendientes.

### EXT-001 / primera cobertura automática observada en juego

El autor informa que el generador no funciona con todos los hechizos probados, pero sí con una carta de la varita inicial obtenida por RNG, identificada tentativamente como Ráfaga rebotadora (Bouncing Burst, ID probable RUBBER_BALL; https://noita.wiki.gg/wiki/RUBBER_BALL). Es evidencia favorable de cobertura fuera de los adaptadores específicos iniciales, pendiente de confirmar el ID, la modalidad aplicada y la preservación de propiedades. No se recibieron todavía los tres mensajes de diagnóstico del generador ni los nombres/resultados de los hechizos restantes. Antes de ampliar los criterios XML, solicitar esos datos y distinguir descarte deliberado, ausencia de metadatos, fallo de registro y variante que no funciona físicamente. No se han aplicado cambios de código.

### EXT-001 / revisión visual de cobertura automática

El autor aporta grabación de 123,26 s de Noita con la revisión de adaptadores automáticos. La inspección de fotogramas confirma recogida de las cartas de diagnóstico y originales (~12–16 s), presentación de Hestiagores y su fondo, ensayos con Caída y Mecha inmóvil, Bola de fuego (~64–81 s, explosiones y daño/incendio al jugador), Rayo mágico (~90–98 s, trayectorias visibles), variantes de Rayo de chispa (~100–109 s) y Bomba (~116–123 s, explosión). No se observa un cierre inesperado del juego durante la grabación. No se ven los tres mensajes iniciales Auto XML / Auto heavy bullet / Auto bullet variants; tampoco se registra internamente qué adaptador ganó o qué ruta XML se emitió. El vídeo no permite afirmar que todas las modalidades funcionen, que el fallback sea la causa de cada trayectoria ni que se conserven todas las propiedades intrínsecas. Próxima acción: recuperar los tres mensajes de arranque en una partida nueva (captura inmediata); después instrumentar de forma optativa selección, ruta original/efectiva y razones de descarte si hace falta. No se cambió código ni se amplían filtros todavía.

### EXT-001 / diagnóstico de cobertura y herramientas externas — 2026-11-27

La captura de arranque del autor, después de desactivar Spell Lab Shugged, muestra `Auto XML: 28 generated, 165 skipped`, `Auto heavy bullet: SKIPPED`, `Auto bullet variants: READY`. Cobertura reportada por el generador: 28 de 193 entradas examinadas (14,5 %); no equivale a porcentaje de todas las cartas ni a validación física. Se requiere distinguir razones de descarte antes de flexibilizar el análisis XML. Spell Lab Shugged había mostrado un fallo de interfaz; causa no determinada, no se acredita incompatibilidad con ID8. Component Explorer informa `Couldn't find ImGui. Make sure it's installed and ABOVE Component Explorer in load order` y Noita comunica error de inicialización de component-explorer. Comprobar instalación, activación, permisos y orden de NoitaDearImGui antes de investigar interacción con Engine Lab. Herramientas externas de desarrollo solamente, no dependencias de distribución. Referencia: https://noita.wiki.gg/wiki/Mod:Component_Explorer. El autor decide continuar en ChatGPT mientras no disponga de cuota Codex. No se modificó código del mod.

### EXT-001 / herramientas de desarrollo y edición libre de varitas

El autor corrigió el orden de carga a Dear ImGui Main, Component Explorer y Engine Lab. La captura posterior muestra CE View y no presenta los errores anteriores de inicialización; la inspección efectiva de componentes aún no se ha ensayado. El generador sigue reportando 28 generados, 165 descartados, HEAVY_BULLET SKIPPED y BULLET READY. El autor prefiere integrar las utilidades de laboratorio en SpellCraft en lugar de depender de mods ajenos. Primera utilidad propuesta: otorgar la ventaja original EDIT_WANDS_EVERYWHERE al aparecer el jugador, mediante perk_spawn y perk_pickup, evitando repetirla si existe PERK_PICKED_EDIT_WANDS_EVERYWHERE. Añadir un envoltorio de OnPlayerSpawned al final de init.lua, preservando el callback existente. Respaldar antes de editar, usar una partida experimental y verificar edición y reanudación. Se propone convertirla posteriormente en opción configurable del laboratorio; no se decide aún que sea una regla permanente del juego normal. Referencia: https://noita.wiki.gg/wiki/Modding:Making_a_custom_perk. Implementación local y pruebas pendientes; no se cambia el código de Hestiagores ni se requiere un mod externo para editar varitas.

### Laboratorio SpellCraft / edición libre validada y continuación de EXT-001

El autor confirma que funciona la utilidad propia de edición libre de varitas. No se ha comprobado por separado la reanudación ni la futura opción configurable. Se retoma la investigación de cobertura automática sin añadir una interfaz de diagnóstico. La revisión del auto_generator.lua distribuido confirma que eligible exige exactamente un VelocityComponent y un ProjectileComponent explícitos en el XML candidato (profundidad 1), además de comprobar la cadena Base y rechazar estructuras complejas. Se selecciona HEAVY_BULLET como caso concreto de descarte confirmado; gun_actions.lua declara y emite data/entities/projectiles/deck/bullet_heavy.xml. Próxima inspección: recuperar ese XML original y bullet.xml como referencia de la adaptación BULLET previamente validada, seguir las referencias Base necesarias y determinar la condición concreta de descarte antes de modificar filtros. No se modifica el código en este paso.

### EXT-001 / comparación de BULLET y HEAVY_BULLET

El autor aporta los XML originales bullet.xml y bullet_heavy.xml completos. Ambos declaran un Base hacia data/entities/base_projectile.xml, con un VelocityComponent dentro de Base y un ProjectileComponent directo en Entity. No se observan en estos dos XML hijos Entity, LuaComponent ni los componentes de movimiento excluidos por nombre en inspect. Ambos tienen gravity_y=200; bullet tiene damage=0.40, mass=0.07 y speed_min/max=600/650; heavy tiene damage=0.51, mass=0.08 y speed_min/max=600/750. Se reabrió el auto_generator.lua del paquete distribuido: inspect admite explícitamente componentes directos o dentro de Base, y eligible recorre todos los archivos de la cadena de herencia. BULLET omite eligible si existen las variantes virtuales de la prueba anterior. Por tanto, el éxito de BULLET no acredita que supere los filtros del generador. Hipótesis a comprobar: rechazo en base_projectile.xml compartido; aún no se dispone de su contenido. Solicitar ese XML original antes de flexibilizar filtros. No se modifica código en este paso.

### EXT-001 / diagnóstico puntual de HEAVY_BULLET

El autor aporta base_projectile.xml: Entity con tags teleportable_NOT,projectile; VelocityComponent con mass=0.05 y affect_physics_bodies=1; AudioComponent. Ninguno de estos elementos incumple explícitamente los filtros actuales. Se reabrió el auto_generator.lua efectivamente distribuido (SHA256 d34b4eb4cbe3165108d0c9f576ece2bcc0a9fce1a702105428732ea6e71341a2), y gun_actions.lua confirma la declaración literal de bullet_heavy.xml y su emisión. La causa exacta sigue sin establecerse. Se preparó una versión diagnóstica puntual de auto_generator.lua que conserva las condiciones de elegibilidad y añade heavy_reason al resumen: NOT DISCOVERED, READ FAILED con ruta, XML REJECTED con ruta, COMPONENT COUNT, BASE CYCLE/DEPTH LIMIT, WRITE FAILED por modalidad, HASH COLLISION o READY. Se propone añadir una sola línea GamePrint al init.lua vigente, sin reemplazar la utilidad de edición de varitas. El mock previamente recuperado pasa ambas agrupaciones (generación/descubrimiento/exclusiones/manifiesto estable y prioridad/preferencia/fallback/aislamiento) con el nuevo generador en texlua. No se ha ejecutado esta revisión en Noita ni determinado cuál es el motivo real; no se flexibilizan filtros ni se adopta un sistema de diagnóstico completo.

### EXT-001 / corrección de BOM y diagnóstico estructural detallado

El autor confirma mediante captura que la versión diagnóstica anterior reporta `XML REJECTED: data/entities/projectiles/deck/bullet_heavy.xml`, 28 generados y 165 descartados; BULLET READY, edición de varitas y CE View presentes. Se inspeccionó el archivo diagnóstico efectivamente distribuido y se identificó un defecto reproducible: inspect() trata un BOM UTF-8 inicial (EF BB BF) como texto no permitido. Se preparó engine_lab_xml_fix/files/auto_generator.lua, que elimina exclusivamente ese prefijo válido antes del análisis y añade razones detalladas a cada rechazo estructural (bytes de texto inesperado, etiqueta de cierre, raíz, componentes desactivados/complejos/duplicados/anidados, Base ambiguo o inválido, XML incompleto). No se flexibilizaron los filtros de física ni se cambiaron API, init.lua o adaptadores. Verificación: texluac -p OK; mock original supera los dos grupos de generación y comportamiento; el mismo mock con BOM introducido en el XML simulado de HEAVY_BULLET falla con la versión anterior (1 generado, 3 descartados) y pasa con la nueva (2 generados, 2 descartados). Esto acredita el defecto y la corrección en simulación, no que el archivo real contenga BOM. Próxima prueba: respaldar y sustituir únicamente auto_generator.lua con Noita cerrado, iniciar partida nueva y recuperar los conteos y el mensaje Auto heavy reason. Si READY, validar lanzamiento con ambas modalidades; si rechazado, usar la nueva razón para continuar. No se ha ejecutado esta revisión en Noita.

### EXT-001 / rechazo estructural localizado

La captura del autor tras instalar la revisión de BOM y diagnóstico detallado muestra 28 generados, 165 descartados y `Auto heavy reason: XML REJECTED: DISABLED OR REMOVED config_explosion @ data/entities/projectiles/deck/bullet_heavy.xml`. BULLET READY, CE View y edición libre siguen presentes. El XML original aportado declara light_enabled="0" dentro de config_explosion, sin un atributo explícito _enabled=0 ni _remove en esa estructura. Hipótesis prioritaria: el detector de atributos confunde un sufijo como light_enabled con _enabled; verificar el patrón exacto de inspect y reproducirlo antes de corregirlo. El resultado no acredita que el BOM fuera la causa del rechazo real. No se modificó código en este paso.

### EXT-001 / corrección de falsos positivos de atributos XML

Se inspeccionó la versión efectiva engine_lab_xml_fix/files/auto_generator.lua. Se reprodujo en texlua el rechazo `DISABLED OR REMOVED config_explosion` con un fixture reducido que reproduce la estructura de HEAVY_BULLET y light_enabled="0": el patrón `_enabled` coincidía con el sufijo y la búsqueda de `_remove_from_base` también era indiscriminada. Se sustituyó por un lector conservador de nombres completos y valores entre comillas, compatible con nombres con puntos, guiones y dos puntos; rechaza atributos duplicados o mal formados. Se comprueba exclusivamente attrs._enabled == "0" y la presencia de attrs._remove_from_base; Base usa attrs.file en lugar de buscar un sufijo. Se mantienen los filtros de movimiento, el tratamiento BOM, límites de herencia y el resto del generador. Resultado: texluac -p OK; reproducción anterior confirmada; 12/12 casos específicos nuevos PASS (atributos de explosión, comillas simples, texto dentro de valores, sufijos, flags reales, componente complejo, Base exacto, Base sin file, duplicados y BOM); los dos grupos de auto_adapter_mock.lua también PASS en texlua. Archivo de entrega engine_lab_attribute_fix/files/auto_generator.lua SHA256 45f82760d7bdf0482e8607ede7c16337c05c7b07c0ac4a85fc64495d110529cd. No se ejecutó Noita ni se midió nueva cobertura real. El lector no es un parser XML general; conserva las limitaciones del reconocimiento de etiquetas. Próximo ensayo: sustituir únicamente auto_generator.lua, iniciar una partida nueva con proceso reiniciado y observar conteos y heavy_reason; si READY, comprobar HEAVY_BULLET solo y con las dos modalidades. No se modifica init.lua, API, recursos originales ni ejecutable.

### EXT-001 / validación de corrección de atributos y varita de laboratorio

El autor confirma que tras instalar la corrección del lector de atributos funcionan todos los hechizos que pudo probar excepto uno identificado tentativamente como «Zap». No se dispone aún del ID exacto, motivo de descarte, conteos actualizados ni medición de propiedades; no se declara compatibilidad universal. Se deja Zap como caso pendiente de identificación y diagnóstico. El autor solicita que la varita inicial tenga 26 espacios y maná infinito para facilitar pruebas. Se propone envolver el callback OnPlayerSpawned existente, localizar inventory_quick y la varita del primer espacio (inventory_slot 0,0; AbilityComponent con use_gun_script), asignar gun_config.deck_capacity=26, mana_max, mana y mana_charge_speed=1000000 (maná prácticamente ilimitado), shuffle_deck_when_empty=false y actions_per_round=1 para ensayos reproducibles. Se preservan cartas, tiempos de lanzamiento y recarga, otras varitas y demás callbacks; bandera de partida independiente tras aplicar. Respaldar init.lua antes de añadir el bloque. Referencias: https://noita.wiki.gg/wiki/Modding:Lua_API y https://noita.wiki.gg/wiki/Documentation:AbilityComponent. Se trata de una utilidad experimental del laboratorio, no de un cambio global en las reglas del juego. La implementación local y su verificación en Noita siguen pendientes; no se ha modificado el generador en este paso.

### EXT-001 / observaciones sobre modalidades e identidad intrínseca

El autor informa que TNT, Bomba, Orbe de energía y casi todos los agujeros negros que pudo probar no muestran transformación visible con las modalidades experimentales; la prueba restante de agujero negro no se completó por muerte del personaje. El autor considera coherente que un hechizo conserve mecanismos de movimiento, masa, física o teletransporte inherentes a su identidad cuando la modalidad no los modifica expresamente. Se registra como criterio de diseño: compatibilidad específica entre modalidad y hechizo, no obligación de que todas las modalidades produzcan el mismo efecto sobre todos los hechizos. Distinguir un rechazo del generador, ausencia de adaptador y una adaptación aplicada sin efecto físico visible antes de clasificar la incompatibilidad. No considerar masa, scripts o física especial automáticamente incompatibles con toda modalidad; preservar fallback original y permitir adaptadores específicos o nuevas modalidades. Próximo diagnóstico propuesto: obtener razones de selección/descarte de los casos observados y contrastar con sus XML/componentes; no ampliar filtros indiscriminadamente. No se ha confirmado la causa técnica de ninguno de estos casos, ni la cobertura actualizada ni la configuración de la varita de 26 espacios por separado. No se modificó código del mod.

### EXT-001 / migración de Engine Lab a SpellCraft

Se recuperó el ZIP de la instalación activa aportado por el autor: 17 archivos operativos y cuatro respaldos excluidos. Se migra el nombre visible y el directorio a `spellcraft/`, separando registro y backend nativo en core, API, extensión Hestiagores, cartas, laboratorio y recursos. Se conservan los IDs de cartas ENGINE_LAB_*, IDs de modalidad engine_lab.fuse/drop, marcadores nativos y banderas de partida para minimizar cambios de contrato; no se garantiza reanudación de partidas anteriores tras renombrar el mod. Las rutas de documentación previas describen el prototipo histórico; las nuevas rutas figuran en README.md. El laboratorio sigue activado durante el desarrollo. No se modifica el ejecutable original de Noita ni la lógica de elegibilidad, prioridad o emisión. Verificación local: comprobación sintáctica de todos los Lua con texluac, análisis de los XML, resolución de rutas estáticas internas y dos grupos de pruebas de tests/auto_adapter_mock.lua superados con texlua. Pendiente de prueba en Noita: iniciar una partida nueva con Engine Lab desactivado y SpellCraft activado, confirmar nombre, categoría, recursos, adaptadores y varita. Se mantiene el caso especial Zap, TNT, Bomba, Orbe de energía y agujeros negros pendiente de diagnóstico. A partir de esta migración el código fuente se mantendrá en GitHub. El historial anterior conserva el prototipo; no deben cargarse ambas versiones simultáneamente.

### Fase 1 / laboratorio: varita inicial aleatoria

El autor solicita mantener 26 espacios y maná prácticamente ilimitado, aleatorizar el resto de estadísticas y contenido, preferentemente proyectiles ilimitados, y retirar las cartas experimentales al terminar EXT-001. Se conserva la aparición separada de las cartas experimentales hasta completar la validación. Implementación en spellcraft/laboratory/player.lua: catálogo cargado de gun_actions.lua, incluyendo appends; filtra ACTION_TYPE_PROJECTILE con max_uses ausente o -1, excluye IDs ENGINE_LAB_* y duplicados; elige hasta 20 cartas distintas por semilla del juego, dejando al menos 6 espacios libres. Maná y recarga 1000000; capacidad 26; aleatorios: shuffle, 1–3 lanzamientos, recarga 12–60 frames, lanzamiento 3–30 frames, dispersión -5 a 15 grados, velocidad 0.8–1.2. Las cartas se crean y validan antes de reemplazar las originales; si falla la creación con retorno inválido se eliminan las cartas nuevas y se mantiene la varita original. Se conserva la segunda varita, la bandera de partida y los callbacks. No se cambia el núcleo Hestiagores. Verificación local: texluac -p y ambos grupos de auto_adapter_mock.lua PASS; random_wand_mock.lua PASS para selección, límites, segunda varita, reentrada y fallo de creación simulado. El blob publicado coincide con el ensayado (912a8a3c8e6656cc56126ba4a5e7b0bad0ba4f17). Pendiente validar en partida nueva real, incluidos efectos de cargar catálogo con appends, slots y RNG real. El mock no acredita recuperación de excepciones arbitrarias de la API durante la mutación. Siguiente tarea tras validar: consolidar la API de modalidades de Hestiagores. Retirar las cartas experimentales y adaptadores exclusivamente de prueba al cierre de EXT-001, conservando la infraestructura.

### Fase 1 / tarea 2: API Hestiagores v2, registro automático desacoplado

El autor confirma que la varita inicial aleatoria funciona en Noita. Se cierra la validación de esa utilidad por observación del autor. La API Hestiagores pasa a versión 2 (se mantienen las funciones y los IDs existentes); se añade `register_auto_manifest(manifest, catalog)`. El formato del manifiesto es `[original XML] = { [ID completo de modalidad] = variante XML }`. La función recorre las modalidades registradas y exige cobertura de todas las rutas declaradas en related_projectiles de cada carta ordinaria de proyectil; reutiliza las validaciones de registro de XML existentes, omite registros automáticos duplicados y devuelve contadores registered/rejected de los intentos de registro. El consumidor install_gun.lua deja de conocer fuse/drop; el generador existente emite los IDs completos engine_lab.fuse/drop. Se añade `adapter_source(mode, action_id)` con resultados specific, automatic, none, o nil/error si no existe el modo. Es información de registro, no una garantía de efecto físico ni clasificación de compatibilidad intrínseca. Los adaptadores específicos, prioridades, fallback y ámbito de emisión permanecen intactos. Un tercero puede registrar su modalidad y proporcionar un manifiesto independiente después de cargar el catálogo, sin cambiar el consumidor; la producción automática de variantes XML por modalidad sigue siendo una tarea pendiente. La implementación requiere actualizar conjuntamente API, generador y consumidor, ya que cambió el esquema del manifiesto virtual. Validación local: texluac -p de los tres archivos operativos; texlua tests/auto_adapter_mock.lua spellcraft: tres grupos PASS (generación previa, selección previa, tercera modalidad externa con cobertura completa, rechazo de XML inválido, idempotencia, prioridad y aislamiento); texlua tests/random_wand_mock.lua spellcraft: dos grupos PASS. Los cuatro blobs publicados en la rama de integración coinciden con los ensayados. Pendiente: comprobación real con Mecha inmóvil, Caída, proyectiles compatibles y fallback. No se añaden cartas al juego, no se cambia el backend nativo y no se declara resuelta la preservación universal de propiedades intrínsecas. Siguiente paso tras validación: desacoplar las reglas de generación XML de las dos modalidades de prueba.
