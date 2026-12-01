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

### Fase 1 / tarea 3: reglas de generación independientes

El generador deja de contener los IDs y valores particulares de Mecha inmóvil y Caída. La instancia se configura en init.lua mediante extensions/hestiagores/generation_rules.lua, que también prepara las variantes BULLET ya validadas y traduce el resumen a los indicadores históricos del laboratorio. Contrato del generador en el contexto de inicialización: register_rule(id, overrides, options) acepta campos numéricos finitos permitidos (VelocityComponent.gravity_y; ProjectileComponent.speed_min, speed_max y die_on_low_velocity, este último 0/1), con copia de la configuración y rechazo de IDs duplicados; options.accepts(path) es un predicado opcional de elegibilidad adicional por modalidad (true explícito), protegido por pcall; options.reuse mapea XML originales a variantes previamente revisadas por el autor de la regla (se verifica su Base directo, no se certifica automáticamente su semántica). build_variant(id,path) construye XML de herencia, sin certificar elegibilidad. generate() conserva el filtro estructural común y genera un manifiesto independiente por modalidad; los nombres se derivan de los IDs completos y rutas, con detección de colisiones. Un rechazo o fallo de escritura/predicado en una modalidad no elimina las variantes válidas de otras modalidades. El resumen incluye paths[original][mode] con estados READY, REUSED o motivo de descarte; generated cuenta rutas con alguna variante nueva, reused cuenta rutas exclusivamente reutilizadas, skipped cuenta rutas sin variantes. Los conteos no equivalen a número de hechizos ni certifican comportamiento físico. La excepción BULLET y los valores de las dos reglas existentes se conservan. El consumidor de manifiestos y la API v2 no cambian. No se amplían aún los campos/componentes permitidos ni se publica un hook de registro automático para otros mods en el contexto real de inicialización; las reglas nuevas pueden integrarse en la configuración y los adaptadores específicos siguen disponibles. Pruebas locales con texluac -p en los tres archivos operativos modificados y texlua tests/auto_adapter_mock.lua spellcraft: cuatro grupos PASS, incluidas una tercera modalidad con generación independiente y ejecución simulada, rechazo de campos de daño y NaN, duplicados, predicado fallido, fallo de escritura aislado, rechazo por modalidad y conservación de las pruebas previas. Los cuatro blobs publicados coinciden con los ensayados. No se ha ejecutado esta revisión en Noita. Se recomienda partida nueva por el cambio de nombres de recursos virtuales; validar las dos modalidades existentes, BULLET/HEAVY_BULLET, fallback y varita inicial. El ensayo real de la revisión anterior de API v2 no fue confirmado explícitamente por el autor; verificar ambas revisiones juntas. Siguiente tarea: formalizar la compatibilidad por modalidad y hechizo.

### Fase 1 / tarea 4: compatibilidad por modalidad y hechizo (API v3)

Se mantienen los contratos anteriores y se añade declare_compatibility(mode, action_id, status, reason), con declaración única por pareja y motivo no vacío. Estados semánticos: compatible (requiere adaptador registrado), partial (requiere adaptador específico), incompatible (veto explícito, puede declararse antes o después del registro). Sin declaración el estado es unknown, incluso si existe un adaptador; esto no impide los intentos de adaptación existentes. compatibility(mode, action_id) devuelve una copia con status, reason, source, automatic_status, conditional y can_attempt. can_attempt significa que existe adaptador no vetado, no garantiza ejecución ni efecto físico. La información técnica distingue registered, declared_incompatible, not_ordinary_projectile, no_declared_paths, invalid_declared_path, missing_variant, invalid_variant y not_evaluated; missing_variant no significa incompatibilidad intrínseca y no expone todavía el motivo XML detallado de la fase de generación. La carga de un manifiesto ajeno no sobrescribe el estado técnico anterior de una modalidad que no figura en dicho manifiesto. Un veto excluye la modalidad de la selección y del registro automático posterior; otra modalidad compatible puede ganar aunque tenga menor prioridad. La adaptación parcial permite conservar emisiones no mapeadas; los predicados de aceptación mantienen su comportamiento. Los estados compatible/partial son declaraciones del autor, no certificaciones físicas del motor. No se clasifican aún Zap, TNT, Bomba, Orbe de energía ni agujeros negros: faltan pruebas y motivos concretos por pareja. No se modifica el generador, el backend nativo ni los hechizos experimentales. Verificación local: texluac -p para API y mock, cinco grupos PASS en texlua tests/auto_adapter_mock.lua spellcraft; se reprodujo y corrigió durante el ensayo la pérdida de un estado de rechazo al cargar otro manifiesto. Blobs ensayados y publicados coinciden: API 8bee9429f75042c28387637396c445cb85c7a9f3, mock 5dc13dde7c70d6910e8de0b37a7531aa6129a12b. Falta validación real de esta revisión y de las dos revisiones arquitectónicas previas, no confirmada explícitamente por el autor. Siguiente tarea: validación integral (interacciones originales, motivos por caso, estabilidad), seguida de documentación definitiva y retirada de cartas experimentales cuando ya no sean necesarias.

### Fase 1 / tarea 5: validación integral de la capa Lua

Se reejecutó texlua tests/auto_adapter_mock.lua spellcraft con API v3 y generador de reglas independientes: cinco grupos PASS. Se añadió tests/vanilla_gun_integration.lua (blob 39043a352d5a55f16f2fc22a55e2ad9f54a5821d, commit c412164913f7f73c89986a40535afc500d8718d8), ejecutable con `texlua tests/vanilla_gun_integration.lua spellcraft <directorio de scripts originales gun>`. Utiliza los archivos originales del juego aportados por el autor (gun.lua SHA256 30b1cfae774978950ce4a8b595d98e7475799689df42ff2d165ccb6257b3b96c; gun_actions.lua SHA256 09a034b16fbacbe330b76f47bf66a05919d8d3301c1030263851ab95b5c8c532; gun_enums.lua y tres *_generated.lua). No se publican archivos originales de Noita. Las llamadas nativas se simulan; se omiten los tres auxiliares no disponibles y se utiliza un XML fixture para HEAVY_BULLET. Se comparan ocho representantes de categorías originales antes y después de instalar los hooks: LIGHT_BULLET, BOMB_DETONATOR, DAMAGE, BURST_2, SOILBALL, OCARINA_A, TEMPORARY_WALL y TORCH (con cartas auxiliares según el caso). Los cinco grupos del ensayo de integración pasan: comportamiento original de representantes, modalidades y prioridades en ambos órdenes, adaptación automática de HEAVY_BULLET y reutilización BULLET, modificador de daño y multicast, activadores por impacto, tiempo, doble, anidado y muerte con fallback, usos limitados, modalidad permanente, maná insuficiente y reflexión. Los blobs de API, generador, reglas, consumidor, modos y cartas usados coinciden con las versiones publicadas. No se modifica el código ejecutado por el mod. El conteo generado=1 skipped=192 reused=1 corresponde exclusivamente a los XML disponibles en el fixture, no al juego real. No se acredita física de entidades, backend nativo, interacción con otros mods, ni todos los hechizos de las ocho categorías por este ensayo. La validación física de las revisiones de API v2, reglas independientes y API v3 sigue pendiente. Prueba real recomendada: partida nueva con main actualizado y una varita sin mezcla/cast 1, comprobar Mecha inmóvil y Caída con LIGHT_BULLET y HEAVY_BULLET; ambas prioridades en ambos órdenes; trigger/timer, daño, multicast si se dispone de cartas; fallback con BOMB/BLACK_HOLE si se dispone; comprobar mensajes de inicio y reanudación. No clasificar las excepciones como incompatibles sin evidencia. Mantener las cartas experimentales hasta recibir la validación real.

### Fase 1 / tarea 5: validación física confirmada por el autor

El autor remite los ocho resultados solicitados, todos correctos: Mecha inmóvil + Chispa; Caída + Chispa; Mecha inmóvil + Caída + Chispa; Caída + Mecha inmóvil + Chispa; Mecha inmóvil + Proyectil pesado; Mecha inmóvil + Modificador de daño + Chispa; Mecha inmóvil + Chispa con temporizador + Proyectil; Mecha inmóvil + Bomba (fallback original). Se registra 8/8 como validación física reportada por el autor de los casos solicitados, junto a las regresiones y pruebas de integración Lua previas. No se dispone de mediciones independientes, verificación exhaustiva de todas las cartas, prueba de reanudación de esta revisión ni confirmación de compatibilidad con todos los mods. No se cambia la clasificación semántica de las excepciones restantes. Se considera superado el criterio funcional de la tarea 5 para los casos probados. Próximo paso: documentar el contrato público de la API v3 y separar/retirar del catálogo activo las cartas experimentales y sus recursos exclusivos, conservando los casos de prueba reproducibles y la infraestructura genérica; verificar que el núcleo no dependa de ellas y repetir regresiones antes del cierre de EXT-001. No se modifica código operativo en este commit.

### Fase 1 / tareas de cierre: documentación y retirada de cartas experimentales

Tras la validación física 8/8 del autor, se retiran del catálogo activo ENGINE_LAB_CONTROL, ENGINE_LAB_FUSE y ENGINE_LAB_DROP, sus dos registros de modalidad, reglas de generación, excepción BULLET y seis variantes XML exclusivas. Se conservan los nueve archivos originales como fixtures fuera de la carpeta instalable, en tests/fixtures/hestiagores/, sin cambiar sus contenidos. Los puntos de entrada de catálogo, modalidades y reglas quedan preparados para contenido de producción; no se registra ninguna modalidad por defecto. El generador evita escanear el catálogo si no tiene reglas y escribe un manifiesto vacío. El laboratorio conserva su varita inicial y edición libre, deja de crear cartas predeterminadas en el suelo y muestra solo un resumen genérico de generación. Se mantiene la API v3, el registro nativo, sus recursos gráficos y el consumidor. Se documenta el contrato público en docs/HESTIAGORES_API.md, incluyendo límites y orden de carga, y se actualiza README.md. Verificación local real: texluac -p de todos los Lua de la copia de trabajo; seis grupos PASS en texlua tests/auto_adapter_mock.lua spellcraft, incluidos manifiesto vacío, regresiones y tercera modalidad; seis grupos PASS en texlua tests/vanilla_gun_integration.lua spellcraft <scripts originales>, incluida comparación de las ocho categorías sin cartas experimentales y regresiones al montar los fixtures. La integración simula llamadas nativas. No se ha ejecutado esta revisión en Noita: probar una partida nueva, ausencia de cartas experimentales en el suelo, varita inicial, edición libre y lanzamiento de hechizos originales. No cargar partidas que contengan IDs retirados. La categoría Hestiagores sigue registrada pero no habrá cartas propias para mostrarla hasta implementar contenido real. Cierre físico final pendiente. Registro de reglas automáticas de terceros desde un contexto independiente y ampliación general de categorías nativas corresponden a tareas posteriores; no se presentan como capacidades terminadas.

Verificación final de publicación: se detectó que la copia local inicial de player.lua era anterior a la varita aleatoria. Se reconstruyó el archivo de la rama de integración a partir del blob actual (a43493f42416b07f0c1decb4d26ccd4f43fc9988), con coincidencia exacta. Se ejecutó la prueba random_wand_mock.lua publicada (ef9049c3fd02da720daf333f0bb48044211ea4ff): ambos grupos PASS. Se repitió la comprobación sintáctica y los otros dos ensayos: 6+6 grupos PASS. Se preserva la lógica de la varita aleatoria publicada; no se promueve la copia obsoleta. En total 14 grupos PASS; pendiente el ensayo de cierre en Noita.

### Pluma angelical / prototipo 1 de activación diferida

Diseño aprobado por el autor: Hestiagores SPELLCRAFT_ANGELIC_FEATHER; coloca una pluma en el objetivo, jugador o criatura sin distinción de bando activa el hechizo asociado en su dirección de desplazamiento, con +40% de movimiento durante 5 s, renovable no acumulable; máximo 3 simultáneas por lanzador, la cuarta sustituye a la más antigua sin disparar el hechizo, permanencia hasta consumo/sustitución. Coste definitivo pendiente. Se desarrolla primero una prueba aislada del portador nativo de expiración: carta temporal tipo 8 que llama add_projectile_trigger_death(carrier,1), XML sin daño ni colisiones y script de entidad que coloca el portador en la posición del cursor durante su primera actualización válida, selecciona candidato móvil con modelo de daño y hitbox a <=10 px, entre etiquetas player_unit/enemy/hittable, y solicita expiración tras darle velocidad direccional. Si coinciden candidatos elige el más próximo, con desempate por ID. De momento ignora activadores estacionarios porque carecen de dirección y usa el icono de Chispa como marcador visual; la velocidad de 200 del portador es un valor de ensayo, no la velocidad del proyectil final. Se entrega una carta de prueba cerca del jugador. No se afirma que la expiración desde Lua libere el payload correctamente hasta ensayarlo en Noita. Pendientes: cancelación silenciosa del portador y límite de 3, bonificación exacta y renovación, contacto de entidades con locomoción no cubierta, arte, integración en resolución de prioridades de API y alcance de modificadores anteriores a la carta. El prototipo no sustituye la API v3 y vive en rama angelic-feather-prototype; main permanece intacta. Verificación local real: cuatro grupos PASS en feather_probe_mock.lua, seis en auto_adapter_mock.lua, dos en random_wand_mock.lua, siete en vanilla_gun_integration.lua con los scripts originales disponibles y llamadas nativas simuladas (incluida construcción de payload de Chispa con y sin DAMAGE, coste de maná conservado). Sintaxis Lua y XML bien formado comprobados. Prueba física requerida: partida nueva, varita sin mezcla, 1 lanzamiento, carta seguida de Chispa, apuntar a suelo accesible a distancia y atravesar marcador desde izquierda y derecha; observar si permanece, mensaje de contacto y salida del proyectil una sola vez en dirección correcta. Probar una criatura si se dispone de ella. No se ha validado físicamente el comportamiento del portador.

### Pluma angelical / validación física del portador y corrección visual

El autor confirma que el prototipo funciona, incluyendo bombas y TNT, y que la única anomalía observada es la permanencia del icono de Chispa en el mapa después del contacto. Esto aporta evidencia de que la compatibilidad es por modalidad y no una propiedad universal del hechizo. No se ha confirmado una prueba de agujero negro con Pluma angelical ni la causa exacta de su falta de adaptación con las modalidades anteriores. Se deshabilitan exclusivamente los SpriteComponent del portador al activar el contacto; se conservan el estado de activación única, la dirección y la expiración nativa que libera el payload. No se fuerza EntityKill ni se cambia la lógica de disparo ya validada. La corrección es visual; aún no se acredita la destrucción física del portador ni la ausencia de entidades residuales. Verificación local con texluac -p y texlua tests/feather_probe_mock.lua spellcraft: 4 grupos PASS, incluidos marcador visible antes y oculto después del contacto, activación única y dirección. Los blobs publicados coinciden con los ensayados. Pendiente confirmar desaparición del marcador en Noita, luego implementar bonificación de velocidad y límite de tres plumas con cancelación silenciosa.

### Pluma angelical / prototipo 2: bonificación temporal de movimiento

El autor confirma que el marcador desaparece al contacto. Se implementa la bonificación local de +40% (factor 1.4) durante 300 fotogramas de simulación, equivalentes a 5 s a 60 FPS. speed.lua aplica el multiplicador a los campos no nulos y accesibles run_velocity, velocity_min_x/max_x, fly_velocity_x, fly_speed_max_up/down de CharacterPlatformingComponent; no cambia magic numbers globales, gravedad, daño ni velocidad del proyectil asociado. Un hijo speed_effect.xml conserva en VariableStorageComponent la fecha de expiración y los valores originales y escritos; speed_tick.lua comprueba expiración y restaura campos que siguen con el valor aplicado, respetando modificaciones externas posteriores. Otro contacto renueva el plazo sin multiplicar nuevamente. No se modifica la activación nativa validada y el fallo del efecto no interrumpe el payload. Se admite el jugador y criaturas con locomoción CharacterPlatformingComponent; locomociones especiales sin ese componente todavía no reciben el beneficio y conservan el disparo. No se garantiza que todas las magnitudes físicas reales se multipliquen exactamente por 1.4 ni la persistencia frente a transformaciones, efectos externos, descarga de entidades o partidas guardadas; falta validación real. Pruebas locales: texluac -p y XML bien formado; 23/23 grupos PASS (4 speed, 4 contacto, 6 API, 2 varita, 7 integración original con llamadas nativas simuladas). Blobs publicados comprobados contra los ensayados. Pendiente prueba física de duración, renovación y restauración en jugador y criaturas; luego límite de tres plumas y cancelación silenciosa. main permanece sin cambios.

### Pluma angelical / prototipo 3: capacidad y ajuste de varita inicial

El autor confirma que funciona la bonificación de movimiento del prototipo 2; no especifica mediciones ni pruebas por especie. Se implementa un límite de tres portadores activos por lanzador entre las entidades accesibles mediante EntityGetWithTag. Se registra el fotograma de colocación y se desempata por ID de entidad. Una nueva pluma cancela las más antiguas sobrantes: cambia su estado a 3, oculta el marcador, deshabilita y retira ProjectileComponent, y el script destruye la entidad únicamente cuando el componente ya no está presente. No se utiliza la expiración de contacto para cancelar. No está verificado que la eliminación del componente nativo nunca libere el payload, ni el límite entre regiones descargadas; hace falta prueba física. Las plumas consumidas no cuentan. Se mantiene sin cambios la bonificación y el disparo direccional.

Por solicitud del autor, la primera varita se inicia con exactamente un proyectil aleatorio de usos ilimitados, conserva los rangos de estadísticas y sus 26 ranuras, y recibe el nombre literal For Azeroth (AbilityComponent.ui_name e ItemComponent.item_name/always_use_item_name_in_ui). No se cambia la segunda varita, ni se modifica una partida ya configurada. La visualización del nombre necesita confirmación en juego.

Pruebas ejecutadas localmente en /mnt/data/sc_feather: texluac -p de los cuatro Lua modificados, texlua tests/random_wand_mock.lua spellcraft (2 PASS), feather_probe_mock.lua (5 PASS), feather_speed_mock.lua (4 PASS), auto_adapter_mock.lua (6 PASS), vanilla_gun_integration.lua spellcraft /mnt/data (7 PASS, llamadas nativas simuladas). Total 24/24 grupos. Los cuatro blobs publicados coinciden exactamente con los ensayados. Probar en partida nueva: nombre de varita, una carta inicial, estadísticas; colocar cuatro plumas en lugares distintos y verificar desaparición de la primera sin emitir su payload, consumo de una de las otras y colocación de reemplazo. Usar Chispa como payload para verificar cancelación. Pendientes: confirmación física, diseño gráfico y prioridades. Se conserva main estable.

### Pluma angelical / etapa 4: identidad gráfica

El autor confirma el funcionamiento de la revisión de capacidad y varita For Azeroth. No se atribuye a esa confirmación una prueba exhaustiva de regiones descargadas. Se incorporan dos PNG RGBA originales de 16×16 px, icon.png para la carta y feather.png para el portador, con silueta marfil/dorada y fondo transparente. Se conservan los offsets 8,8, el ID de carta, el activador, la detección, los efectos de velocidad y la cancelación. Se actualizan exclusivamente las referencias gráficas y el texto visible de la carta/portador; el nombre pasa a Pluma angelical. Coste y aparición siguen siendo provisionales (0 maná y aparición de prueba). Se ejecutaron localmente los cinco ensayos Lua: 5+4+2+6+7=24 grupos PASS; sintaxis de card.lua comprobada con texluac -p. Los PNG y los archivos modificados coinciden con los blobs locales. Falta confirmar visualización en inventario y mundo en Noita. La integración de prioridades en la API y las limitaciones de locomoción especial/carga de regiones siguen pendientes. No se modifica main.

### Pluma angelical / etapa 5: árbitro de modalidades y API v4

El autor confirma visualización de la revisión gráfica. Se incorpora register_deferred_mode como nueva estrategia genérica y se registra Pluma angelical por declare_card con prioridad provisional 30. No se cambian portador, sprites, contacto, bonificación, capacidad ni varita. El árbitro común selecciona una sola modalidad según prioridad, desempate, predicado y veto. La estrategia diferida encapsula la acción ya extraída de tipo PROJECTILE en un activador nativo de muerte mediante BeginProjectile/BeginTriggerDeath, estado hijo copiado y play_action original, sin extraer o pagar la acción dos veces. El contexto se restaura al cerrar. Candidatura por defecto para proyectiles normales, no garantía semántica de todos los hechizos. Se excluyen estáticos y materiales; se conserva fallback. Se mantienen las API XML de v3. Se documenta la API v4. Pruebas locales en /mnt/data/sc_feather_priority: texluac -p de todos los Lua, 6 grupos auto_adapter_mock, 5 feather_probe_mock, 4 feather_speed_mock, 2 random_wand_mock y 8 vanilla_gun_integration con scripts originales y llamadas nativas simuladas; total 25/25. La integración verifica profundidad de activadores, prioridad en ambos órdenes, veto, predicado rechazado, ganador XML superior, duplicación, modificador antes/después, BOMB con usos, multicast, trigger anidado, carta permanente y fallback. No se ejecutó la revisión en el motor real: validar de nuevo con Chispa, modificador, bomba y activador. La interacción de modificadores sobre el portador, ritmo de disparo, locomociones especiales y regiones descargadas no está certificada. La prioridad 30 es decisión provisional. No se añade una segunda modalidad al catálogo de producción. main sigue intacta, coste y aparición definitivos pendientes.

### Pluma angelical / cierre de implementación funcional y consolidación

El autor confirma que funciona la revisión de API v4 tras la prueba física solicitada. Se considera validado el funcionamiento de la carta en los casos ensayados y se consolida la rama de desarrollo en main. No se atribuye a esta confirmación una prueba exhaustiva de todos los proyectiles ni de combinaciones con modalidades de terceros. Se cambia For Azeroth por solicitud del autor: shuffle_deck_when_empty=false, sin modificar los rangos de estadísticas, nombre, capacidad ni la selección inicial de un proyectil aleatorio ilimitado. Solo afecta a varitas configuradas en partidas nuevas; no altera varitas existentes. Se añade aserción de no mezcla al ensayo de varita. Verificación local en /mnt/data/sc_feather_priority: todos los Lua pasan texluac -p y 25/25 grupos PASS (6 API, 5 contacto, 4 velocidad, 2 varita, 8 integración Lua original con llamadas nativas simuladas). Los dos blobs operativos/de prueba modificados coinciden con los ensayados. Se conserva el coste de maná 0 y aparición de laboratorio, pendientes de balance, para no cambiar la mecánica ya validada. Persisten las limitaciones documentadas de locomociones especiales, regiones descargadas, interacción de terceros y validación de otros hechizos. No se generaliza el backend nativo de categorías en esta revisión.

### Pluma angelical / retirada de entrega inicial y aparición natural

Por solicitud del autor se elimina por completo la creación de SPELLCRAFT_ANGELIC_FEATHER al aparecer el jugador en init.lua, incluida su bandera de prueba. Se mantienen For Azeroth y los demás componentes del laboratorio. La carta conserva tipo 8, ID, modalidad, prioridad, maná 0 y usos ilimitados. Se fijan provisionalmente spawn_level="1,2,3,4,5", spawn_probability="0.6,0.6,0.8,0.6,0.6" y price=140, siguiendo los campos de la carta DAMAGE en el gun_actions.lua original aportado. Los pesos son relativos, no porcentajes de probabilidad. No se fuerzan apariciones ni se cambian selectores nativos. Las fuentes que filtren por tipos originales podrían excluir el tipo 8; no se ha demostrado aparición física en tiendas, botín ni varitas y se requiere comprobarla antes de atribuir cobertura. Los cambios afectan a nuevas generaciones, no eliminan cartas de partidas guardadas. Pruebas locales en /mnt/data/sc_feather_priority: sintaxis de los cuatro archivos Lua modificados/nuevos y 27/27 grupos PASS (6 API, 6 pluma, 4 velocidad, 2 varita, 1 retirada de entrega inicial, 8 integración con scripts originales y llamadas nativas simuladas). Los cuatro blobs verificados coinciden con los ensayados. No se cambia la lógica de lanzamiento ni el parche nativo.

### Apoteosis / etapa 1: controlador de perk e inmunidad

Diseño acordado: perk no acumulable, aparición natural en producción, activación automática a salud positiva <=30%, forma etérea angelical 20 segundos, 60 segundos completos de cooldown después de terminar, reactivación automática si continúa bajo umbral, +10% daño sagrado y curaciones realizadas, -70% consumo de maná, -66.67% tiempo de lanzamiento y recarga, reinicio de recarga al activar, inmunidad al daño sin atravesar obstáculos. Etapa 1 implementa registro aditivo en perk_list.lua, controlador hijo con estado persistido en VariableStorageComponent, 1200/3600 frames a 60 FPS y efecto nativo PROTECTION_ALL en hijo separado, con duración finita y limpieza por etiqueta propia. No altera colisiones ni hp; no resucita ni garantiza salvar un golpe que mate antes de detectar el umbral. No se certifica todavía la cobertura de daños especiales, curación durante inmunidad, persistencia al guardar/cargar, retirada del perk ni interacción con otros efectos en motor real. Los tiempos se miden en frames de simulación, no reloj de pared. Si la protección desaparece durante la fase activa se solicita de nuevo por el plazo restante. Si la actualización llega tarde al final se conserva un cooldown completo desde la actualización. Iconos nativos de electricidad provisionales (rutas por validar). Solo en rama apotheosis-prototype se genera una copia del perk en el suelo al iniciar para ensayo, no se concede automáticamente; retirar esa ayuda antes de consolidar main. Pluma angelical y For Azeroth no cambian.

Verificación local: /mnt/data/sc_apotheosis; sintaxis de todos los Lua con texluac -p, XML nuevos bien formados; 32/32 grupos PASS (5 Apoteosis, 1 inicialización, 6 API, 6 pluma, 4 velocidad, 2 varita, 8 integración con gun original y llamadas nativas simuladas). Los ocho blobs operativos y de pruebas coinciden con los locales. Prueba física: recoger Apoteosis, bajar a 30% o menos mediante daño no letal, verificar mensajes, probar daño normal y colisiones, esperar fin a los 20 s y verificar que no se reactiva durante 60 s; si sigue bajo umbral se activa otra vez. Las bonificaciones mágicas y transformación visual todavía no están implementadas. main se mantiene intacta.

### Apoteosis / etapa 2: bonificaciones de lanzamiento

El autor confirma que funciona el prototipo de activación e inmunidad. Se añade un append de gun.lua después de Hestiagores, que consulta el controlador del lanzador en _start_shot (GetUpdatedEntityID), aplica 0.3 a costes positivos de las cartas de la sesión antes de draw_action, conserva costes negativos y restaura las cartas al cerrar el disparo o al iniciar el siguiente. La reflexión no recibe la bonificación. Al registrar el disparo raíz y al llamar StartReload se acortan los tiempos positivos a un tercio, redondeados a frames; no se modifica el tiempo de activación de proyectiles ni las estadísticas permanentes de la varita. Al iniciar la fase activa se intenta reiniciar mNextFrameUsable, mReloadNextFrameUsable y mReloadFramesLeft de las varitas de inventory_quick, sin modificar otros objetos ni temporizadores ya vencidos. Los campos nativos se protegen con pcall. No se garantiza que el motor aplique exactamente los tiempos registrados ni que acepte cada campo de reinicio hasta validación física. Tampoco se cambia un temporizador de un disparo previo al expirar. Los costes permanentes y ganancias de maná conservan las reglas originales. La inmunidad y el ciclo no se modifican. Continúan pendientes +10% daño sagrado, +10% curación, apariencia y retirada de la entrega de prueba.

Verificación local real en /mnt/data/sc_apotheosis: todos los Lua de spellcraft y tests pasan texluac -p. 35 grupos PASS: 7 Apoteosis, 6 API, 6 pluma, 4 velocidad, 1 inicio, 2 varita y 9 integración con gun.lua original y nativas simuladas. La última incluye maná disponible justo para Chispa, modificador, trigger, Pluma+Bomba, multicast, registro de tiempos y restauración fuera del efecto. Los seis blobs publicados se comparan con git hash-object de los archivos ensayados. Prueba física: usar una varita normal con maná y demora medibles (For Azeroth dificulta observar la reducción de coste), disparar antes/durante/después, comprobar cambio de varita y reinicio de recarga al activar. main permanece estable.

### Apoteosis / etapa 3: daño sagrado y curaciones nativas

El autor confirma que funciona la revisión de maná y tiempos. En el registro de cada disparo activo (raíz o hijo, incluidas cargas diferidas de Hestiagores) se agrega temporalmente damage_extra.xml a extra_entities, sin perder recursos previos y sin modificar el estado fuera de la llamada. El XML instala un LuaComponent de ejecución única en la entidad emitida. damage.lua aplica 1.1 exclusivamente a valores positivos de ProjectileComponent.damage_by_type.holy y negativos de healing; en AreaDamageComponent se multiplica damage_per_frame solo para DAMAGE_HOLY positivo o DAMAGE_HEALING negativo. Se respeta el signo, no se añade daño de un tipo ausente, no se aumenta daño de curación positivo (Antiheal), se conserva el resto de campos, y una etiqueta evita duplicar el multiplicador. La bonificación se decide al lanzamiento (snapshot): los proyectiles de un lanzamiento activo conservan sus valores al viajar, incluso si el efecto termina; las cargas diferidas conservan la marca del lanzamiento original. No se cambia la curación recibida globalmente, las resistencias ni las curaciones ajenas. La regeneración de estados como REGENERATION, las curaciones directas por scripts y fuentes no integradas en el pipeline de varitas quedan pendientes de un mecanismo explícito de atribución. No se ha demostrado todavía que la fusión nativa de extra_entities y el orden de actualización apliquen el efecto antes de todos los impactos, que los proyectiles replicados con otros propietarios respeten la atribución, ni que PROTECTION_ALL permita autocuración en todos los casos. Verificar físicamente. Referencias: https://noita.wiki.gg/wiki/Damage_Types y https://noita.wiki.gg/wiki/Documentation:_ConfigGunActionInfo.

Verificación local en /mnt/data/sc_apotheosis_damage: sintaxis de todos los Lua con texluac -p, XML nuevo bien formado y 39/39 grupos PASS (3 daño, 7 Apoteosis, 6 API, 6 pluma, 4 velocidad, 1 inicio, 2 varita, 10 integración de gun original con llamadas nativas simuladas). Se verificaron los hashes de los seis blobs contra los archivos ensayados. Se comprueba el registro nativo del recurso para LANCE_HOLY, HEAL_BULLET, REGENERATION_FIELD, modificadores, triggers y Pluma angelical; esto no constituye prueba de la regeneración del estado ni de los daños de impacto en el motor real. Pendiente comprobar Lanza sagrada y Proyectil curativo en condiciones iguales, durante y fuera de Apoteosis; luego transformación visual. main permanece intacta.

### Apoteosis / etapa 4: transformación visual

El autor confirma el funcionamiento de la revisión de daño sagrado y curación nativa, sin extender dicha confirmación a la regeneración por estados o curaciones directas por scripts. Se añade visual.xml, una entidad cosmética hija con InheritTransformComponent only_position, sprite emisivo original de alas y halo (ascension.png 48x36 RGBA) y partículas visuales (spark.png 5x5 RGBA). No se agregan materiales físicos ni colisiones. visual.lua crea la capa al inicio, la recupera durante el plazo restante si desaparece y elimina duplicados. Reduce el alpha de los SpriteComponent activos propios del jugador a 55% de su valor original, conserva un snapshot separado en el controlador y restaura solo si el valor sigue siendo el escrito por SpellCraft. No cambia animaciones, física, daño, inmunidad ni varitas. El diseño gráfico y la transparencia son decisiones provisionales de implementación visual, susceptibles de ajuste por el autor. Falta verificar alineación, capas, partículas y restauración física; no se certifica persistencia de IDs de componentes tras guardado/carga, retirada externa del controlador, ni modificaciones visuales de terceros. El controlador protege llamadas cosméticas con pcall. Icono del perk y retirada de entrega de laboratorio aún pendientes.

Verificación real en /mnt/data/sc_apotheosis_visual: todos los Lua pasan texluac -p; XML bien formado y ambos PNG RGBA verificados por Pillow. 41 grupos PASS (3 daño, 7 Apoteosis, 2 visual, 6 API, 6 pluma, 4 velocidad, 1 inicio, 2 varita y 10 integración Lua original con nativas simuladas). Se compararon los siete blobs con git hash-object de los archivos probados. Prueba física: activar el perk, caminar, levitar y cambiar dirección, observar alas, halo, partículas y translucidez, comprobar que todo desaparezca al terminar y vuelva al reactivarse. No se ejecutó el motor real. main permanece intacta.

### Apoteosis / etapa 4b: revisión artística

Por solicitud del autor, se suben las raíces de las alas seis píxeles respecto del origen anterior, buscando la altura del pecho. Se cambia la paleta de alas y halo al acento #F46036, con luces y sombras coherentes. Se introduce ascension_anim.xml y atlas de seis frames de 56x48, cuatro poses únicas, bucle de 0.72 s (0.12 s/frame), usando RectAnimation nativo; el halo no aletea. Se conserva ascension.png anterior como referencia artística, ya no se referencia desde visual.xml. La textura de partículas pasa a blanco neutro con alpha original, color inicial RGB 244/96/54, incremento RGB lineal por segundo hasta blanco y reducción alpha a cero durante 0.8 s, 2–3 partículas cada 4–7 frames, ascendentes. Duración del efecto, opacidad del jugador y reglas mecánicas permanecen intactas. La altura, ritmo y densidad son ajustes provisionales. Se verifican localmente 41/41 grupos Lua anteriores con scripts originales y nativas simuladas, sintaxis Lua, metadatos XML, dimensiones y límites de fotogramas, presencia exacta del color, ecuaciones de transición RGB y alpha. Los cuatro blobs coinciden con los archivos probados localmente en /mnt/data/sc_apotheosis_animation. Pendiente comprobar que el motor carga la animación y aplica correctamente offset, color y partículas durante el juego. Referencias de formatos: https://noita.wiki.gg/wiki/Modding:Basics y https://noita.wiki.gg/wiki/Documentation:SpriteParticleEmitterComponent. main permanece intacta.

### Apoteosis / etapa 5: iconos propios

El autor aprueba continuar tras la revisión visual de alas, halo y partículas. Se sustituyen los iconos provisionales de electricidad por dos PNG RGBA originales de 16x16, perk_ui.png y perk_world.png, con silueta etérea, alas y halo en paleta #F46036, y contorno oscuro en la variante de mundo. Se amplía la descripción del perk con los efectos de combate, indicando curación nativa. La aparición de prueba se conserva únicamente para verificar el icono en el juego antes de eliminarla. No se altera ninguna mecánica ni el estado de main. Verificación local en /mnt/data/sc_apotheosis_icon: todos los Lua pasan texluac -p; 42/42 grupos PASS (8 Apoteosis, 3 daño, 2 visual, 6 API, 6 pluma, 4 velocidad, 1 inicio, 2 varita y 10 integración original con nativas simuladas). Los cuatro blobs nuevos/modificados coinciden con los hashes locales. Pendiente inspección física de ambos iconos y legibilidad de la descripción. Luego se retirará la entrega inicial y se integrará la rama en main tras la validación.

### Apoteosis / cierre de ciclo y consolidación

El autor confirma el funcionamiento de los iconos y solicita la descripción literal «una transformación sacra que otorga un momento de seguridad. rézale a tu dios». Se modifica exclusivamente el texto de interfaz y se elimina de init.lua la aparición de prueba inicial del perk, conservando el append aditivo al catálogo nativo y el resto del laboratorio. No se alteran los efectos, gráficos, Pluma angelical ni For Azeroth. Se actualiza README.md. Las pruebas de inicio comprueban que ni Pluma angelical ni Apoteosis se entregan automáticamente y que el catálogo de perks se registra; se añade una aserción del texto exacto. Verificación real en /mnt/data/sc_apotheosis_final: todos los Lua pasan texluac -p; 43 grupos PASS (9 Apoteosis, 3 daño, 2 visual, 6 API, 6 pluma, 4 velocidad, 1 inicio, 2 varita, 10 integración Lua original con nativas simuladas). Los cuatro blobs operativos/de prueba coinciden con los ensayados. Se consolida en main tras la validación física comunicada por el autor. Persisten las limitaciones descritas: aparición natural efectiva no comprobada en el motor real, regeneración por estados y curaciones directas no integradas, cobertura no exhaustiva de inmunidades, persistencia y terceros. Se recomienda partida nueva para verificar que no aparezca la copia de prueba; no se eliminan perks ya obtenidos en partidas existentes.

### EXT-002 / Arcángel — etapa 1 (fundamentos)

Se añade API de normalización y consumo ordenado de eventos de daño v1 en spellcraft/api/damage.lua, contrato en docs/DAMAGE_API.md y diagnóstico aislado en tests/manual_damage_probe. Se documenta el diseño acordado de Arcángel, sin registro del perk ni activación de la API en producción. Se verifican 4 grupos de API y 1 grupo de diagnóstico simulado, sintaxis Lua y XML; los siete blobs coinciden con los archivos ensayados en /mnt/data/sc_archangel_stage1. La API estándar de daño no proporciona una identificación fiable del tipo en cada impacto; no hay binario exacto de Noita disponible para verificar el proveedor nativo. No se instala un hook ni se presume un offset. Se conserva main como única rama de desarrollo necesaria, sin alterar init.lua, perk_list.lua, catálogo del jugador ni mecánicas existentes. Próximo paso: analizar la compilación exacta de Noita y validar el proveedor de eventos en motor real. Consultar docs/DAMAGE_API.md.


### Arcángel / lógica aislada

Se implementa `spellcraft/perks/archangel/state.lua` con transición de carga y consumo, curación del 16% del impacto consumidor y límite de HP. `tests/archangel_mock.lua` contiene cinco grupos con el consumidor EXT-002 simulado; su ejecución mediante texlua no se verificó. Se corrige el reporte previo de PASS. Se mantiene el comportamiento existente y no se activa el perk en producción: el proveedor de eventos de daño no aparece en el árbol publicado. El autor indica que ya realizó ingeniería inversa; no se solicita repetirla. Pendientes: ejecutar pruebas escritas, controlador persistente, aura, iconos, validación de sonda, proveedor verificado, registro y prueba física. El estado operativo y el orden actualizado están en DEVELOPMENT_STATE.md.

### Arcángel / etapa 2: controlador aislado

Se incorporan controller.lua, controller.xml y tests/archangel_controller_mock.lua. Se conserva la carga en una entidad hija, se reutilizan las reglas puras y el consumidor EXT-002; la curación se limita al HP máximo, sin revivir. Se ejecutan realmente 15 grupos PASS con texlua (5 lógica, 4 API, 1 sonda, 5 controlador); hashes de los siete Lua previos cotejados, sintaxis de los Lua nuevos con texluac -p y XML bien formado. La recarga de módulo se simula; no se ha probado guardado real ni la curación en Noita. No hay integración de producción ni modificación de otros perks. Próximo paso: aura e iconos, conforme a DEVELOPMENT_STATE.md.

### Arcángel / etapa 3: aura e iconos

Se añade visual.lua y aura_tick.lua, SpriteComponent propio en controller.xml, aura.png de 40x48 y dos iconos de 16x16 (interfaz y mundo), originales con halo y alas. El aura #FEC601 respira con alpha 0.20–0.80 en 120 frames, desaparece sin carga y no altera la opacidad del jugador. Se ejecutan 3 grupos PASS de tests/archangel_visual_mock.lua con texlua, sintaxis de Lua nuevos y prueba con texluac -p, XML bien formado y dimensiones PNG verificadas. Se cotejan los blobs publicados con los archivos probados. Las 15 pruebas anteriores no se reejecutan en esta etapa. No se ha probado la apariencia en Noita; registro y proveedor permanecen inactivos. Siguiente: sonda EXT-002 en motor real.

### EXT-002 / prueba temporal en el mod principal

Por iniciativa del agente, se abandonó el procedimiento de instalación de un mod de prueba separado. El laboratorio existente de spellcraft incorpora el diagnóstico temporal con seis casos y resultados visibles en pantalla. Sin cambios de guardados requeridos, sin daño al jugador ni registro de Arcángel. Se actualiza AGENTS.md y DEVELOPMENT_STATE.md. Revisión del diff y publicación; ejecución Lua y prueba real pendientes. Retirar el hook temporal al concluir.

### EXT-002 / retirada de pruebas no solicitadas

El autor rechaza expresamente la incorporación de pruebas automáticas y diagnósticos: realizará las pruebas manualmente jugando. Se restaura init.lua y tests/natural_spawn_mock.lua a sus versiones anteriores a 020c2fe, se eliminan los tres archivos de la sonda integrada, la sonda independiente y los scripts de prueba específicos de Arcángel/EXT-002. Se conserva el código funcional de EXT-002 y Arcángel y las pruebas de funcionalidades anteriores. Las notas de pruebas previas son históricas y no constituyen comprobación real en Noita. No añadir pruebas ni instrumentación sin petición explícita. Se actualiza AGENTS.md, DEVELOPMENT_STATE.md y el contrato técnico. No se introduce ninguna nueva mecánica en esta corrección.

### EXT-002 / proveedor nativo propio — investigación de referencia

El autor autoriza implementar una extensión propia reutilizable, con Arcángel como primer consumidor. El análisis de NoitaPatcher (commit bbcc587d2f1ffe82905431b4518ba43c8f56e075) identifica TakeDamage_Impl como candidato y una ABI x86 particular, sin adoptar código ni dependencias. La máscara de tipos que expone GetDamageDetails no incluye importes efectivos desglosados. No hay firma ni estructura comprobada en la compilación objetivo. El anclaje, referencias y próximo paso están en docs/DAMAGE_API.md; el bloqueo operativo en DEVELOPMENT_STATE.md. No se modifica código funcional, no se instala un hook ni se ejecutan pruebas.
 
### EXT-002 / proveedor propio — captura de HP e integración de Arcángel

El autor entrega noita.exe; su SHA-256 coincide exactamente con la compilación registrada. El análisis estático identifica TakeDamage_Impl (RVA 0x6B9A90), el bit sagrado 0x100000, la distribución por tipos y los tres puntos de escritura de HP. Se implementa un proveedor nativo propio sin dependencia de NoitaPatcher, con verificación de firmas, cola ordenada y entrega en Lua. Arcángel se registra por append condicional en el catálogo natural únicamente al instalar el proveedor; se conservan la lógica, visual y los demás contenidos. No se ejecuta el motor, no se incorporan pruebas/diagnósticos ni se publica el binario original. Ver detalles técnicos y límites (daño combinado, overkill, entrega al final del fotograma y pérdida de cola) en docs/DAMAGE_API.md. Validación manual del autor pendiente.

### EXT-002 / Arcángel — validación manual del autor (2026-11-28)

El autor confirma «comprobe y funciona» sobre la integración publicada en cfbbfd8710fbfd442f26de3ff76a0c37d7772eda. Se considera completada esta etapa, con confirmación funcional general en Noita; no se comunicaron resultados individuales ni cobertura exhaustiva. Se conservan los límites documentados en docs/DAMAGE_API.md. No se modifica código ni se introducen pruebas. Próximo paso sujeto a instrucciones explícitas del autor.


### EXT-003 — Termodinámica / etapa 1 (2026-11-28)

El autor autoriza las ocho etapas de ingeniería inversa y extensión nativa para termodinámica numérica, exclusivamente en el mod existente y main. Se recupera la copia previamente aportada de noita.exe y se comprueba su SHA-256, idéntico al de EXT-001 y EXT-002. Análisis PE32 x86, secciones/importaciones, cadenas y desensamblado estático de referencias de propiedades térmicas y estructuras del mundo; evidencia y límites en [docs/THERMODYNAMICS.md](docs/THERMODYNAMICS.md). No se instala ningún hook, no se añade código ni se ejecuta Noita. El método histórico de laboratorio separado queda sustituido para esta extensión por la decisión expresa del autor: solo SpellCraft y main, sin mod auxiliar. Siguiente etapa: reconstruir estructuras de materiales y celdas y seguir sus referencias de uso. EXT-003 es un identificador provisional, no una capacidad disponible.


### EXT-003 / etapa 2 — reconstrucción parcial (2026-11-28)

Se vuelve a verificar SHA-256 del ejecutable aportado. RTTI confirma cuatro clases derivadas de ICellBurnable/ICell; se identifican asignaciones nativas de 104, 64, 60 y 40 bytes para sólido, líquido, gas y fuego respectivamente, stride de material de 656 bytes, puntero común a material y byte térmico de combustión. Se verifica una ruta de acceso por bloques de 512×512 y destrucción de celdas inmediata/diferida. No se confunde el byte térmico con temperatura Celsius; almacenamiento lateral nativo es preferencia provisional. Consultar docs/THERMODYNAMICS.md para evidencia, direcciones y límites. Etapa 2 en curso: completar movimiento, cambios de material y ciclo de vida diferido; sin hooks ni código nuevo.


### EXT-003 / etapa 2 — continuación y cierre de reconocimiento básico (2026-11-29)

El análisis estático del mismo noita.exe confirma intercambio de punteros en las rutas de fuego, gas y líquido, sustitución con creación de objeto y cambio de material in situ en sólido y líquido. Se identifican productores/consumidores de operaciones diferidas y rutas distintas para cuerpos rígidos Box2D. Se elige provisionalmente almacenamiento lateral por puntero y generación. Se cierra la reconstrucción básica de cuadrícula para iniciar etapa 3, sin afirmar cobertura exhaustiva de guardado/descarga, cuerpos rígidos ni ciclo de vida. Antes de instalar hooks verificar barreras, ABI, cobertura de asignación/destrucción y versionado. Evidencia y direcciones en docs/THERMODYNAMICS.md. No se modificó código funcional ni se ejecutó el juego.


### EXT-003 / etapa 3 — barreras y ABI (2026-11-29)

Se verifica el mismo SHA-256 de noita.exe y se reconstruyen las esperas por contadores atómicos de los grupos de actualización, las rutas síncrona/asíncrona y la ABI de 0x71A6B0 y 0x72ABF0. Se identifica un trabajo asíncrono relanzado antes del retorno de GridWorld, cuyo callable alcanza 0x9C0D00. Los candidatos 0x728461 y 0x71A78C no se autorizan como hooks sin comprobar sus relaciones con otros trabajos, descarga/guardado y Box2D. Etapa 3 en curso; evidencia reproducible en docs/THERMODYNAMICS.md. Sin parches ni código funcional nuevo.


### EXT-003 / etapa 3 — relación de fases y trabajos de descarga (2026-11-29)

Se confirma que 0x726340 (que contiene 0x728457) es llamado por GridWorld en 0x71A779 y que 0x71CD10 procesa todavía conversiones ordinarias y de cuerpos rígidos. Se prefiere provisionalmente la ventana 0x71A7C4, posterior a esas conversiones y previa al nuevo trabajo físico. RTTI y desensamblado identifican WorldLightAndFogUpdateJob y DeleteCellsJob/DeleteCellsPartJob; estos últimos destruyen celdas no rígidas de forma asíncrona y usan handle global 0x01207004, esperado por 0x7401E0. Falta probar desvinculación de los chunks, cobertura de vida y accesos indirectos antes de instalar un puente. Evidencia reproducible en docs/THERMODYNAMICS.md. Sin cambios funcionales ni ejecución de Noita.


### EXT-003 / etapa 3 — desvinculación y vida de celdas (2026-11-29)

Se verifica de nuevo el SHA-256 de noita.exe. En la ruta 0x740E70 el bloque se retira del índice activo mediante 0x89C3F0 (llamada 0x741959) antes de entregar su puntero a 0x740250 (0x741AB8), que programa o ejecuta destrucción. Se identifican las cuatro referencias directas al constructor ICellBurnable 0x70F450 y los cuatro destructores virtuales, incluido el tratamiento adicional de líquidos. La fase 0x71A7C4 continúa como candidata acotada. Se propone primera entrega funcional conjunta de fase y almacenamiento de temperatura, sin mutar la cuadrícula ni introducir diagnóstico. Falta cerrar cobertura de vida y concurrencia y no existe hook instalado. Detalles y límites en docs/THERMODYNAMICS.md.


### EXT-003 / etapas 3–4 — primer puente funcional acotado (2026-11-29)

Se implementa en spellcraft/extensions/thermodynamics/ el puente x86 de visita de celda y registro lateral double Celsius, integrado en init.lua. Ocho puntos comprobados estáticamente en el ejecutable exacto (constructor, cinco destructores, dos rutas de actualización). Se evita la intervención global 0x71A7C4: las solicitudes internas solo se resuelven al visitar una celda ordinaria, con memoria lateral protegida por lock nativo. Se ensambló el código y comprobó el bloque y los contextos. Sin mutación de materiales, sin fuente de calor o transferencia ni persistencia. Pendiente validación del autor, rendimiento y cobertura exhaustiva. Contrato interno y límites en docs/THERMODYNAMICS.md.


### EXT-003 / etapa 4 — perfiles térmicos de material (2026-11-29)

El autor confirma funcionamiento general de Noita con 40337bd; no se acredita instalación efectiva ni comportamiento térmico. V2 añade temperatura implícita por material (1 MiB adicional), con precedencia de override individual y sin asignar memoria por píxel que solo comparte el perfil. Configuración explícita por ID o nombre; se limpia al iniciar mundo. Se mantienen los ocho detours. Se revisaron sus bytes y se ensambló el tramo adicional; bloque y límites documentados en docs/THERMODYNAMICS.md. Reiniciar Noita al actualizar. No hay perfiles predeterminados, efectos térmicos visibles ni cambios de material; etapa 4 sigue en curso.


### EXT-003 / etapa 4 — lotes y gestión individual (2026-11-29)

V3 mantiene los ocho detours; añade clear individual, set_rect/clear_rect hasta 64×64, bitmap de posiciones atendidas y contadores de progreso/cierre parcial. Se duplica capacidad teórica individual a 131072 registros con ocho vías por bucket, manteniendo 65535 perfiles de material utilizables y 3 MiB de tablas. Se recompiló todo el fuente x86, se comprobó PE y código de visita y se cotejaron los bytes antes de publicar. Sin efectos térmicos autónomos ni cambios de materia. Compatibilidad general solo confirmada por el autor para V1; V3 pendiente de validación. Detalles en docs/THERMODYNAMICS.md. Siguiente etapa de desarrollo: transferencia térmica, preservando límites de propiedad y concurrencia.


### EXT-003 / etapa 5 — intercambio con fuente fija (2026-11-29)

V4 añade operación nativa de relajación hacia una fuente fija por celda o lote, con G, C e intervalo explícitos, preservando los ocho detours y las tablas existentes. physics.lua calcula fracción térmica, conductancia de interfaz y conducción conservativa de un par como cálculo aislado; aún no conecta pares a la cuadrícula. Se recompila el fuente x86, se revisan contextos/relocaciones y se verifica sintaxis del módulo matemático. No se ejecuta Noita ni se configuran fuentes automáticas o cambios de estado. Etapa 5 en curso; condiciones y límites en docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — contacto horizontal explícito (2026-11-29)

V5 añade intercambio conjunto de dos registros térmicos individuales de celdas horizontales visitadas por el mismo worker; verifica slots e identidades, invalida candidato en construcción/destrucción y no desreferencia el primer objeto retenido. Conserva ocho detours y reutiliza el lock; el cálculo conserva energía en aritmética exacta. No se garantiza exclusión global ni difusión autónoma; no cubre verticales, cruces de chunk, perfiles sin override ni Box2D. Se ensambló y revisó el bloque completo y verificó sintaxis del módulo matemático. Sin ejecución de Noita ni validación específica V5. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — reserva conjunta de temperaturas implícitas (2026-11-29)

V6 extiende el contacto horizontal explícito a celdas con perfiles implícitos. Calcula ambos resultados en registros temporales, reserva destinos disjuntos sin escribir y aplica cambios bajo un único lock o devuelve capacity sin alterar temperaturas. No ocupa un registro si su valor no cambia. Mantiene los ocho detours y las limitaciones de contacto muestreado; no garantiza que el material de la primera muestra permanezca sin cambios. No se introducen contactos verticales ni difusión automática. Se ensambló el tramo nuevo y se verificó su composición con el bloque V5 y los marcadores. Sin validación en juego. Detalles en docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — contactos verticales acotados (2026-11-29)

V7 añade exchange_pair_vertical para dos celdas del mismo bloque y trabajo, usando la separación de filas de 2048 bytes comprobada en el ejecutable y la reserva conjunta de V6. Nuevo detour en 0x72A150 invalida muestras de ejecuciones anteriores del mismo worker. Nueve puntos con firmas verificadas estáticamente; se ensamblaron y cotejaron los tramos nuevos y el bloque compuesto. No se garantiza exclusión global ni estabilidad del material muestreado, no hay cruces de chunk ni difusión autónoma y no se ejecutó Noita. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — perfiles físicos y contactos recurrentes (2026-11-29)

Se incorpora configuration.lua y scheduler.lua, con perfiles de temperatura, conductividad y capacidad calorífica por celda, y programación circular de fuentes y pares explícitos a través de V7. Se encadena el planificador a OnWorldInitialized y OnWorldPostUpdate. Máximo 256 perfiles y 256 contactos, una solicitud propia en curso, plazo de espera acotado y sin recuperación acumulada de tiempo. Los materiales de los contactos son parámetros declarados, no filtros nativos; la configuración vacía no genera actividad térmica. Nueve detours y código máquina sin cambios. Sintaxis de módulos nuevos comprobada; sin ejecución en Noita. Continúa etapa 5, pendiente de descubrimiento de vecinos y validación de material real. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — filtrado de materiales y descubrimiento regional (2026-11-29)

V8 identifica materiales reales, filtra fuentes/pares y añade tres detours de setters in situ verificados (doce en total). Planificador descubre contactos de regiones configuradas hasta 64×64 mediante dos lecturas y una solicitud filtrada. Un buzón, sin cruces de chunk ni difusión global. Configuración vacía. Se verificaron firmas, se ensambló y enlazó tramo nuevo y se comprobó sintaxis del planificador. Sin validación en juego; cobertura global, rendimiento y recompilación completa pendientes. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — muestreo regional y lotes nativos (2026-11-29)

V9 añade lectura de hasta 4096 IDs por solicitud y cola de hasta 64 intercambios filtrados, sucesivos dentro de visitas, con progreso, caducidad y cierre parcial. El planificador reutiliza mapas acotados y entrega lotes; no escribe desde Lua en la cuadrícula. Doce detours sin cambios y configuración vacía. Se recompiló completamente V8 (bloque idéntico al publicado) y V9, se revisaron ABI/firmas y se comprobó sintaxis del planificador. Sin validación en juego ni difusión global. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 5 — activación regional automática (2026-11-29)

Se añade al planificador activación opcional de hasta nueve ventanas cercanas a jugador vivo, con refresco cada ocho frames, reutilización de ventanas y cancelación selectiva de solicitudes salientes. Bordes compartidos con titularidad única entre ventanas automáticas del mismo chunk. Se conservan V9, doce detours y presupuestos de muestreo/lotes; configuración vacía y desactivada. Sintaxis del planificador comprobada. Se reconfirma la ruta nativa de conversión diferida y se documentan requisitos de identidad y energía para etapa 6; sin conversiones activas. Etapa 5 base acotada implementada, validación real pendiente. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — reglas numéricas y calor latente (2026-11-29)

Autor confirma compatibilidad general de 4a74be6 en juego; no validación específica de temperaturas. Se incorpora phase.lua, validación de phase_transitions y cálculo de propuestas direccionales por energía sensible/latente, con capacidad del material destino. Sin almacenamiento latente nativo ni conversión activa. Se verifica que 0x71B140 elimina origen antes de confirmar creación; se identifica 0x71B080 como candidata de inserción de objeto previamente construido, pendiente de contrato y propiedad. Sintaxis de módulos comprobada. V9 y doce detours intactos. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — calor latente nativo V10 (2026-11-29)

V10 almacena progreso latente double por identidad y registra reglas de fase nativas inmutables hasta reset. apply_energy y contactos recurrentes energy actualizan conjuntamente temperatura/progreso, o rechazan por transición requerida sin consumir la solicitud. Fuentes y pares ordinarios excluyen materiales con reglas de fase. Los doce detours se mantienen; setters invalidan progreso al cambiar material. Se compila íntegramente núcleo x86 y se cotejan fuentes y módulos Lua. Se identifican dos llamadores de inserción de objetos preexistentes, aún sin garantía para conversión. Configuración vacía; sin validación en juego, reemplazo ni conservación de reacciones nativas. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — fuentes con fase y propuestas V11 (2026-11-29)

V11 permite fuentes de temperatura fija sobre una celda con reglas de fase, con verificación de capacidad y cálculo energético aproximado por paso. Conserva progreso latente y devuelve propuesta de conversión (origen, destino, umbral, energía sobrante y sentido) sin alterar el original si se alcanza el requisito. Se mantiene bloqueo de pares con fase y exclusión de conversiones reales. Doce detours sin cambios, fuente completo ensamblado y módulos phase/scheduler comprobados por sintaxis. Se revisa transferencia de objetos preexistentes y la notificación de colocación aún pendiente de verificar. Configuración vacía, sin validación en juego. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — revalidación de propuestas V12 (2026-11-29)

V12 captura identidad y estado térmico al proponer una transición; una solicitud individual permite comparar ambos en una nueva visita y descartar discrepancias. No reserva ni convierte. El registro de reglas calcula el estado de destino con su capacidad y rechaza cruces de otro umbral sin resolver. Se documentan los efectos secundarios de retirada y notificación nativas; falta demostrar la propiedad de la sustitución y transferir estado de forma indivisible. Doce detours intactos, parche incremental ensamblado y cotejado, sin validación en Noita. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — conversión in situ de gas V13 (2026-11-29)

Primera ruta de cambio de material escrita, limitada a dos gases compatibles de tipo 2. Revalida identidad y slot, resuelve material destino por tabla nativa, verifica metadatos seleccionados y reserva override; conserva la instancia y escribe material/temperatura sin construcción/destrucción. Opt-in desactivado por defecto; no garantiza exclusión global ni nueva inicialización de color/edad. No convierte entre clases. Parche incremental ensamblado y marcadores verificados, doce detours intactos. Sin validación en juego. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — elegibilidad líquido↔gas V14 (2026-11-29)

Se añade un paso nativo de elegibilidad previa de una propuesta revalidada. Reconoce clases y coordenadas, comprueba material y excluye fuentes con asociaciones/efectos de retirada y destinos con creación condicional. Devuelve clases, sin reserva, construcción ni sustitución; no es autorización persistente. Se conserva V13 y los doce detours. Parche incremental ensamblado y cotejado. Noita sin ejecutar; sigue pendiente transacción en ventana propietaria. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — sustitución diferida líquido↔gas V15 (2026-11-29)

V15 incorpora una transacción experimental opt-in entre clases 1 y 2. Prepara el destino con fábrica nativa, revalida original y reserva override, inserta y notifica en la fase 0x71A7C4 tras consolidación y antes de programar nueva física. Conserva gas→gas; 13 detours, opciones desactivadas por defecto. Fuente V14 recompilado idéntico y V15 compilado completo, sin ejecución Windows. No se demuestra exclusión global ni reversión de efectos laterales del constructor/inserción; estado posterior incierto se distingue de conversión confirmada. Sin sólido/Box2D ni conducción con fase. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — conducción con calor latente V16 (2026-11-29)

Se añade cálculo conjunto de Q y −Q para dos materiales con reglas de fase, incluyendo progreso latente y reversión. Se reservan y escriben ambos estados bajo el lock; se rechaza el contacto completo si requiere una conversión o falla la capacidad. Pares mixtos aún excluidos; contactos regionales entre dos perfiles de fase permitidos. Conserva conversiones V15 experimentales y 13 detours. Se documentan construcción y retirada de tipo 3 vinculadas a cuerpo físico, sin habilitar fusión/solidificación. Núcleo completo ensamblado y cotejado, sin ejecución de Noita. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — conducción mixta y paso adaptativo V17 (2026-11-29)

Capacidad calorífica inmutable por material, incluidos perfiles sin fase. Pares mixtos admitidos con IDs y capacidades registrados, incluidos lotes regionales. Hasta ocho reducciones de Q al rechazar un cruce de umbral; ambos extremos reciben Q reducido y −Q, sin conversión por contacto ni garantía de completar fase. Mantiene ruta convencional, conversiones V15 experimentales y 13 detours. Núcleo completo ensamblado/cotejado, sin ejecución de Noita. Fusión/solidificación pendientes de contrato de cuerpo rígido. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — conversión in situ por conducción V18 (2026-11-29)

Con in_place_gas_conversion habilitado, un contacto puede preparar cambio gas→gas compatible de uno o ambos extremos y contabilizar calor latente y sobrante en el destino. Se revalidan IDs y se reservan los dos registros antes de escribir; se conserva backoff y Q/−Q. Sin creación o eliminación de instancia, sin pares líquido↔gas ni sólidos. Opción desactivada por defecto, 13 detours intactos, núcleo completo ensamblado y cotejado; Noita sin ejecutar. Ver docs/THERMODYNAMICS.md.


### EXT-003 / etapa 6 — carga y sustitución por conducción V19 (2026-11-29)

V19 limita Q para cargar exactamente una transición de calor latente positivo líquido↔gas en un par individual, publicando Q/−Q antes de pedir reemplazo V15 sin excedente. Un fallo previo a inserción conserva el intercambio publicado y devuelve phase_charged; reintento elegible de carga completa no vuelve a transferir energía. Sin sustituciones de lotes regionales ni cuerpos rígidos. Opciones desactivadas; trece detours intactos. Parche incremental ensamblado y cotejado, no recompilación independiente del conjunto completo ni ejecución en Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — investigación previa V20 de cuerpos rígidos (2026-11-29)

Consumidor de retirada +0x59C identificado en 0x71D020 y ruta de exclusión/reconstrucción 0x71E120→0x71D230. El consumidor precede al detour V19; desaparición de slot no demuestra actualización de cuerpo. Creación sólida vía 0x71B140 devuelve cero incluso tras invocar fábrica. Se documentan ABI, referencias, procedimiento reproducible y límites en docs/THERMODYNAMICS.md. Sin cambios funcionales; V19 continúa siendo el código vigente. Noita sin ejecutar.

### EXT-003 / etapa 6 — investigación V20, ciclo de vida y estado térmico (2026-11-29)

Se identifica destrucción ordinaria de excluidos en 0x71DFD8, reasociación de instancias en 0x71DDBD y rama de destrucción/recreación por matriz de IDs en 0x71DBAB. El hook existente de destructor invalida registros por identidad; una sustitución debe conservar el estado independientemente del puntero liberado. 0x71BD10/0x71BDB0 retorna cuerpo, no celda. Se documentan ABI, evidencia, comandos y restricciones en docs/THERMODYNAMICS.md; sin cambios funcionales ni ejecución en Noita. V19 vigente.

### EXT-003 / etapa 6 — investigación V20, retirada del último píxel (2026-11-29)

Matriz sin supervivientes deriva a virtual mundo+0x7C = 0x71C780; elimina registro, celdas y asociación, y llama a 0x9BF200, cuyo resultado no comprueba. Limpieza 0x70D260 comprueba identidad del slot. Se identifica una alternativa de inserción de líquido precreado antes de eliminar cuerpo exacto; aún no se prueba seguridad de la ventana física ni recuperación ante fallo. Método y condiciones en docs/THERMODYNAMICS.md. V19 vigente, sin cambios funcionales ni ejecución de Noita.

### EXT-003 / etapa 6 — investigación V20, ventana y callbacks (2026-11-29)

Se precisa que cell+0x18 es directamente el cuerpo; se identifican flags de física antes de 0x71A7D2, notificaciones por regiones 0x725A30 y callbacks de destrucción. Se delimita preflight 3→1 y resultado parcial sin reintento; la recuperación tras inserción y eliminación fallida sigue sin demostrarse. Método reproducible en docs/THERMODYNAMICS.md. Sin cambios funcionales; V19 vigente.

### EXT-003 / etapa 6 — preflight nativo de fusión V20 (2026-11-29)

Consulta explícita 3→1 diferida a fase de mundo, valida estado térmico, cuerpo unicelular registrado, flags y ausencia de conexiones. Estado 13 elegible sin modificar materia ni energía; escritura 3→1 sigue deshabilitada. 13 detours, parche incremental ensamblado y cotejado, sin ejecución Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — V21, corrección de preflight e aislamiento físico (2026-11-29)

Se corrige la llamada de 0x4A8F que apuntaba al interior de una instrucción (0x90C) en vez de pair_find (0x90E). Se excluyen listas físicas activas y cuerpos sin una única fixture; se documenta contrato de fallo de inserción/eliminación. Parche incremental ensamblado y cotejado, 13 detours; sigue sin habilitarse fusión efectiva ni ejecutarse Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — V22, integridad de lista y finalización dirigida (2026-11-29)

Preflight añade comprobación de enlaces inversos body+0xB4; destructor físico los usa al retirar el cuerpo. Se distingue rechazo temprano AL=0 de 0x9BF200 y retorno enmascarado de 0x71C780. Se documenta candidato de finalización dirigida sin repetir destrucción de celdas, no habilitado ni rollback demostrado. Parche incremental ensamblado y cotejado, trece detours. Sin ejecución de Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — V23, identidad lógica del cuerpo (2026-11-29)

Preflight coteja clave 64 bits del cuerpo/celda, enlace inverso y duplicados de ID en lista física. La creación nativa permite ID suministrado, por lo que no se considera generación infalible. Listener 0x610EE0 elimina por clave sin cotejar puntero asociado; falta verificar mapa y acotar callbacks para recuperación dirigida. Parche incremental ensamblado y cotejado; 13 detours, sin fusión habilitada ni ejecución en Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — V24, propiedad en mapa de listeners (2026-11-29)

Se identifica mapa de ID de 64 bits a cuerpo (+0x18 del nodo) y se añade búsqueda acotada de propiedad al preflight con callback y único listener conocidos. La retirada por ID no coteja valor; el callback de fixture puede registrar punteros en vector temporal. No se demuestra recuperación postinserción, fusión sigue deshabilitada. Próximo avance independiente en líquido↔gas. Parche incremental ensamblado y cotejado, 13 detours, sin ejecución de Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 6 — V25, reintento térmico sin aporte de energía (2026-11-29)

Se añade propuesta explícita de fase líquido/gas completamente cargada con Q=0, reutilizando captura y commit existentes; contacto opcional phase_retry. Sin cambios de materia en consulta, ni ruta sólida habilitada. Por decisión del autor se aplazan fusión/solidificación y casos no bloqueantes hasta completar la etapa 8; continuar API propia y rendimiento/estabilidad/persistencia. Parche incremental ensamblado; 13 detours, sin validación Noita. Ver docs/THERMODYNAMICS.md.

### EXT-003 / etapa 7 — API termodinámica propia v1 (2026-11-29)

Etapa 6 cerrada con alcance V25, sólidos y otros casos aplazados. API pública asíncrona Lua: cola FIFO de 64, resultados por ticket, arbitraje con contactos recurrentes, publicación y retirada por ciclo de mundo. Se conserva proveedor V25 y sus trece detours, sin modificación del bloque nativo. Solo estado Lua propietario; puente inter-VM y validación en juego pendientes. Ver docs/THERMODYNAMICS_API.md.

### EXT-003 / etapa 7 — transporte inter-VM y cierre acotado (2026-11-29)

API v1 accesible mediante puente Globals en callbacks Lua ordinarios; slots fijos, codec acotado, época, secuencia y heartbeat, único propietario del proveedor. No hay CAS ni garantía multihilo; validación en Noita pendiente. Proveedor V25 sin cambios. Etapa 7 recorrida; siguiente etapa 8. Ver docs/THERMODYNAMICS_API.md.

### EXT-003 / etapa 8.1 — presupuesto y ciclo de sesión (2026-11-29)

Reserva fija 9,535 MiB, 131072 overrides teóricos sujetos a saturación de bucket. Escaneo remoto condicionado por secuencia y heartbeat espaciado; retiro y reset del proveedor ante retroceso de frame, suspensión ante error Lua. Sin cambios nativos ni mediciones; falta persistencia por identidad de celda. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / etapa 8.2 — imagen de guardado y reconstrucción de chunk (2026-11-29)

Análisis estático del PE de referencia identifica 0x7406B0 (franjas de captura), 0x73E590 (serializador bidireccional), 0x921F10/0x921AB0 (E/S) y 0x73E950 (reconstrucción no rígida). Índice local en la misma imagen es candidato de enlace térmico; falta sincronía de snapshot, ownership y confirmación de escritura. Sin código nuevo ni persistencia habilitada. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / etapa 8.2 — checkpoint 2, sincronización en un flujo (2026-11-29)

Escritor nativo no propaga éxito inequívoco; se descarta sidecar independiente sin contrato de generación. Candidatos 0x921F71/0x921B20 para apéndice del mismo payload y marca descriptor+0xC8 publicada tras reconstrucción. Se documentan string, cursor, límites, E/S y vida asíncrona. Sin modificación de guardado, código o hooks; ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / etapa 8.2 — checkpoint 3, codec SCTHERM1 (2026-11-29)

Formato y staging Lua acotados implementados, validación íntegra de apéndice sin mutar mundo. Manifiesto exacto por nombre, CRC-32, clase y estado latente. Sin hooks nuevos ni guardado funcional; falta transferencia y ownership de imagen, compatibilidad con compresión. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / etapa 8.2 — checkpoint 4, captura nativa por fila

capture.c copia registros V25 de líquido/gas bajo try-lock, sin retener punteros; compilado ELF32-i386 sin relocaciones. Adaptador Lua convierte IDs runtime a nombres y manifiesto. No se instala ni se escribe partida: ownership de imagen y restauración pendientes. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / etapa 8.2 — restauración y cierre de alcance

restore.c reserva una imagen de registros antes de publicar overrides y energía; decode_native resuelve IDs. Compilación x86 verificada con relocación local .rodata.cst8 pendiente de enlace, sin instalación. Se identifica inserción posterior a marca de carga. Etapa 8 recorrida con persistencia incompleta y deshabilitada; revisión posterior a ocho etapas activa. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 / revisión posterior a etapa 8 — validación general y control de integridad V25 (2026-11-30)

Autor confirma compatibilidad general de 061b3f3, incluidas reacciones vanilla. Se cotejan los 84 marcadores, las 13 firmas del PE y el parche aislado V25; se añade FNV-1a de todo el bloque al instalador. Bloque nativo sin cambios; no se acredita instalación efectiva ni operaciones desactivadas. Cotejo completo de fuente pendiente. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — V26, guarda de job previo en preflight sólido

Reensamblaje independiente 0x4800–0x4F00 (seis segmentos coincidentes), guarda world+0x4F8 añadida antes de comprobar física. No se habilitan sólidos ni nuevos detours. FNV 2b502278, resto del fuente combinado pendiente de transferencia local. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — V27, propiedad del fixture

Se verifica body+0xB0 y fixture+0xC; se restringe preflight inicial a tipo de cuerpo 0 para evitar la cola del callback 0x6F8F80. La limpieza 0x70D260 solo borra slot si pertenece a la celda retirada. Fusión aún deshabilitada; falta acreditar disponibilidad de tipo 0 y finalización de retirada. FNV 791dd700, 13 detours. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — núcleo de finalización de retirada estática

La construcción 1x1 solicita cuerpo físico tipo 0 si solid_static_type>0 (material+0x1A4). solid_retirement.c distingue retirada confirmada de finalización dirigida tras 0x71C780, verifica cuerpo/ID/listener/destino térmico y limita llamada física 0x9BF200 a una única oportunidad dentro de la misma ventana. Compilación y enlace x86 verificados, sin instalación. Falta transacción y exclusividad; V27 intacto y fusión deshabilitada. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — contención de conversión incierta

Estado 14 prioritario en proveedor; planificador suspende la sesión ante conversión incierta o timeout de conversión admitida, sin reprogramar ni resetear. Cola no enviada recibe session_suspended. Fusión y persistencia siguen deshabilitadas; V27 y 13 detours intactos. Ver docs/THERMODYNAMICS_API.md y docs/THERMODYNAMICS.md.

### EXT-003 / revisión — entrega postinserción estática

solid_retirement.c añade comprobación de entrada pendiente exacta por cuerpo/celda y coordinación de retirada tras publicación. Fuente completo compilado y enlazado x86, sin instalación; falta preparación/inserción y notificación exterior y exclusividad. V27 y fusión deshabilitada intactos. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — preparación privada y reserva térmica

solid_retirement.c prepara líquido privado, calcula T desde propuesta revalidada antes y después de factoría, reserva sin publicar en grid y admite descarte previo a inserción. Modo interno 6 reservado, no despachado. Compilación y enlace x86 acreditados; .rodata requiere tratamiento de referencias absolutas. Fusión deshabilitada y V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — coordinador síncrono de fusión estática

thermal_solid_execute une preparación, inserción, retirada, notificación y resultado terminal 5/12/14; compilación y enlace x86 verificados, .text 7116 bytes sin referencias absolutas a .rodata. Sin instalación ni dispatcher; falta exclusividad y publicación del resultado, V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — construcción reproducible y sincronización

Identificado orden del llamador de física y WorldLightAndFogUpdateJob, con espera antes del retorno. Exclusividad de píxeles/streaming pendiente. tools/build_solid_retirement.py reproduce .text de 7116 bytes y manifiesto de construcción sin instalar código. V27 y configuración sin cambios. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — barreras de píxeles y streaming

Tres grupos de píxeles esperan su finalización antes de la ventana candidata. Orden de integración de carga y descarga ordinaria contrastado; identificada destrucción de celdas de bloques retirados mediante trabajos asíncronos. No se acredita exclusividad global ni independencia de pools. Avance documental, V27 intacto y fusión deshabilitada. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — DeleteCellsJob y memoria compartida

Se corrige atribución de handle 0x1207004: rastrea DeleteCellsJob (0x740820), no escritor 0x7409E0. Se acredita new/delete de MSVCR120 para celdas estudiadas y cola de asociaciones diferidas que limpia 0x7401E0 tras esperar destrucción. Guarda conservadora de inactividad aún no integrada; falta acreditar productores/reentrada. V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — dominio de la cola diferida

Inicialización global de 262144 referencias y RTTI as::Sprite/VegetationSprite identificados. El drenaje captura longitud y limpia handle antes de invocar destructores; el encolado del job precede a la publicación de handle. La doble comprobación de inactividad no acredita propiedad exclusiva. Pendiente rastrear asignación y destrucción en celdas activas, callbacks y propietario común. Avance documental, V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — asociaciones de líquidos activos y replay de píxeles

RTTI CLiquidCell e ICell, vtable GridWorld y enlace opcional VegetationSprite+0x100 verificados. Los slots +0x88/+0x8C del worker encolan altas/bajas en listas privadas y la ruta estudiada las reproduce antes de 0x71A7C4. Destrucción activa identificada con desvinculación +0x9C anterior al destructor; DeleteCellsJob usa destructor directo. Quedan identidad global del propietario, vida del sprite transferido, productores externos y reentrada. V27 intacto; fusión deshabilitada. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — transferencia de sprite y notificación regional

Objeto de desvinculación gráfico registrado por 0xDB6C20 en vector global 0x1227014/18/1C; destructor 0xDB7C90 destruye sprite poseído. Consumidor 0xDB6A10 y llamada ordinaria 0x6B3279 antes del ciclo físico identificados; otras llamadas pendientes. Singleton 0x122374C con +0x10 inicialmente nulo; igualdad con mundo candidato no acreditada. Notificación 0x718BB0→0x725A30 actualiza índice regional. Avance documental, modo 6 no publicado. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — contexto de worker y efectos de retirada 1x1

Contexto worker+0x458 asignado por 0x729EB0 en construcción/reutilización desde [scheduler+0x40]+0x10 en camino estudiado. Retirada de sólido usa accessor de coordenadas y cleanup vacío; omite notificación rectangular para 1x1. Inserción normal también puede marcar asociación del vecino superior y notifica dos coordenadas, aun con material origen+0x204 nulo. Igualdad con singleton, consumo de marca vecina y exclusividad global pendientes. Sin cambios ejecutables. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — consumidores de marca del sólido vecino

Marca asociación+0x2F consumida en 0x718EA8 y 0x73F747: llaman 0x4AD3F0(body,1), que activa bit 1 de body+0xC y reinicia +0x108 si estaba desactivado, y después limpian marca. Ciclo ordinario previo a candidato e integración de chunk posterior a programación de física identificados. La espera inicial de 0x73EED0 es condicional; exclusividad no acreditada. No suprimir marca ni forzar activación. V27 intacto, fusión deshabilitada. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — espera condicional de integración de chunks

Descriptor+0xA4/A8 recorre registros de cuerpo de 0x70 bytes; +0xB0/B4 recorre registros de unión de 0x88 bytes. Si ambos vacíos se omite espera y reconstrucción de cuerpos, pero permanece recorrido de bordes, activación y limpieza de slots de sólidos por identidad. Creación física 0x9BF120/0x9BF3D0 comprueba flags localmente, no son mutex. La integración ordinaria ocurre después del candidato; dominio de otros llamadores e identidad descriptor/mundo global pendientes. V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — integración alternativa durante guardado/transición

0x7420F0 drena cola de carga, consolida mapa auxiliar, recorre grid y descarga bloques con argumento 0. Dos llamadores directos: guardado 0x7422C0 (archivos .stream_info, world_pixel_scenes.bin, worldsim.bin, .autosave) y transición 0x7A6BA0. Se localizaron cuatro y dos sitios de llamada respectivos; falta acreditar dominio de ejecución común y reentrada. V27 intacto; sin activación de fusión. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — dominio de guardado y transición Lua

0x620D50 guarda por petición antes de física en la invocación de DeathMatch estudiada. 0x6B1B30 es otro slot de la misma vtable; 0x6E9CC0 se llama durante ruta de finalización que marca estado 2. Registro Lua confirma BiomeMapLoad→0x7A75C0→guardado y BiomeMapLoad_KeepPlayer→0x7A71D0→transición. 0xC43B52 pertenece a transición por contador, con dos llamadores del contenedor superior. No se acredita afinidad de hilo de scripts ni despacho virtual. V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — callbacks globales Lua y registro de VM

0x7EE340 ejecuta callbacks vía lua_pcall síncrono. OnWorldPreUpdate en 0x6B3220 y OnWorldPostUpdate en 0x6B330F delimitan el ciclo físico ordinario; mismo vector global de contextos. Registro de API corregido a 0x7EA410 (0x7EA140 es StreamingSetVotingEnabled); creación de estado 0x7EF130 llama registro. Otras rutas de VM y afinidad/reentrada pendientes. V27 intacto, modo 6 no publicado. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — retirada física y geometría del fixture

Para las precondiciones V27, 0x9BF200 omite listas de contactos/uniones; listener +0xC=0x6F8FF0, con body+0x119=1, invoca único listener +0x10=0x610EE0 y borra clave del árbol. Fixture estático sale temprano de 0x6F8F80 (ya acreditado). 0x9BD610 llama shape+vtable[2] y destructor; RTTI y tipos de polygon/circle/edge verificados. Falta comprobar forma real 1x1 y añadir guarda coherente de shape antes de integración. No se modifica binario/runtime. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — guarda geométrica del coordinador privado

La ruta de 0x95B610 recibe polígonos de 0x996160 y recurre a 0x9817D0 si no obtiene figuras: el respaldo de matriz 1x1 construye un polígono de cuatro vértices. Ambos caminos estudiados instalan vtable 0x1007AE0, tipo 2. solid_retirement.c incorpora fixture_polygon_ready en las dos verificaciones de fixture vivo; limita vértices a 3–8, proxies a 0/1, comprueba buffer y referencia inversa local. Fragmento compilado x86 sin relocaciones; recompilación del componente completo pendiente por DNS. V27 runtime intacto, sin instalación. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — recompilación completa de la guarda geométrica

Resuelto el bloqueo de transferencia del coordinador C del commit 09a1d4d sin depender de DNS: fetch_file por conector fijado a commit, reconstrucción local por segmentos y cotejo exacto de SHA de blobs Git antes de ejecutar tools/build_solid_retirement.py. Dos compilaciones reproducibles de 7244 bytes, SHA-256 f22e6dc9d427337d1fc8f9a3b6e7e6512e55f16a9f26e2cfc5796d0191a37bd6; entry thermal_solid_execute 0x1810. Sin relocaciones finales, símbolos sin resolver ni secciones de datos asignadas. No instalado; no cambia V27. DNS directo sigue sin resolverse, método alternativo acreditado. Cotejo global de native.S y propiedad del árbol físico pendientes. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — pertenencia del proxy al árbol físico

0x9BD6E0/0x9BD820 y 0x9B7590/0x9B7E90 identifican árbol broadphase physics+0x191DC, stride de nodo 0x38, hoja activa con altura 0, hijos -1 y referencia proxy+0x28→nodo+0x20. Guarda proxy_tree_ready comprueba límites, ascendencia y hermanos locales hasta raíz, con máximo de 64 pasos; no acredita subárboles completos ni exclusividad. Componente privado recompilado dos veces, .text 7772 bytes, SHA-256 0e76ed1bd479733964e183da563e32ade414e44e1a196bcdba1c14bd1aef099e, entrada 0x1A20. Sin instalación ni cambios en runtime V27. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — rebalanceo nativo y publicación del mundo

0x9B8040 rota nodos locales según diferencia de alturas; sus ocho CALL estáticos son a 0x9B3360 (combinación AABB, sin llamadas). 0x9B7E90 retorna si retira raíz, sustituye padre por hermano y rebalancea ascendencia si existe abuelo. 0x9B76A0 también retira/reinserta hojas. No añadir recorrido total ni sustituir invariantes nativas. Publicación: 0x6F1933 construye GridWorld, 0x6F1940 guarda coordinator+0x44; 0x6AFF33 guarda coordinator en propietario+0x20; 0x636119/0x636122 publica singleton+0xC/+0x10 desde el mismo coordinador. Identidad inicial acreditada, retirada/afinidad pendientes. Componente 743d358 y V27 sin cambios. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — finalización y limpieza in situ de GridWorld

0x6E9CC0 activa 0x1204BA4 y espera programadores; 0x6E9F30 obtiene singleton+0x10 y llama 0x718350 para limpiar estructuras sin eliminar objeto. Ruta directa CL=0 o lambda 0x9A1C40 (slot +8 de 0x100A688) CL=1, con marca TLS durante limpieza. 0x6EB090 limpia marca global al final; su llamador observa estado propietario 0. Destructor GridWorld 0x717FF0→0x718050 separado. Igualdad de punteros no garantiza vida lógica durante limpieza. No asumir exclusión por flags/TLS, falta delimitar scheduler y liberación real. V27 y coordinador privado intactos. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — programador asíncrono de finalización

0x84C470 crea dos schedulers; 0x84C0C0 reserva 8192 slots de 0x28 bytes y pool 0x84B7E0. 0x84C1A0 copia callable, publica estado local y entrega wrapper 0x84C430 a cola protegida por mutex. Worker 0x84BD80 lanzado mediante MSVCP120 std::_Pad::_Launch consume wrapper por vtable y alcanza lambda 0x9A1C40→0x6E9F30. El mismo scheduler global 0x12051C4 recibe física ordinaria. Estado 2 precede al encolado; estado 0 se publica tras limpieza, antes del retorno del wrapper. 0x6F6A70 condiciona reactivación al estado 0, sin probar exclusión de todos los productores. Espera global 0x84C3A0 lee qword +0x20; no confundir con handle +0x1C. V27 y coordinador privado sin cambios. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — despacho de frame y sustitución LoadingScreen

RTTI confirma LoadingScreen (vtable 0x100E058) y poro::PlatformDesktop (0x105286C). Setter plataforma+0x14=0xDB8E90 guarda objeto activo +4; getter +0x18=0xDB9130. 0xDDBD80 obtiene activo y llama virtual +0xC en 0xDDBE0E. 0x6AF010/0x6AF160 sustituyen activo antes de publicar estado 2 y encolar; 0x6F6A70 espera estado 0 mediante retorno temprano y restaura propietario antes de actualización directa. DeathMatch ctor 0x6AD010 publica 0x1204BC0. Estado 0 de creación precede a trabajo final 0x633990, no equivale a fin del job. Identidad y orden local acreditados; reentrada/afinidad global pendientes. V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — solicitud diferida de finalización

Lambda 0x9A2430 (vtable 0xFECEAC+8) marca DeathMatch+0x7D y 0x1207619, sin iniciar cierre. 0x6CC030 construye callable y 0x6C5E40 lo copia a global 0x1207688; 0x6C5EA0 lo invoca por +8 al alcanzar umbral de temporizador. Ocho llamadas directas a consumidor identificadas en funciones llamadas antes de 0x6B32AE dentro de update ordinario. 0x6B59D0 consume +0x7D al final del update (única llamada directa 0x6B3ADE), inicia 0x6AF010 y limpia marca. 0x6AEC82 tercera llamada de creación pertenece a inicializador DeathMatch+4. Queda acreditar dominio de llamadores externos, no se añade guarda ni se altera V27. Ver docs/THERMODYNAMICS.md.

### EXT-003 / revisión — confirmación de nueva partida y pila de callbacks

0x9A2D70 (vtable 0xFFA07C+8) salta a 0x6CC030 con índice global 0x120761C y EDX=0. Se construye en 0x6CE940, con textos $menu_newgame_areyousure, $menu_yes y $menu_no; 0x6C8950 ejecuta los callables de forma síncrona. 0x6CEB00 y 0x6D15F0 contienen los otros dos CALL pendientes a 0x6CC030 y se almacenan en vector 0x12076BC/C0/C4. Dos consumidores del vector comprobados antes de física en DeathMatch. El escaneo de los ocho llamadores de 0x6C5EA0 encuentra solo DeathMatch y auxiliar 0x6E4FE0. Quedan otros consumidores indirectos y ramas alternativas de 0x6CC030; no se acredita exclusividad global. V27 intacto. Ver docs/THERMODYNAMICS.md.

### EXT-003 / cierre 2A — identidad y fase del mundo

El autor aprobó la hoja de ruta de siete bloques de cierre, independiente del recorrido histórico de ocho etapas; ver docs/EXT003_ROADMAP.md. world_phase_ready exige plataforma Desktop exacta, propietario activo DeathMatch, estado +0x38=0, byte global de finalización=0, coherencia owner+0x20 con singleton+0xC y ticket con singleton+0x10 y coordinator+0x44. Se integra en admisión, verificaciones de ticket y fronteras de mutación/limpieza del coordinador privado, sin llamadas al motor. No es lock ni prueba de lifetime. Dos builds idénticos, .text 7988 bytes, entry 0x1AD0, SHA-256 88c868217224b2a02fc1ea1b00c8b9214b06ebfe8d56ab4a03e3719b90a9fe7b. No instalado. Siguiente 2B: barreras de jobs y productores relevantes. V27 intacto.

### EXT-003 / 2B — matriz de concurrencia y barreras específicas

0x45D040 espera handle+0x1C<=0; 0x84C240 incrementa padre antes de encolar hijo, o ejecuta síncrono por +0x25; 0x84C430/0x84C410 propagan decremento tras callback. 0x84C3A0 consulta qword scheduler+0x20, distinto, sin contrato de cobertura universal acreditado. Física anterior y tres grupos de píxeles ordenados antes de 0x71A7C4. 0x9BCC40/0x9BC5C0 verifican flags de física sin adquirir exclusión; 15 referencias directas candidatas a 0x9BCC40. Integración 0x73C440 usa descriptor+0x74 y 0x73EED0 usa singleton+0x10. Matriz terminada, quedan dos riesgos de dominio (mutadores externos; integración/descarga diferida). Bloque 2B no cerrado como seguro. Continuar 2C con criterio de admisión o bloqueo, sin extender investigación indefinidamente. V27 y componente privado intactos.

### EXT-003 / 2C y 3A — decisión de no admisión y entrega terminal privada

R1/R2 del registro 2B siguen sin exclusión acreditada; se cierra la evaluación, no el bloque seguro. No instalar ni publicar modo 6. Se prepara independientemente thermal_solid_publish_result: valida solicitud explícita 1x1 modo 6, estado/op, mundo, clases, materiales y candidato; tolera invalidación de candidato para estado 14 y exige candidato anulado para 12. Publica 5/12/14 bajo side lock, sin desreferenciar objetos del motor. No asegura generación de solicitud ni resuelve entrega fallida; futuro dispatcher debe contener fallo sin repetir mutación. Dos builds reproducibles, .text 8646 bytes, SHA-256 46e19cff1febcb38d109e5b0e84eb1586684e8c6dc1813331a4a7e45b4d9a870, execute 0x1AD0, publish_result 0x1F40. V27 intacto. Próximo cotejo completo de native.S/plantilla antes de dispatcher privado. Ver docs/EXT003_ROADMAP.md.

### EXT-003 / 3B — integridad de plantilla y herramienta de reconstrucción

Plantilla V27 de code.lua reconstruida desde 80 segmentos: 20480 bytes, FNV 791dd700, 84/84 marcadores de native.lua coincidentes y sin apariciones no registradas de los valores de marcador. PE de referencia: 13/13 sitios de detour y sus contextos coinciden. Cabecera de code.lua corregida de V25 a V27 sin cambiar plantilla. tools/verify_native_block.py ensambla, enlaza, comprueba ELF y compara .text completa contra plantilla; sintaxis Python comprobada. Reensamblado completo aún no ejecutado: los archivos exactos están accesibles por conector, pero no transferidos íntegramente al entorno local (DNS directo y descarga fallidos). No se acredita correspondencia fuente/binario completa. V27 y coordinador privado intactos. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 3B.2 — reensamblado íntegro acreditado

Bloqueo de construcción por DNS/conexión local resuelto trasladando el ensamblado a GitHub Actions. Run 46457761501, job 141985311970, commit de52a2a45feecab2fa6ca3a8380537153ebdcd29; éxito confirmado por logs, blobs exactos native.S 33878edc, native.lua 228dfced, code.lua feda169b, herramienta fa2bcc32. GNU binutils 2.46, 20480/20480 bytes iguales, SHA-256 9171599b0299bf7a95b49800b08a1aace6baf8d4c5992d5f24c8b7acc96bec17 (cotejado independientemente desde plantilla), FNV 791dd700. Workflow puntual retirado, sin cambios de runtime ni pruebas en juego. Conectividad local sigue bloqueada; procedimiento reutilizable documentado. Siguiente 3B.3, dispatcher privado. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 3B.3 — dispatcher privado compilado

thermal_solid_dispatch(base,storage,world,gate) cdecl: wrapper alinea pila, FXSAVE, FNINIT/MXCSR 0x1F80, llama core, FXRSTOR y restaura pila. Gate externo 0 listo/1 ocupado/2 cuarentena, CAS antes de admisión; ticket fresco desde slot vigente y validación clase/coordenadas, execute como máximo una vez, publish_result, cuarentena ante 14 o entrega fallida. Sin caller V27, no publica modo 6, gate no es lease del mundo ni protege mailbox de cancelación/reset. Run GitHub Actions 46459124957, job 141990182259, commit 80d6bc7: .text 10012 bytes, SHA-256 b7b72e42bf537c172041af8087b17506aef428dec4b0d6cede317aa9391f6820, dos builds idénticos, V27 20480 bytes idénticos. Workflow retirado. 3A/3B preparados; 3C bloqueado por dominio R1/R2 y conexión a propiedad de solicitud/suspensión. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 3C — contrato de propiedad de solicitud

Revisión estática de V27 y PE original recuperado con SHA-256 coincidente. Cancel/reset nativos 0x800/0x840 invalidan state/candidato sin gate; stop y retroceso de frame también pueden cancelar. Propuesto gate externo compartido por los providers, admisión bajo side lock, bloqueo de invalidación durante ejecución y cuarentena de proceso observada antes del mailbox. No implementado ni compilado. Lambdas alternativas 0x6CC2A0/0x6CC330 revisadas; R1/R2 no excluidos. Fusión no habilitada, V27 intacto. Próximo: preparación independiente de solidificación 1x1 sin mutación instalada. Ver docs/THERMODYNAMICS.md y docs/EXT003_ROADMAP.md.

### EXT-003 / 4.1 — publicación de sólido 1x1

0x71BDB0 retorna cuerpo aunque la ruta no escriba slot; notificación y vector de asociación se actualizan también en rechazo de slot. Flag de sustitución puede retirar líquido antes de comprobar inserción. thermal_solid_created_cell privado reutiliza source_ready y verifica slot fresco, pertenencia del cuerpo, asociación única y material; no muta ni acredita exclusión. Run 46469754726, job 142028103927, commit ae99615: .text 10524 bytes, SHA-256 e8a4f0e1b3e0630a46fc7068cf096041853096dcc819d18029653e17776ae230, entrada 0x2720, dos builds idénticos, V27 20480 bytes idénticos. Workflow retirado. 4.1 cerrado en alcance privado; 4.2 pendiente, sin instalación ni cambios de runtime. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 2B — reapertura prioritaria R1/R2

Autor suspende 4.2 y bloques posteriores hasta resolver R1/R2. Registro Lua 0x7EBC39/0x7EBC9B identifica PhysicsComponentSetTransform/PhysicsBodyIDSetTransform, flags no exclusivos antes de 0x4AD3F0 y 0x9BCC40. Integración 0x73D6A0 tiene dos llamadas 0x71A825/0x7421A6; 0x740250 programa DeleteCellsJob y 0x7401E0 limpia handle antes de destructores. dispatch_core incorpora guarda de admisión -2 sin consumir mailbox ante globales de mapa/handle/cola no vacíos. Mitigación parcial R2, no exclusión. Run 46471962763, .text 10572 bytes, dos builds idénticos, V27 20480 bytes idénticos. Workflow retirado, no instalado. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 2B — admisión atómica común privada

Cotejadas cinco llamadas adicionales a 0x7EE340 y uso directo/por registro de IAT lua_pcall (33 FF15 y una carga EDI); 0x7401E0 tiene tres llamadores y el destructor CLiquidCell publica contador antes del puntero. thermal_solid_domain_enter/leave/domain_dispatch implementan contador de productores y exclusión atómica en DWORD externo, separado de mailbox. No hay productores conectados ni cobertura R1/R2 acreditada. Run 46473901272, .text 10944 bytes, dos builds idénticos; V27 20480 bytes idénticos. Workflow retirado, no instalado. Ver docs/THERMODYNAMICS.md.

### EXT-003 / 2B — transferencia de admisión a trabajos R2

Cotejados encolados 0x7404F2/0x7405AD/0x861905/0x73C3F1 y vtables+8 correspondientes; writer no publica handle, reserva de scope hijo debe preceder al encolado. Adaptadores privados submit_stream_job/complete_stream_job con selección cerrada de cuatro thunks y CAS para retener admisión. Sin instalación ni conexiones reales; falta cubrir raíces, correspondencia exacta de callbacks y limpieza posterior, R1 pendiente. Run 46476606269, .text 11351 bytes, dos builds idénticos; V27 20480 bytes idénticos. Workflow retirado, no instalado. Ver docs/THERMODYNAMICS.md.

### EXT-003 V28 — entrega funcional

Dominio común integrado en 39 detours y lua_pcall IAT; dos schedulers, 8192 slots cada uno, se comprueban bajo exclusión tras impedir nuevas programaciones. Mode6 conectado a visita y world phase. Payload reproducible 13072 bytes, FNV ac9bdd2f, SHA-256 cf26d7a740a3fa1c55a7d8d02cdeded7132cd5cacddb8ce4acfe03bea182e386; V27 plantilla intacta, V28 52 detours+1 IAT. Configuración cross-class activada con reglas explícitas. Instalador incorporado al mod, aún sin ejecutar Noita; no se declara exclusión universal ni validación manual. Ver docs/THERMODYNAMICS.md.

### EXT-003 V28 — calor por materiales del juego

Autor comunica compatibilidad general de 85c937b; no prueba modo6. Se registran perfiles experimentales de hielo físico/roca física y agua/lava, reservorios fire/lava. scheduler usa escaneo local y lectura de reservorio antes de fuente de fase con filtro de sólido; no débito al reservorio, no pares atómicos. Sin cambios nativos ni entidades de prueba. Run 46485733831 success, sintaxis Lua correcta, payload idéntico. Fusión efectiva pendiente de validación. Ver docs/THERMODYNAMICS.md.

### EXT-003 V29 — universalización

Catálogo por cinco familias enumeradas por CellFactory y manifest extensible por ModLuaFileAppend; 65535 perfiles, reglas de fase como datos, contactos automáticos genéricos. Tres overlays 0x274c/0x2abb/0x421f amplían sustitución clase 1→1, fusion_proposal admite perfil implícito/sensible sin carga previa. Payload 13296 bytes FNV 78591e5f, run 46487786226 dos builds iguales, run 46488488405 verificación final exitosa (9 Lua, payload idéntico); plantilla y 53 sitios intactos, MAGIC V29. No se declara fusión multicelda/dinámica, solidificación ni plasma implementados. Ver docs/THERMODYNAMICS.md.

### EXT-003 V30 — solidificación

Transacción 1→3 por regla de enfriamiento, cuerpo 1x1 preparado sin reemplazo, reserva térmica, publicación y rollback dirigido bajo condiciones verificadas. Payload 17296 bytes FNV ff0fc8fe, build 46578272026 reproducible; 53 sitios conservados. Integrado en MAGIC V30, validación en Noita pendiente. Prioridad exclusiva bloque 4. Ver docs/THERMODYNAMICS.md.

### EXT-003 V31 — expiración de solidificación diferida

Estabilidad general V30 aceptada por autor. Entrada fusion_expire_freeze con gate/side lock, cancelación sólo de 1→3 diferida sin mutación, conserva calor latente de par; scheduler consume resultado sin suspender en espera vencida, mantiene incertidumbre terminal si ejecución no aclarada. Payload 17607 bytes FNV ffa86e54, run 46581026796 reproducible. Sin detours nuevos ni cambios de fábrica. Ver docs/THERMODYNAMICS.md.

### EXT-003 V32 — ampliación de transiciones

Bloque 4 aceptado en alcance del prototipo V31. V32 amplía 3→1 a cuerpos tipo 2 aislados de una celda y pares conservativos; conserva guardas de geometría y ausencia de contactos/juntas, snapshot y expiración de modo6. Dos overlays adicionales, 53 sitios PE intactos. Payload 17822 bytes FNV 69a22baf, run 46583406182 reproducible. Bloque 5 activo; multicelda, transiciones restantes y plasma pendientes. Validación real pendiente. Ver docs/THERMODYNAMICS.md.

### EXT-003 V33 — fusión multicelda conectada

Fusión parcial por clase 3→1 con retirada de una celda, supervivientes 4-conexos y snapshot térmico exacto. Reutiliza fragmentador nativo dirigido 0x71E120 y borrado de nodo 0x89D360, no elimina el cuerpo completo. Límites 3..1024 celdas, matriz local 64x64, <=256 fixtures, sin juntas ni contactos. Payload 22686 bytes FNV 309a516d, doble build 46585921044 success, MAGIC V33, 53 sitios intactos. Fragmentación múltiple y validación en juego pendientes. Ver docs/THERMODYNAMICS.md.

### EXT-003 V34 — fragmentación múltiple

Fusión de una celda con hasta cuatro componentes supervivientes de al menos dos celdas. El fragmentador nativo reasigna punteros/IDs a cuerpos registrados; se verifica cardinalidad, propiedad y estado térmico bit a bit, permite rebasing local uniforme. Permiso contado para 0x71DC6C→0x9BCC40 bajo mismo dueño, no nuevos detours. Payload 24190 bytes FNV 6b783760, run 46588296755 success, MAGIC V34. No admite fragmentos unitarios, sustitución de material, cuerpos fuera de límites o con juntas/contactos. Validación en Noita pendiente. Ver docs/THERMODYNAMICS.md.

### EXT-003 V36 — geometría dinámica de fragmentación

Se reemplazan los topes fijos de matriz/celdas/fixtures por asignación dinámica y comprobaciones de cardinalidad/recursos. Conserva 54 sitios nativos. Ver [THERMODYNAMICS.md](docs/THERMODYNAMICS.md), V36. Migración a DLL propias mediante FFI acordada para después del cierre y validación de EXT-003; no se implementa en esta versión.

### EXT-003 V37 — supervivientes recreados

Preparación de reemplazos clase 1 y reservas térmicas antes de fragmentación modo 4, detour de fábrica acotado a cadena nativa, verificación de entrega uno a uno. Perfiles incompatibles y demás destinos excluidos. Payload 28318 bytes, FNV aa9a85e8, SHA-256 6bc2301640e49408f72506f8e2060409a7aba4a610b23592c28fcbf2e6f72637, 76 relocaciones, 41 sitios manifest +13 base +IAT (55), doble construcción idéntica, plantilla V27 intacta, tres Lua con sintaxis válida. Build GitHub Actions 46653982088. Ver docs/THERMODYNAMICS.md.

### EXT-003 V38 — sublimación y deposición directas

Rutas declarativas 3→2 y 2→3 en modo6, fábrica y retiro ordinario, pares y expiración. Sin sitios nuevos. Payload 28692 bytes, FNV 806cdc66, SHA-256 aa6a29d76e8f70c475b4c3bfce80e845a2100b076b655fa75dbe5e86210868b8, 77 relocaciones, 55 sitios totales, doble construcción idéntica, plantilla V27 intacta, tres Lua con sintaxis válida. Build GitHub Actions 46691411625. Ver docs/THERMODYNAMICS.md.

### EXT-003 V39 — plasma y cierre de implementación del bloque 5

Estado semántico plasmático con ID y perfil finito propios, transporte líquido y reglas directas sobre rutas existentes. No equivale a nueva clase nativa ni habilita combustión como fase. V38 binario nativo 28692 bytes, FNV 806cdc66, reproducido sin diferencias; 55 sitios conservados, siete Lua con sintaxis válida. Build GitHub Actions 46697295447. Validación manual pendiente. Ver docs/THERMODYNAMICS.md y THERMODYNAMICS_API.md.

### EXT-003 V40 — comienzo bloque 6

SCTHERM2 por imagen y catálogo actualizado, captura coherente bajo un lock y restauración por reserva atómica. Aún sin conexión E/S. Captura/restauración x86 enlazadas en .text privada de 2292 bytes SHA-256 3ac90c352477d338f895f71a7ddea265769239b7f7f39cf52ee3f2b3d6a33be4, dos builds idénticos, sin relocaciones ni símbolos indefinidos, cuatro Lua con sintaxis válida, runtime V38 intacto. Build 46698730021. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 V41 — persistencia ordinaria integrada

SCTHERM2 unido al ciclo de imagen nativo; captura, append, lectura, restore y destructor; perfiles preparados en OnModPostInit. Cuerpos rígidos y validación manual pendientes. Payload 36783 bytes, FNV 94b3dcd0, SHA-256 fb13b33053f9a180a5e12512b23dd893836538e19add0661bf68d0d048254aba, 95 relocaciones, 46 sitios manifest +13 base +IAT (60), doble construcción idéntica, plantilla V27 intacta, seis Lua con sintaxis válida. Build GitHub Actions 46703972302. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 V42 — persistencia de sólidos y cierre de implementación del bloque 6

Sección SCSOLID1 en mismo payload nativo, identidad de cuerpo y matriz local, reservas térmicas atómicas. Payload 43356 bytes, FNV ba51a9f8, SHA-256 6ab78dfcb24405778b445c555a7c1208ff57a97a4f9a1106811e59296e606571, 113 relocaciones, 50 sitios manifest +13 base +IAT (64), doble construcción idéntica, plantilla V27 intacta, seis Lua con sintaxis válida. Build GitHub Actions 46705408186. Validación manual pendiente. Ver docs/THERMODYNAMICS_STABILITY.md.

### EXT-003 V43 — comienzo del bloque 7

Control de sesión bajo gate nativo y locks de registros/catálogo; manejo de rechazo real y suspensión sin reinicio destructivo. Payload 43996 bytes, FNV d860be41, SHA-256 67e33bd9923b422859ca8841fe58752c3ec0ba9892d32848b5dd6a6fbb5774b6, 113 relocaciones, 64 sitios conservados, doble construcción idéntica, plantilla V27 intacta, 14 Lua con sintaxis válida. Build GitHub Actions 46706765272. Ver docs/THERMODYNAMICS_STABILITY.md. Validación manual pendiente.

### EXT-003 V44 — revisión conjunta terminada

Restauración con buzón ordinario, retry Q=0 de sólido, reglas compatibles, crecimiento acotado de staging y caché de conductancia. Payload 44412 bytes, FNV 4cc9748f, SHA-256 468bbf0f35e1e8040935910cdf3d7a1be7efe72b363c246d278ee7a735e15869, 113 relocaciones, 64 sitios conservados, doble construcción idéntica, plantilla V27 intacta, 14 Lua con sintaxis válida. Build GitHub Actions 46709341246. Ver docs/THERMODYNAMICS_STABILITY.md. Validación manual pendiente.
