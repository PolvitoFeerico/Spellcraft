# EXT-003 — Termodinámica nativa

Estado: etapas 1/2 completadas en reconocimiento básico; etapas 3/4 implementadas en alcance acotado. Etapa 5: V9 con muestreo, lotes y activación regional automática opcional, base funcional acotada pendiente de validación; se prepara etapa 6. Sin difusión global ni cambios de estado propios. Compatibilidad general confirmada solo para V1.

## Alcance y decisiones

El autor aprueba extender directamente Falling Everything mediante ingeniería inversa y código nativo. Todo queda integrado en la carpeta instalable `spellcraft/` y en main. No se crea otro mod. Aprovechar la infraestructura nativa existente cuando sea compatible; evitar una segunda infraestructura innecesaria. No introducir sondas, tests ni diagnósticos no solicitados, conforme a AGENTS.md. No modificar ni redistribuir el ejecutable original. Los mecanismos de inyección y la representación térmica se decidirán a partir de las estructuras reconstruidas; no se adopta todavía una ABI, DLL, offset de hook o dependencia.

## Plan aprobado

1. Identificar y analizar el ejecutable, arquitectura y anclajes internos.
2. Reconstruir estructuras de píxeles/celdas y materiales, ciclo de vida y acceso.
3. Identificar e interceptar el ciclo de simulación física, con límites de concurrencia y ABI verificados.
4. Implementar almacenamiento de temperatura por píxel, preservando identidad/movimiento y vida de la celda.
5. Implementar transferencia térmica.
6. Implementar transiciones de estado numéricas.
7. Exponer las propiedades nuevas mediante API propia.
8. Comprobar rendimiento, estabilidad y persistencia, con pruebas manuales del autor según AGENTS.md.

La azerita de cuatro estados es el primer consumidor previsto. No se fijan temperaturas, constantes ni parámetros de balance antes de recibir su ficha.

## Compilación de referencia

Se recuperó noita.exe previamente aportado por el autor; análisis estático de sus bytes mediante sha256sum, file, objdump -h/-p/-d (Intel) y búsqueda de cadenas y referencias absolutas de 32 bits. No se ejecutó ni alteró el archivo.

- SHA-256: 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD (coincide con ENGINE_EXTENSIONS.md, EXT-001/002).
- Versión histórica registrada: 9dbd52ced019a643169a2db02f46c77f8766c6e5; rama master. No se volvieron a leer estos dos archivos de la instalación local.
- Tamaño: 15.460.864 bytes. PE32, Intel i386, GUI Windows, base preferida 0x00400000. Marca temporal PE: 2025-01-25 13:59:24 UTC (no equivale necesariamente a fecha de lanzamiento).
- Secciones: .text, .rdata, .data, .detourd, .detourc, .tls, .rsrc, .reloc. .text VA 0x00401000, tamaño 0xB05E1E; .rdata VA 0x00F07000, tamaño 0x24AC12. No se presupone dirección real de carga.
- Importaciones DLL: KERNEL32, USER32, lua51, SDL2, SHELL32, COMDLG32, ole32, MSVCP120, MSVCR120, WS2_32, fmod, fmodstudio, steam_api, WININET, SHLWAPI y WINMM.

## Evidencia estática

Los nombres RTTI y las cadenas del ejecutable muestran `GridWorld`, `GridWorldThreaded`, `IGridWorld`, `CellData` y referencias a rutas originales grid/cells/cellfactory.cpp, grid/cells/csolidcell.cpp, grid/gridworld.cpp y grid/gridworld_threaded.cpp. Son anclajes, no una reconstrucción de clases.

Las direcciones siguientes son VA preferidas del binario exacto, no puntos de hook aprobados. Los desplazamientos son observados respecto de ESI en la rutina de lectura; falta demostrar su identidad y layout completo antes de tratarlos como offsets de CellData.

| Propiedad | VA de cadena | Instrucción verificada que referencia la cadena | Evidencia |
|---|---|---|---|
| cold_freezes_to_material | 0x01013170 | 0x006FCA7B (push) | LEA [esi+0x114] en 0x006FCA6C y 0x006FCB21 (ECX en la segunda). |
| warmth_melts_to_material | 0x0101318C | 0x006FCB5B (push) | LEA [esi+0x12C] en 0x006FCB4C y 0x006FCC01 (ECX en la segunda). |
| autoignition_temperature | 0x01012EA8 | 0x006FB292 (push) | LEA [esi+0x94] en 0x006FB283 y escritura DWORD en 0x006FB33A. |
| temperature_of_fire | 0x01012EC4 | 0x006FB360 (push) | LEA [esi+0x9C] en 0x006FB351 y escritura DWORD en 0x006FB408. |

Los dos últimos campos se leen en una ruta de propiedades de 32 bits; falta identificar el tipo exacto, unidades, valores efectivos y consumidores. Los dos primeros campos identifican rutas de carga de propiedades de conversión, no temperaturas de fusión. La cadena `temperature_reaction_temp` en 0x010157BC tiene 16 candidatos a referencia absoluta en .text; aún no se desensamblaron ni se atribuyeron. También existen `reaction_freeze_chance` y `reaction_unfreeze_chance`.

En 0x0072A110 se encuentra una rutina que hace referencia en 0x0072A11C a la cadena «Error ERROR ERROR! ReleaseCell hasn't been implemented for GridWorldThreaded». No se la utilizará como punto de liberación de celdas: su cuerpo observado no demuestra una implementación de esa operación. La presencia de GridWorldThreaded obliga a estudiar quién posee las celdas y cuándo se permite mutarlas.

## Límites al cierre de etapa 1 (histórico)

No se ha reconstruido el layout de celdas, su tamaño, el ciclo de vida ni la simulación de temperatura. No se ha demostrado un campo térmico persistente por píxel, un punto de fusión numérico, un API de conversión nativa apto para concurrencia ni compatibilidad con el guardado. Tampoco se ha inspeccionado el proceso del juego en ejecución. No se agregaron parches, hooks, DLLs, scripts ni cambios a init.lua.

Etapa 2: localizar el inicio y llamadores de la rutina que contiene las cuatro lecturas, confirmar identidad de su objeto, tipos de campos y lectores de simulación; reconstruir RTTI/vtables de GridWorld y GridWorldThreaded, localizar representación de celdas, asignación, intercambio, movimiento y destrucción. Distinguir rutas de grid y Box2D. Solo tras identificar el ciclo de vida decidir entre almacenamiento nativo ampliado o almacenamiento lateral nativo por celda/chunk. Documentar evidencia reproducible, no offsets supuestos. No implementar cambios de estado hasta disponer de una vía de mutación compatible con el ciclo de simulación.


## Etapa 2 — Reconstrucción parcial verificada (2026-11-28)

Se utilizó la copia de noita.exe recuperada en etapa 1. SHA-256 verificado nuevamente con sha256sum, coincide exactamente. Se extrajeron TypeDescriptors MSVC, CompleteObjectLocators y jerarquías de clases (referencias absolutas de 32 bits en .rdata/.data), y se contrastaron con constructores, asignaciones y accesores desensamblados mediante objdump -d -Mintel. Todas las direcciones son VA preferidas de la compilación de referencia; no son hooks aprobados.

### Clases de celdas y mundo

Los cuatro CompleteObjectLocators tienen offset de subobjeto cero; la jerarquía RTTI de cada uno incluye su clase, ICellBurnable y finalmente ICell (namespace grid).

| Clase | CompleteObjectLocator | Vtable primaria | Bytes de asignación observados | Evidencia de asignación y constructor |
|---|---|---|---:|---|
| CSolidCell | 0x01056108 | 0x00FF8A6C | 104 (0x68) | 0x71C017 push 0x68; 0x71C019 llama operator new; 0x71C037 llama constructor base; 0x71C044 instala vtable. |
| CLiquidCell | 0x0106057C | 0x0100BB90 | 64 (0x40) | 0x70495D push 0x40; 0x704991 llama 0x70AE10. También admite memoria previamente suministrada en 0x704951. |
| CGasCell | 0x01056C5C | 0x01007BCC | 60 (0x3C) | 0x7049CE push 0x3C; 0x7049FE llama 0x70A4A0. |
| CFireCell | 0x0105EA18 | 0x010096E0 | 40 (0x28) | 0x70499F push 0x28; 0x7049C0 llama 0x709EF0. |

ICell: vtable 0x00FEF78C; ICellBurnable: 0x00FF2040. GridWorld: COL 0x0105F818, vtable 0x010013BC. GridWorldThreaded: COL 0x01057F2C, vtable 0x01017B24. Ambos últimos derivan de IGridWorld (vtable 0x010249B4), con GridRandomUtility también presente en la jerarquía RTTI. Las asignaciones observadas no prueban que todas las rutas de memoria utilicen el mismo allocator o que admitan ampliación de tamaño.

### Materiales y campos compartidos

La rutina de lectura de propiedades empieza en 0x6FA4E0 (ESI recibe this en 0x6FA50E). Se localizaron candidatos a llamadas directas E8 en 0x91E37A y 0x980C64 por escaneo de rel32; queda confirmar contexto y nombre de los llamadores. La rutina de fábrica 0x7048C0 consulta el DWORD del material +0x38 y discrimina valores 1 (líquido), 2 (gas), 4 (fuego). En 0x704A43 y 0x71B2E8, el índice de material se multiplica por 0x290 y suma a la base de datos obtenida desde +0x18 del contenedor. Stride de registros observado: 656 bytes. Los RTTI incluyen CContainer<PBUCellData@grid@@> y CVarRefDummy<PBUCellData@grid@@>; es consistente con registros CellData, sin afirmar que todos sus campos estén identificados.

El constructor base ICellBurnable en 0x70F450 se utiliza en las cuatro rutas de creación de la tabla. Campos observados:

| Offset desde inicio de celda | Tipo observado | Evidencia |
|---|---|---|
| +0x00 | puntero 32 bits | constructor instala vtable; llamadas virtuales. |
| +0x10 | byte, indicador de combustión | 0x70F5D0 lo devuelve; 0x70F7F0 lo limpia; 0x709F73 lo activa para fuego; 0x70FC18 lo limpia al agotarse el valor térmico. |
| +0x11 | byte térmico asociado a combustión | inicializado a 50 como parte de WORD 0x3200 en 0x70F493; 0x70F4A0–0x70F4A6 copia el byte bajo de material+0x9C. Getter 0x4AC0E0; 0x70FBAA y 0x70FA0B lo extienden con signo. |
| +0x14 | puntero 32 bits a registro de material | 0x70F499 almacena el argumento de constructor; vtable slot +0x30 (0x4AC0D0) lo devuelve en las cuatro clases. 0x70D229 actualiza el puntero para CSolidCell en una ruta que actualiza otros campos. |

El campo +0x94 de la definición, autoignition_temperature, se usa en 0x6FE541–0x6FE552 para calcular material+0x98 = 100 - material+0x94. En 0x70F4DC se compara +0x98 con resto de división por 101 del generador pseudoaleatorio. No es evidencia de umbral de fusión en grados Celsius. El campo material+0x9C, temperature_of_fire, alimenta el byte térmico. En 0x70FC04–0x70FC18 se restablece el byte desde material o se decrementa según el resultado de una operación anterior y se apaga la combustión cuando no supera cero (comparación con signo). En 0x70FA0B–0x70FA11 se compara con un resto pseudoaleatorio. Existe estado térmico individual ligado a fuego, no se ha demostrado un campo termodinámico general para cualquier celda. No ampliar, reinterpretar ni sobrescribir este byte para EXT-003.

### Cuadrícula, acceso y destrucción

0x89C0D0 devuelve dirección de un slot de 32 bits. Separa coordenadas usando desplazamiento aritmético 9 y máscara 0x1FF: indexa una tabla de bloques desde +0x08, toma el primer puntero del bloque y devuelve base + 4 * ((y & 511) * 512 + (x & 511)). Esto confirma una ruta de acceso por bloques de 512 por 512, no una garantía de que sean las unidades de trabajo de los hilos. En ausencia de bloque devuelve dirección de un slot global puesto a cero (0x1223D20); no escribir en ese slot. 0x89C140 posee una variante análoga.

GridWorld, ruta 0x71B310, llama a 0x89C0D0 con el subobjeto +0x500 y obtiene el puntero de celda; deriva a 0x71B480. En esta última, tras comprobar identidad de puntero y tipo, la ruta 0x71B4D5 limpia el slot, 0x71B4ED invoca slot virtual +0x9C y 0x71B4F9 llama al destructor virtual con argumento 1. Otras rutas añaden una referencia a un contenedor en GridWorld+0x5A4 (0x71B507) o delegan si tipo 3. Se demuestra que no basta con rastrear solo destrucción inmediata. Los destructores y operator delete están corroborados, por ejemplo CSolidCell 0x70D1F0–0x70D210, ICellBurnable 0x4AC090; los IAT 0xF07500 y 0xF07504 corresponden a operator new y delete respectivamente.

La vtable GridWorldThreaded slot +0x44 apunta a 0x72A110 (ReleaseCell no implementado, ya documentado); otros slots, p. ej. +0x20 (0x72B170) y +0x3C (0x72B510), añaden registros de 16 bytes a contenedores diferentes (+0x49C y +0x4D8); aún falta demostrar significado, consumidor, barrera y propiedad de esos registros. No llamar directamente a estas rutinas ni asumir que la sincronización es segura.

### Decisión de diseño provisional y pendientes

Preservar tamaños/ABI originales en primera implementación. Preferir almacenamiento lateral nativo para temperaturas, con identidad y ciclo de vida verificados; no se decide todavía clave por puntero con generación frente a tabla por bloque. Una tabla solo por coordenadas perdería identidad al mover material si no se replica su movimiento; una tabla solo por puntero reutilizaría datos si no se cubren destrucción/reconstrucción. No añadir campos al objeto original antes de cerrar todas las asignaciones y copias.

En este checkpoint histórico, etapa 2 permanecía en curso: terminar la reconstrucción de movimiento/intercambio, cambios de material en el mismo objeto y por sustitución, consumo de operaciones diferidas, ciclo de vida completo y distinción entre grid/Box2D. Las barreras de ejecución se verificarán antes de instalar hooks (etapa 3). No se ejecutó el juego, no se modificó código funcional ni se añadieron pruebas/diagnósticos. No se han establecido aún temperaturas de azerita ni formato de almacenamiento definitivo.


## Etapa 2 — continuación: movimiento, sustitución y operaciones diferidas (2026-11-29)

Se volvió a calcular el SHA-256 de la copia de noita.exe: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se leyeron las tablas virtuales directamente en las secciones PE y se contrastaron las rutinas mediante objdump -d -Mintel. Las direcciones son VA preferidas para esta compilación; no se ejecutó el binario.

### Movimiento sin recreación del objeto

El slot virtual +0x48 de las vtables de CFireCell, CGasCell y CLiquidCell identifica tres rutas que escriben los punteros directamente en la cuadrícula. El slot +0x4C se invoca después con las coordenadas, y la ruta puede solicitar tratamiento del objeto desplazado si este no acepta el cambio de posición.

| Clase | Entrada de movimiento | Escritura destino: this | Escritura origen: puntero anterior | Posición previa leída |
|---|---|---|---|---|
| CFireCell | 0x70A3B0 | 0x70A3E5 | 0x70A3F2 | +0x18, +0x1C |
| CGasCell | 0x70AAD0 | 0x70AB10 | 0x70AB20 | +0x20, +0x24 |
| CLiquidCell | 0x70CB40 | 0x70CB75 | 0x70CB82 | +0x18, +0x1C |

El puntero de la celda desplazada se conserva temporalmente antes de ambas escrituras. Si el desplazamiento de esa segunda celda falla, se limpia su slot (0x70A41C, 0x70AB4B, 0x70CBAC) y se llama al slot +0x48 de IGridWorld (no confundir con el mismo índice en ICell). En GridWorld apunta a 0x71F750; en GridWorldThreaded a 0x72B320. El primero comprueba una propiedad virtual de la celda antes de añadirla a GridWorld+0x5B0; el segundo encola un registro de ocho bytes en +0x4F0. El movimiento normal conserva la identidad del objeto y no requiere copiar su temperatura a otro puntero. La temperatura no debe pertenecer exclusivamente a la coordenada. No se afirma que todas las formas de traslado, en particular guardado/recarga o cuerpos físicos, conserven el objeto.

### Sustitución y cambio de material en el mismo objeto

- GridWorld slot +0x20, 0x71B2D0: obtiene el registro de material (ID por stride 0x290 o NULL para ID 0) y delega a 0x71B140. Esta última valida coordenadas y bloque, obtiene el puntero anterior y según el cuarto argumento llama al slot +0x44 para liberarlo (0x71B1F7); si no se autoriza sobrescribir y el slot está ocupado, no procede. Para materiales no nulos y de tipo distinto de 3, crea mediante fábrica 0x7048C0 (llamada 0x71B28D), almacena el nuevo puntero en 0x71B2A5, llama al slot +0x14 con las coordenadas y devuelve el puntero. El tipo 3 sigue la ruta separada 0x71BD10 y no devuelve una celda ordinaria por esta rama. El ID 0 puede retirar la celda previa sin crear otra.
- GridWorld slot +0x28, 0x71A860: compara el ID actual (material+0x30) con IDs fuente y destino, y llama a 0x71B140 con reemplazo habilitado en 0x71A931/0x71A94D si coincide la fuente y no coincide el destino.
- 0x71B080: ruta alternativa que acepta un puntero ya creado y lo instala en el slot (0x71B107), tras liberar la celda previa si existe; en coordenadas inválidas o bloque ausente llama a limpieza y destructor del puntero suministrado (0x71B119/0x71B125). No se puede asumir que solo la fábrica de 0x71B140 inserta objetos.
- Vtable de CSolidCell slot +0x34: 0x70D220 escribe material+0x14 de la celda en 0x70D229 (puntero al nuevo registro) y actualiza otros campos. Vtable CLiquidCell slot +0x34: 0x70D0B0 compara el material, lo sustituye en 0x70D0CC y recalcula propiedades. Son rutas de mutación en el mismo objeto; no implican cambio universal de clase ni de estado.

La conversión termodinámica futura deberá conservar explícitamente temperatura/energía cuando sustituya un objeto por otro, solo si se confirma la conversión y la identidad de la celda original. En modificación in situ se conserva la identidad pero se deben recalcular las propiedades dependientes del material. Las sustituciones de material ajenas a EXT-003 requieren política explícita; no se define aún su semántica energética.

### Colas diferidas y consumidores

0x72ABF0 recorre y reproduce varias colas de GridWorldThreaded sobre la interfaz apuntada por +0x458. Se corroboran los índices virtuales con las dos vtables de mundo ya documentadas.

| Cola desde GridWorldThreaded | Tamaño registro | Productor | Consumidor en 0x72ABF0 | Destino virtual en GridWorld |
|---|---:|---|---|---|
| +0x49C | 16 bytes | 0x72B170 | 0x72AC60–0x72ACA5 | +0x20 / 0x71B2D0 |
| +0x4A8 | 16 bytes | slot +0x28 / 0x72B210 | 0x72ACC0–0x72ACFD | +0x28 / 0x71A860 |
| +0x4D8 | 16 bytes | 0x72B510 | 0x72AF00–0x72AF3F | +0x3C / 0x71F3C0 |

En +0x49C, los tres primeros DWORD representan los argumentos de posición/material y el cuarto se reproduce como byte; el productor escribe ese byte en 0x72B192. Tras procesar cada vector, el final se reasigna al inicio. El llamador observado en 0x728457 recorre una colección de objetos de trabajo tras otro recorrido que llama a 0x72A8F0 (0x728433) y pone a cero el flag +0x46E (0x72843C). Es candidato a límite de sincronización; el orden observado por sí solo no demuestra que todos los hilos hayan terminado. En la ruta por píxel 0x72A5E8/0x72A6A2 se llama al slot +0x54 de ICell (implementaciones fuego 0x709FC0, gas 0x70A670, líquido 0x70C6E0, sólido 0x70E060). No instrumentarlo todavía.

El consumidor diferido de GridWorld es 0x71FDE0, llamado en 0x71A780 desde la rutina 0x71A6B0. Procesa los vectores de punteros +0x5A4 y +0x5B0. La ruta 0x71FF21/0x71FF2E limpia y destruye una celda retirada de +0x5B0; la ruta 0x71FFF2/0x71FFFE también destruye al superar el límite de 100000 elementos. En 0x72007A llama a 0x71FBA0 sobre cada elemento de +0x5A4 y si devuelve falso añade el puntero a +0x5B0 en 0x7200CE–0x7200D0. No son exclusivamente colas de destrucción: hay comprobaciones y posible tratamiento adicional; no invalidar indiscriminadamente los punteros al encolar. Otra ruta recorre +0x5A4 y destruye objetos en 0x718416/0x718422. Las rutas de guardado y descarga están identificadas como superficie adicional por los nombres RTTI DeleteCellsJob y DeleteCellsPartJob internos a IMPL_SaveWorldChunk_Thread, pero no se ha reconstruido su implementación.

### Distinción con Box2D

0x71B140 discrimina material+0x38 == 3 y llama a 0x71BD10 en lugar de crear una celda por 0x7048C0. La rama tipo 3 de 0x71B480 delega al slot GridWorld +0x1C (0x71D170); este retira el puntero del slot si coincide y lo registra en una estructura +0x59C, sin invocar el destructor allí. Además, la rutina 0x720CF0 contiene referencia comprobada a la cadena «GridWorld::Box2D_ConvertBodyToBody() - phys_bridge = NULL» en 0x720D0C; obtiene el puntero de puente físico desde el argumento +0x11C y recorre la colección en +0x04/+0x08 del puente, con llamadas virtuales +0x98 en 0x720D4F. Esto confirma una ruta distinta de conversión de cuerpos, no su contrato completo. El material rígido puede tener relaciones con la cuadrícula; no se excluye definitivamente del alcance, pero no se tratará como una celda móvil ordinaria sin reconstruir su propiedad y transformación.

### Resultado y preparación de etapa 3

Se considera completada la reconstrucción estática básica de las estructuras y operaciones de cuadrícula necesarias para iniciar la investigación de sincronización de etapa 3. No equivale a reconstrucción exhaustiva de todas las rutas ni a validación en juego. Se selecciona provisionalmente almacenamiento lateral nativo disperso, indexado por puntero y generación de vida, no por coordenada sola. No alterar tamaños/ABI ni el byte de combustión. Si no es posible instrumentar todas las asignaciones y destrucciones relevantes de manera fiable, reconsiderar la clave y la reconciliación al finalizar la simulación; no publicar temperaturas persistentes sin resolver ese problema.

Siguiente paso: reconstruir llamadores de 0x71A6B0 y de la ruta que llama a 0x72ABF0; verificar la barrera efectiva de trabajos, propietarios, ABI real y ubicación segura para aplicar conversiones y mantener identidad, con guardas de versión/firmas. Examinar los caminos de guardado/descarga, reutilización y Box2D antes de habilitar almacenamiento para sus objetos. Ninguna dirección queda aprobada como hook hasta verificar estos requisitos. No se ejecutó Noita, no se modificó el ejecutable ni se añadió código funcional, pruebas o diagnóstico al mod.


## Etapa 3 — Barreras de trabajo y ABI: reconocimiento parcial (2026-11-29)

Análisis estático reproducido sobre noita.exe con SHA-256 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se utilizó objdump -d -Mintel sobre los intervalos indicados, lectura directa de tablas virtuales de .rdata y resolución del directorio PE de importaciones. Se buscaron referencias E8 rel32 en .text y se confirmaron mediante desensamblado las llamadas mencionadas. Direcciones VA preferidas, no offsets de instalación aprobados.

### ABI y orden de GridWorld

La llamada directa localizada a 0x71A6B0 está en 0x6F1EED: 0x6F1EE5 carga XMM1 con float de [EBP-0x2C], 0x6F1EEA carga ECX desde [EDI+0x44]. El salto condicional 0x6F1EE3 omite la llamada cuando el byte global 0x1207E2E es distinto de cero. La entrada de 0x71A6B0 copia XMM1 (0x71A6DA) y guarda el float (0x71A6DD), conserva this en EDI (0x71A6E2), y termina con RET sin limpieza de argumentos (0x71A844). No modelarla como thiscall convencional con float en pila.

Orden observado dentro de 0x71A6B0:

- Si GridWorld+0x530 no es nulo, espera el trabajo de +0x4F8 si existe (0x71A6FC–0x71A70D), llama a otras rutinas de actualización y limpieza (0x71A741, 0x71A748, 0x71A74F, 0x71A75A).
- Ejecuta 0x71A590 (0x71A769), opcionalmente 0x726340 (0x71A779), 0x71FDE0 (0x71A780) y 0x71D020 (0x71A787).
- Puede ejecutar 0x71C600 (0x71A7B8), ejecuta 0x71CD10 (0x71A7BF), marca byte +0x191D8 del objeto GridWorld+0x530 mediante XCHG (0x71A7D2), crea un callable con vtable 0x1005CE0 y this capturado, lo programa mediante 0x84C1A0 (0x71A7F2), guarda el resultado en GridWorld+0x4F8 (0x71A801).
- Finalmente llama 0x73D6A0 (0x71A825) y retorna. El llamador 0x6F1EED programa además otro callable mediante 0x84C1A0 (0x6F1F13). La vuelta de 0x71A6B0 no implica ausencia de trabajos concurrentes.

### Sincronización demostrada de grupos de trabajos

La rutina 0x45D040 recibe un objeto en ECX, conserva este en EBX, espera mientras [EBX+0x1C] > 0 (0x45D051–0x45D069) y retorna sin argumentos de pila. Las importaciones PE identifican 0xF074D0 como MSVCR120 ?_Id@_CurrentScheduler@details@Concurrency@@SAIXZ, 0xF07404 como MSVCR120 ?_Yield@_Context@details@Concurrency@@SAXXZ y 0xF071A8 como MSVCP120 _Thrd_yield. Por tanto es una espera activa con cesión de ejecución y no una llamada Win32 WaitForSingleObject.

En la rama asíncrona de la rutina que contiene 0x728457, se distinguen al menos dos recorridos agrupados por paridad de coordenadas. En 0x728051 y 0x7282B5 llama a 0x84C240 con grupo y callable; las vtables 0x10271BC y 0xFF97DC tienen slot +0x08 en 0x9A4D90 y 0x9A4E70, respectivamente: ambos cargan el objeto capturado y saltan a 0x72A150 (actualización de región). Las variantes en 0x728083, 0x72814B, 0x7282E7 y 0x728391 llaman directamente a 0x72A150.

El programador 0x84C240 incrementa atómicamente el contador del grupo en 0x84C281 (LOCK XADD a grupo+0x1C), enlaza el trabajo al grupo en 0x84C2A9 y programa el callback 0x84C430. Este ejecuta el callable mediante slot +0x08 en 0x84C446, decrementa atómicamente el contador del trabajo (0x84C44F) y, si llega a cero con grupo padre, pasa a 0x84C410. Esta última decrementa el contador +0x1C del grupo y propaga al padre si llega a cero (0x84C416–0x84C426). La variante síncrona de 0x84C240 ejecuta el callable directamente (0x84C269).

Las esperas en 0x7280A2–0x7280C2 y 0x728301–0x728321 observan el contador del grupo y ceden mediante las mismas importaciones. Esto demuestra la finalización de los grupos de actualización programados por esos recorridos antes de pasar al siguiente grupo y, finalmente, al tramo 0x7283AD. La ruta alternativa ejecuta las actualizaciones directamente. No demuestra la inactividad de otros grupos o de todo el motor.

Después de dichos recorridos, 0x728433 llama a 0x72A8F0 (dos argumentos de pila en ese callsite y ECX objeto); limpia flag del objeto en 0x72843C; luego 0x728457 llama a 0x72ABF0 para cada objeto. 0x72ABF0 conserva ECX en EBX, lee el mundo principal desde +0x458 y termina en RET 4 (0x72B032): consume un DWORD en pila. El llamador efectivamente hace PUSH ECX en 0x728453 antes de cargar ECX con el objeto en 0x728454. No asumir que el DWORD es un parámetro semántico de interés. 0x728461 es el punto posterior a la reproducción de esas colas (incluida salida sin objetos en 0x72844E); todavía siguen operaciones de consolidación y llamadas a 0x4AEA00 y 0x864590, entre otras, antes de RET 4 en 0x72875D.

### Trabajo asíncrono adicional y candidatos de integración

El callable de 0x71A7F2 tiene vtable 0x1005CE0 cuyo slot +0x08 apunta a 0x9A48D0. Este extrae el GridWorld capturado desde +0x04, obtiene GridWorld+0x530, activa byte +0x191D8 mediante XCHG, llama a 0x9C0D00 con ese objeto en ECX (0x9A48FF) y desactiva el byte al terminar (0x9A4911). La función 0x84C1A0 construye el registro de trabajo, inicia contador mediante XCHG en 0x84C1DE y programa 0x84C430. Hay un trabajo real entre el retorno de 0x71A6B0 y su espera en la actualización posterior; no se ha reconstruido todo su acceso a celdas.

Ventanas candidatas, no autorizadas como hooks:

1. 0x728461: tras esperas de los grupos de actualización y reproducción de las colas de los objetos de trabajo. Falta establecer el llamador exterior, su hilo propietario, las restantes consolidaciones y si otros trabajos acceden a las mismas regiones.
2. 0x71A78C: tras las llamadas a 0x71FDE0 y 0x71D020, antes de nuevas operaciones y del lanzamiento asíncrono 0x71A7F2. Falta demostrar ausencia de acceso concurrente por los demás trabajos y conocer todas las rutas que pueden llegar a ese tramo.

No usar automáticamente OnWorldPostUpdate como garantía de exclusión mutua. No ejecutar Lua desde los hilos nativos ni hacer una operación de conversión antes de identificar sus restricciones de propiedad y concurrencia. Se mantiene el diseño lateral por identidad y generación; todavía no se adopta una DLL, parche concreto ni contrato de inserción.

### Estado y reanudación

Etapa 3 en curso, con barreras de grupos y ABI parcialmente reconstruidas. Pendiente: reconstruir la función 0x9C0D00 y su relación con la cuadrícula, la función contenedora de 0x728457 y sus llamadores; estudiar 0x71D020, 0x71CD10 y las operaciones posteriores a 0x728461; contrastar las rutas de creación/destrucción de celdas en descarga/guardado y Box2D para decidir una primera integración segura. No se ha ejecutado el juego ni inspeccionado su proceso vivo. No se instaló hook ni modificó código funcional. Los requisitos de cobertura de ciclo de vida de etapa 2 permanecen vigentes.


## Etapa 3 — continuación: relación de fases, conversión y descarga (2026-11-29)

Análisis real del binario recuperado en /mnt/data/files/noita.exe mediante sha256sum, objdump -d -Mintel y lectura de RTTI y vtables de MSVC directamente en el PE. SHA-256 verificado: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Las direcciones son VA preferidas, no aprobaciones de instalación.

### Relación de los dos puntos candidatos

La función que contiene 0x728457 empieza en 0x726340: guarda ECX en EDI en 0x72636D, recoge el argumento de pila en 0x726372 y lo conserva en [EBP-0x84]. El llamador directo localizado y verificado es 0x71A779; antes carga GridWorld+0x5D0 en ECX y pasa GridWorld en la pila. Retorna con RET 4 en 0x72875D. Por tanto 0x728461 y 0x71A78C no son fases independientes: la primera está dentro de la llamada a 0x726340 que precede a la segunda.

Después de 0x728461 se observan todavía actualizaciones de límites de regiones mediante slots virtuales +0x18 (0x728532 y 0x728549), creación/obtención de estructura de metadatos por 0x5B60E0 (0x7285C1) y escritura de un byte indexado por coordenadas de subregiones de 64 unidades (0x728623) más otro byte en +0x41 (0x72862F). No se les atribuye todavía semántica térmica ni se presupone que las subregiones sean la unidad de propiedad de cada hilo.

La función 0x71D020 procesa el contenedor de GridWorld+0x59C y su contador +0x5A0, consulta el vector +0x560/+0x564, extrae elementos y llama a 0x71E120 (0x71D0EC); elimina los temporales y restablece el contenedor. Se trata de consolidación adicional, no de una barrera general.

La rutina 0x71CD10, llamada en 0x71A7BF, todavía procesa conversiones diferidas:
- Lee el vector +0x584/+0x588 y llama a 0x720EA0 en cuatro puntos (0x71CD71/8A/A3/BC), y lo vacía.
- Lee el vector +0x590/+0x594 con stride observado de 20 bytes. Comprueba la celda y el material actual (0x71CF1F–0x71CF25), consulta los registros fuente/destino con stride 0x290 y discrimina su tipo +0x38.
- Para fuente rígida tipo 3, llama a 0x720CF0 (0x71CFA7, destino rígido) o 0x720960 (0x71CFB7, destino no rígido); en otras rutas llama a 0x720EA0 con cinco argumentos (0x71CFD0).
- Vacía el vector en 0x71D010 y retorna en 0x71D01C.

Se prefiere ahora como candidato 0x71A7C4, tras retornar de 0x71CD10 y antes del XCHG de lanzamiento en 0x71A7D2 y del programador en 0x71A7F2. Los bytes comprobados en 0x71A7BD son 8B CF E8 4C 25 00 00 8B 8F 30 05 00 00 B0 01. Existe una CALL rel32 de cinco bytes en 0x71A7BF; si posteriormente se aprueba el puente, podría conservar esa llamada y ejecutar la fase propia al retorno preservando registros, flags y ABI. Esta observación no autoriza escribir sobre el binario ni parchear ahora. Falta comprobar los trabajos independientes del guardado y la propiedad de la memoria.

### Trabajos de física y de iluminación

GridWorld+0x530 se inicializa con el resultado del constructor 0x9BEFB0 (llamada 0x7187B1, almacenamiento 0x7187D4). El constructor inicializa los mismos campos de actividad +0x191D4/+0x191D8/+0x191D9 empleados por 0x9C0D00. El callable 0x9A48D0 carga un double desde 0x10537E0 en XMM3, reserva ocho bytes y llama a 0x9C0D00 con el objeto en ECX (0x9A48EE–0x9A48FF). 0x9C0D00 guarda XMM3, marca actividad y ejecuta 0x9BD180 (0x9C0E5B), 0x9BF680 (0x9C0F06) y 0x9BFD30 (0x9C0FB5), las dos últimas condicionadas por flags y el paso temporal. Retorna RET 8 en 0x9C1086. La primera de esas rutinas recorre estructuras enlazadas y utiliza callbacks virtuales; no se ha demostrado que carezca de accesos indirectos a la cuadrícula. No se debe invocar como un thiscall ordinario. El handle guardado en GridWorld+0x4F8 se espera en la actualización siguiente, antes de la simulación de cuadrícula.

La función exterior 0x6F1D40 conserva this en EDI y llama a 0x71A6B0 en 0x6F1EED. Luego programa otro trabajo usando vtable 0x101EE5C. El TypeDescriptor de su COL 0x105B564 lo identifica como WorldLightAndFogUpdateJob. Su slot +0x08 (0x9A4210) carga el objeto y salta a 0x745EB0. El handle se guarda en [EBP-0x38] (0x6F1F22) y se espera antes de retornar de 0x6F1D40 (0x6F2191–0x6F21AE). No confundir el trabajo de luz con el trabajo físico de GridWorld+0x530, que usa otro programador y otra espera.

### Descarga de regiones: destrucción asíncrona comprobada

RTTI obtenido de TypeDescriptors que contienen DeleteCellsJob y DeleteCellsPartJob en IMPL_SaveWorldChunk_Thread:

| Trabajo | COL | Vtable | Slot +0x08 | Destino |
|---|---|---|---|---|
| DeleteCellsJob | 0x105D7C0 | 0x00FFE8A4 | 0x9A5110 | 0x740820 |
| DeleteCellsPartJob | 0x105DE44 | 0x00FFCA80 | 0x9A5430 | 0x7407A0 |

Los thunks suman 4 a ECX antes de saltar. La ruta 0x740250 crea el primer callable en 0x7404D3 y lo programa en 0x7404F2 con 0x84C1A0, guardando el handle global en 0x01207004 (0x7404F7). La función 0x740820 crea un grupo mediante 0x84C320, programa DeleteCellsPartJob en 0x7408FA para intervalos de 64 filas hasta 512, y espera el contador del grupo en 0x740940–0x74095E. El trabajo hijo 0x7407A0 recorre 512 columnas (0x7407F4) y las filas que recibe. Si el WORD de la representación auxiliar no es cero, obtiene la celda del arreglo de punteros (0x7407D2); si existe, invoca su slot +0x04 y, salvo tipo 3, invoca su destructor virtual con argumento 1 en 0x7407EB. En esa ruta no se pone a cero el slot individual. Después de completar los trabajos hijos, la ruta 0x740977–0x7409B1 puede liberar el arreglo y el contenedor según el contador de referencia observado. No usar ese arreglo como fuente de celdas vivas durante su destrucción.

La rutina 0x7401E0 carga el handle global 0x01207004, llama a 0x45D040 si existe (0x7401EA), pone el handle a cero (0x740201) y realiza limpieza de otro contenedor. Las tres referencias E8 encontradas y corroboradas son 0x6B2A14, 0x6E9D95 y 0x74049B. El último punto espera un trabajo anterior antes de crear otro. Las otras dos llamadas no aparecen dentro de 0x71A6B0; no se afirma que se ejecuten en cada actualización. Además 0x84C3A0 espera un contador global de 64 bits del programador (+0x20) mediante LOCK CMPXCHG8B; no se adoptará una espera global adicional sin verificar ausencia de bloqueo recursivo.

Este hallazgo demuestra que la barrera de simulación de regiones no es una barrera general de destrucción. La separación del bloque entregado a guardado respecto del índice activo de GridWorld todavía debe probarse; el destructor de guardado requiere cobertura propia para mantener temperatura asociada a identidad. No se recomienda forzar la espera de guardado en todos los fotogramas.

### Decisiones provisionales y reanudación

Se mantiene el objetivo de una extensión nativa integrada en SpellCraft, con almacenamiento lateral por identidad/generación. Preferencia provisional de fase de consolidación: retorno de 0x71CD10, VA 0x71A7C4. Limitar la primera implementación a celdas ordinarias de cuadrícula si no se reconstruye todavía el contrato de cuerpos rígidos. El alcance final de la extensión no se reduce. Si no resulta demostrable una ventana de exclusión global, estudiar integración por trabajos con entrega de transformaciones por las colas nativas en vez de intervenir en toda la cuadrícula.

Para cerrar etapa 3: localizar quién entrega el bloque a la ruta de guardado 0x740250, demostrar cuándo se desvincula de la tabla activa y cubrir el ciclo de vida en dicha ruta; determinar si los callbacks de 0x9C0D00 alcanzan la cuadrícula y comprobar el contrato de la fase elegida. No se instalará un parche meramente diagnóstico ni se declarará una ABI segura por el solo hecho de que el punto es válido como instrucción. No se ha ejecutado Noita ni se ha modificado código funcional, ejecutable, o ramas adicionales.


## Etapa 3 — continuación: desvinculación y ciclo de vida (2026-11-29)

Análisis estático ejecutado sobre /mnt/data/files/noita.exe. SHA-256 medido mediante sha256sum: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Herramientas: objdump -h y objdump -d -Mintel con los límites VA indicados; Python struct para lectura de tablas y búsqueda de candidatos E8 rel32 en .text, confirmados por desensamblado. No se ejecutó ni alteró el archivo.

### Desvinculación comprobada de la tabla activa

La vtable de GridWorld (0x010013BC) contiene en +0x0C el getter 0x4AD900, que devuelve LEA EAX,[ECX+0x500]. Es el mismo subobjeto empleado por la ruta ordinaria de acceso 0x89C0D0. El acceso selecciona el bloque en 0x89C100–0x89C106 a través de subobjeto+0x08; cuando está ausente retorna el slot global vacío 0x1223D20, no una celda. El índice de bloque en esa ruta es (((y >> 9) - 0x100) & 0x1FF) * 512 + (((x >> 9) - 0x100) & 0x1FF). No confundir la máscara de bloques con la máscara de 256 usada en otras tablas.

El escaneo E8 identifica una sola referencia directa a 0x740250 en .text: 0x741AB8. La función que contiene esa llamada empieza en 0x740E70. Su ABI observada recibe ECX = índice, EDX = descriptor de coordenadas/índice, un argumento de pila (byte de selección de ruta) y termina con RET; el caller limpia cuatro bytes. Dos referencias directas: 0x74226E (push 0) y 0x743E43 (push 1). La primera procede del getter virtual +0x0C llamado en 0x7421DB, guarda el índice en [EBP-0x10] y comprueba la entrada de bloque en 0x74224B. En 0x742257 carga ese índice en ECX y en 0x742263 carga el descriptor en EDX.

Secuencia verificada en 0x740E70:

1. 0x740E9D–0x740EAB conserva descriptor e índice en [EBP-0x134] y [EBP-0x138]. 0x740F0C–0x740F16 comprueba que la entrada del bloque existe.
2. 0x740F8F–0x740FA5 recupera el puntero de la tabla desde índice+0x08, y lo guarda en [EBP-0x108], que corresponde a +0x04 de la estructura temporal iniciada en [EBP-0x10C]. Las coordenadas de bloque se multiplican por 512; se establece rectángulo de 512 por 512 en 0x740FE6/0x740FF0.
3. 0x74194B–0x741959 llama a 0x89C3F0 con ECX = índice original, descriptor original en pila y valor nuevo cero. En 0x89C401–0x89C415 se calcula el slot de bloque y se escribe el nuevo valor. La rama de retirada 0x89C46C–0x89C472 vuelve a escribir cero; la función recalcula límites/conteo y retorna RET 8. No se libera allí el objeto de bloque. La tabla activa deja de ofrecerlo.
4. Después se actualizan metadatos de región en 0x741994. En 0x741AA4–0x741AB0 se copia la estructura temporal de 0x5C bytes mediante 0x741C30 (el puntero de +0x04 se copia en 0x741C6B–0x741C6E). El caller llama a 0x740250 en 0x741AB8 y limpia los 0x5C bytes en 0x741ABD.
5. En 0x740250, [EBP+0x0C] contiene el puntero de bloque de esa estructura y se conserva en [EBP-0xA4] (0x74030F–0x740312). Se crean trabajos de serialización por 32 filas (0x74039D–0x740427) y se espera su grupo en 0x740440–0x74045A. En la rama asíncrona se captura el puntero (0x740467–0x74047E y 0x7404D9) y se lanza DeleteCellsJob en 0x7404F2. En la otra rama se invoca 0x740820 directamente en 0x7405FC. Ambas rutas llegan después de retirar el bloque de la tabla en el caller.

Conclusión delimitada: la descarga observada desvincula el bloque del índice activo antes de programar la destrucción, incluida su variante síncrona. No se demuestra exclusión de referencias previamente cacheadas por otros subsistemas ni se garantiza que todas las formas de eliminación de regiones pasen por esta ruta. El puente no debe conservar punteros de bloque fuera de su fase ni recorrer los bloques retirados. La tabla térmica sí necesita retirar sus identidades al destruir objetos, incluso si el bloque ya no es visible.

### Candidatos de ciclo de vida ordinario

Se corroboró la vtable primaria y su slot 0 de cada una de las cuatro clases, y se escanearon los llamadores directos del constructor 0x70F450.

| Clase | Llamada al constructor base | Destructor virtual | Acción observada |
|---|---|---|---|
| CSolidCell | 0x71C037 | 0x70D1F0 | Instala vtable ICell y libera con operator delete si flag bit 0. |
| CLiquidCell | 0x70AE41 | 0x70AF20 | Llama a 0x70AF80 antes de liberar condicionalmente. |
| CGasCell | 0x70A4AC | 0x70A570 | Instala vtable ICell y libera condicionalmente. |
| CFireCell | 0x709F1F | 0x709F90 | Instala vtable ICell y libera condicionalmente. |

0x70F450 recibe this en ECX y puntero de material en [EBP+0x08]; inicializa +0x14 en 0x70F499, devuelve this en EAX (0x70F4EF) y RET 4 (0x70F502). Las cuatro referencias E8 directas encontradas coinciden con las de la tabla. Constituye un candidato común para invalidar generaciones previas de un puntero reutilizado. No se debe acceder a la vtable derivada antes de que termine su constructor.

Los cuatro destructores son funciones con this en ECX, argumento DWORD cuyo bit 0 decide la liberación y RET 4. El destructor base 0x4AC090 tiene un patrón semejante. Para líquido, 0x70AF80 es una rutina adicional sin argumento de pila: limpia el recurso asociado +0x3C y, en una rama, lo incorpora a un contenedor usando LOCK XADD en 0x70B015; después restaura vtable ICell y limpia +0x3C (0x70B023–0x70B029). Su única referencia directa E8 localizada es 0x70AF26. El escaneo no cubre llamadas virtuales, tail jumps, copias o rutas excepcionales. La ruta de descarga ya documentada invoca slot 0 en 0x7407EB para celdas no rígidas, así que pasa por los destructores virtuales de sus instancias. No colocar un único hook en operator delete ni asumir que el destructor base es llamado por todos los derivados: los cuerpos examinados de sólido, gas y fuego restauran directamente la vtable base.

### Contrato de primera integración: propuesto, no implementado

Se verificó de nuevo 0x71A7BF (CALL a 0x71CD10) y retorno 0x71A7C4, antes de iniciar el trabajo físico en 0x71A7F2. La espera previa de GridWorld+0x4F8 en 0x71A708 y su puesta a cero en 0x71A70D son condicionales a la existencia de GridWorld+0x530. 0x84C3A0 espera un contador de 64 bits del programador mediante LOCK CMPXCHG8B; su sola existencia no permite usarlo como exclusión global (posibilidad de trabajos adicionales y de bloqueo recursivo).

Decisión de implementación provisional: separar la integración de fase y la de vida. Primera entrega funcional conjunta de etapa 3/4, dentro del mod existente, sin mutación de material:
- Puente de fase acotado a la llamada original 0x71A7BF y continuación 0x71A7C4. Conservar semántica original, ABI, flags, registros y estado SIMD/FPU que pueda estar vivo. No llamar Lua desde workers. No introducir espera global.
- Registro lateral disperso de temperaturas con identificación por instancia; sincronización nativa para altas/bajas que pueden ejecutarse fuera de la fase, invalidación de generación al construir y al destruir. No mantener referencias nativas prestadas después de la fase. La reutilización de puntero no debe recuperar datos previos.
- Solicitudes limitadas a celdas ordinarias activas y resolución/validación de identidad dentro de la fase propietaria. No recorrer tablas en descarga, no operar sobre el slot vacío global, no asumir cobertura de Box2D. Si no se prueba propiedad/vida, rechazar la operación. Las mutaciones del motor se aplazan hasta etapa 6, no se instalarán por anticipado.
- Guardas de compilación/firmas y una instalación que no deje un conjunto parcial de hooks. Elegir mecanismo nativo compatible con la infraestructura existente, no duplicarla sin motivo. No introducir un hook sin consumidor funcional.

Estado: la investigación de desvinculación de la ruta examinada queda cerrada y los candidatos de vida quedan identificados. Etapa 3 sigue abierta porque todavía no se ha instalado el puente y no se ha establecido cobertura de todas las rutas de vida/acceso. Próxima entrega debe centrar el esfuerzo en el puente funcional acotado y el almacenamiento inicial, no en ampliar indiscriminadamente el mapa estático; si no se pueden resolver las garantías, explicitar la ruta concreta no cubierta y no habilitar la operación afectada. No se ejecutó Noita ni se añadió código, pruebas, diagnósticos o mods auxiliares. No hay validación física.


## Primera implementación funcional acotada — etapas 3/4 (2026-11-29)

Se modifica la estrategia anterior porque la exclusión global de 0x71A7C4 no está demostrada. Se adopta el punto de visita de cada celda ya poseída por el trabajo de simulación; no se recorre ni se muta la cuadrícula. Se añade código de producción dentro de spellcraft/extensions/thermodynamics y se instala en init.lua durante inicialización, siguiendo la infraestructura LuaJIT FFI/Windows x86 existente. Sin DLL externa ni dependencia nueva. El autor no ha probado aún el código en Noita. 

### Evidencia y detours

SHA-256 del ejecutable recuperado, medido en esta sesión: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se verificaron con objdump y lectura directa de PE los bytes originales y contextos de los ocho puntos. Constructor 0x70F450 (5 bytes: 55 8B EC 6A FF), destructores de sólido 0x70D1F0, gas 0x70A570, fuego 0x709F90 y base 0x4AC090 (7 bytes: 55 8B EC F6 45 08 01), líquido 0x70AF20 (6 bytes: 55 8B EC 56 8B F1). Visitantes 0x72A5D7 y 0x72A691 (8 bytes: 8B 06 8B CE FF 44 24 2C). Los últimos dos puntos ejecutan antes de la llamada virtual de simulación +0x54; ESI contiene puntero no nulo, EBX la X, y [ESP+0x28] contiene Y tras el PUSH precedente. Tras PUSHFD/PUSHAD se lee [ESP+0x4C]. Se contrastaron los dos bucles completos (0x72A58F–0x72A641 y 0x72A648–0x72A6FB). El código reconoce exclusivamente las cuatro vtables ordinarias documentadas. No añade acceso a coordenadas que el motor no esté procesando. La visita se limita a una operación sobre memoria lateral propia. Los trampolines restauran registros y flags antes de repetir instrucciones desplazadas, no usan SIMD/FPU, y saltan por rel32 a la continuación.

Se escanearon las referencias absolutas a las vtables ordinarias: sólido 0x71C046, líquido 0x70AE63 y 0x70AFAC (limpieza adicional), gas 0x70A4CD, fuego 0x709F41, base ICellBurnable 0x70F48F. Se invalidan entradas por puntero al iniciar construcción/destrucción; no se exponen punteros al consumidor ni se crea una generación numérica externa. La cobertura de estas rutas se demuestra estáticamente para las clases y llamadas estudiadas, no para cualquier copia, destructor excepcional o clase no identificada. La tabla no sigue una celda reemplazada por otra. La descarga observada llama al destructor virtual, eliminando la temperatura; no se serializa.

### Implementación y contrato interno

native.S es el código x86; code.lua contiene el bloque ensamblado de 1344 bytes con relocaciones explícitas. native.lua valida PE, instrucciones y contextos, prepara páginas antes de publicar todos los saltos, verifica la publicación y restaura permisos. Intenta revertir al detectar fallo de publicación; conserva memoria si no puede confirmar reversión. Reanexión solo si todas las firmas, destinos, marcador y bytes de código coinciden. No se parchea el ejecutable en disco. Instalar exclusivamente antes de iniciar simulación, no soporta instalación en caliente. Los parches viven durante el proceso (reiniciar Noita para retirarlos). No se garantiza rollback si falla una operación del sistema operativo; un fallo posterior a publicación no debe liberar memoria apuntada por los saltos. 

Almacenamiento nativo disperso: 16 384 buckets de cuatro registros de 16 bytes, máximo teórico 65 536 entradas (1 MiB), rechazo si un bucket está lleno; 4 KiB de cabecera y 4 KiB de código. Temperatura double Celsius (finita y no menor que -273,15). LOCK BTS y escritura de liberación protegen el buzón y tabla, incluidas invalidaciones de workers. Los caminos sin solicitudes y sin temperaturas evitan la llamada al núcleo; aun así los detours añaden overhead a cada visita y no se ha medido. 

Acceso interno: cargar native.lua y llamar attach() para reconectar sin modificar instrucciones. El proveedor retornado tiene set(x,y,celsius) y get(x,y) que encolan una única operación global; devuelven true si aceptada, nil con motivo si rechazada. poll() devuelve idle, pending, ok con el valor, unset si la celda no tiene temperatura, capacity, unsupported o invalid. El resultado final se consume al consultar. cancel() cancela la solicitud pendiente o descarta el resultado sin revertir una escritura ya ejecutada. reset() borra datos y solicitudes durante OnWorldInitialized, encadenando la callback existente. Una coordenada vacía/inactiva puede permanecer pending hasta cancelación. La operación se aplica a la celda que ocupa la posición cuando el motor la visita, no necesariamente la que estaba allí al encolar. Un solo consumidor a la vez: no es una API pública definitiva. No se ejecuta Lua en hilos nativos. No se modifica el byte de combustión ni se escribe en objetos o celdas del juego. No hay temperatura ambiente automática, transferencia, estados, interfaz visible ni azerita todavía.

### Verificación y límites

Se ensambló native.S con GNU as --32 y objcopy -O binary -j .text; objdump -r no muestra relocaciones ELF, pues el instalador resuelve marcadores explícitos. SHA-256 del bloque original: b97bc2a9f2593a1887e4132488d03587e24b7ad6f3886c25f8cb1c0fa886caa5. FNV-1a 32 bits dc7d9733 cotejado para los bytes destinados a code.lua. Se comprobó sintaxis de native.lua con texluac -p sobre la copia local y se inspeccionaron código ensamblado, desplazamientos de marcadores, ABI de las funciones de buzón y contextos del PE. No se ha ejecutado código Windows ni Noita; no afirmar que los hooks funcionan en juego, que la exclusión global está resuelta o que el ciclo de vida es exhaustivo. No se añadieron scripts de prueba/sondas. Próximo paso: validación manual de compatibilidad general en juego normal; completar etapa 4 con procesamiento masivo/propiedades térmicas por material y revisar coste de invalidaciones, capacidad, cobertura excepcional y semántica de transformación antes de ampliar a etapa 5/6.


## Etapa 4 — temperatura inicial implícita por material (2026-11-29)

El autor comunica «funciona el juego, podemos continuar» después de instalar 40337bdceeb3c1356f64ff53d91daf91e9dcd891. Se registra compatibilidad funcional general en juego normal. La implementación no tiene efecto visible y el instalador puede desactivarse al fallar sus guardas: la comunicación no prueba por sí sola que los ocho hooks estén instalados ni que se hayan ejercitado lecturas/escrituras.

V2 mantiene los ocho detours y las firmas de V1. Se añade un registro de temperaturas por material, independiente de las temperaturas particulares. Cuando se consulta una celda ordinaria visitada sin override, el código nativo lee su puntero de material en +0x14 y su ID DWORD en +0x30, valida ID 1..65535 y consulta el perfil. Se conserva la precedencia de un override individual. Si no existe perfil ni override, el resultado es unset. No se asigna un registro individual para cada píxel que comparte el perfil. La lectura implícita sigue ocurriendo bajo el lock y dentro de la visita nativa de una celda; no se recorren ni mutan celdas adicionales. El ID cero (aire) no tiene perfil.

El proveedor interno añade set_material_default(material,celsius) y clear_material_default(material), donde material puede ser un ID numérico válido en el rango o un nombre exacto resuelto con CellFactory_GetType y CellFactory_GetName; las llamadas devuelven true o nil/motivo. Los IDs numéricos se validan por rango, no por existencia en el registro. Las temperaturas son double finito y >= -273,15 °C. Los cambios de perfil se aplican a futuras consultas que no tengan override; no cambian overrides existentes. No es una temperatura inicial almacenada e inmutable por instancia, sino un valor implícito actual por material. No se definen perfiles arbitrarios, ni temperatura ambiente, ni valores de azerita. Los perfiles se limpian con los overrides en OnWorldInitialized y deberán configurarse en cada mundo por consumidores de la futura API. No se expone aún una API pública ni se integra un consumidor de contenido.

El registro de perfiles ocupa 1 MiB adicional: 65536 entradas de 16 bytes (ID 0 reservado) desde storage+0x101000. Total de datos y cabecera: 0x201000 bytes, más 4 KiB de código. La tabla de overrides mantiene su capacidad teórica anterior, colisiones y limitación de buzón único. Se cambia el marcador a SPELLCRAFT_EXT003_CELL_V2 para rechazar reanexión de V1. Es necesario cerrar completamente Noita antes de actualizar; no se reescriben detours activos.

Verificación real: sha256sum de noita.exe coincide con 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se revisaron los ocho sitios mediante objdump, los encabezados PE y ambas rutas de visita; la lectura nativa de material+0x30 se observa en 0x71A90A y el getter de material en 0x4AC0D0. Se identificaron cadenas CellFactory_GetType y CellFactory_GetName en el binario. Se ensambló el tramo adicional con GNU as --32, se verificó que no tuviera relocaciones ELF, se extrajo con objcopy y se desensambló; la rama de 0x31F salta a 0x540, el configurador entra en 0x5A0 y retorna conforme a cdecl. Se verificó la base binaria V1 contra su SHA-256, se sustituyó la rama y el contador de limpieza en 0x523, y se añadió el tramo nuevo. SHA-256 del bloque resultante de 1536 bytes: 4c3bd26f194002dd776a1662197afcbe2466c1d8f9c3d92a1ef2082254042e38; FNV-1a a44c559f comprobado en los bytes destinados a GitHub. Se actualizaron native.S, code.lua y native.lua consistentemente; el ensamblado completo de native.S V2 y la sintaxis/ejecución Lua V2 no se han comprobado en el runtime del juego. No se añadieron pruebas ni diagnósticos. Pendientes: operaciones masivas, eliminación selectiva de override, coste de contención, cobertura de identidad, persistencia, transferencia y cambios de estado. Etapa 4 permanece en curso.


## Etapa 4 — operaciones rectangulares y capacidad de almacenamiento (2026-11-29)

V3 conserva los ocho puntos de interceptación originales. Se reconstruye el bloque ensamblado completo, en vez de aplicar parches parciales al blob anterior. Se conserva el modelo de intervención durante la visita nativa de una celda ordinaria, sin acceso adicional a la cuadrícula.

### Operaciones y contrato interno

Además de set(x,y,celsius), get(x,y), set_material_default y clear_material_default, el proveedor añade clear(x,y), set_rect(x,y,w,h,celsius), clear_rect(x,y,w,h) y finish_batch(). El rectángulo está anclado en (x,y), con ancho y alto enteros de 1 a 64, ambos inclusive como dimensiones; las coordenadas cubiertas son x..x+w-1 e y..y+h-1. Las funciones rechazan desbordes del rango int32, temperaturas no finitas o inferiores al cero absoluto y solicitudes concurrentes. El buzón admite una sola solicitud global a la vez, individual o rectangular; no hay lectura rectangular en V3. 

Un bitmap de 4096 bits, protegido por el mismo lock que la tabla, marca cada coordenada visitada una sola vez por operación. Se calcula el índice relativo como (y-y0)*w+(x-x0), tras comprobar ambos límites otra vez bajo el lock. No se confunde una coordenada visitada con una celda distinta: una celda móvil puede ocupar varias posiciones durante un lote; otra celda que llegue posteriormente a una posición ya atendida no recibe esa misma orden. No es una instantánea ni una operación atómica sobre toda la región. Las celdas de tipo no reconocido cuentan como unsupported; las posiciones vacías o no actualizadas por el motor permanecen pendientes. No se fuerza actualización del mundo.

poll() conserva estados de la operación individual; clear elimina el override y, si ya no existe, también devuelve ok (valor 0 para clear, no temperatura resultante). Posteriores get vuelven al perfil implícito del material, si existe. Para lotes, poll() devuelve pending o complete más una tabla de contadores: remaining (posiciones no atendidas), ok (posiciones atendidas con éxito, incluida limpieza sin override), capacity (bucket lleno) y unsupported (clase no admitida); visited = ok+capacity+unsupported. Complete significa que todas las posiciones se atendieron, no necesariamente que todas tuvieron éxito. finish_batch() devuelve partial con los mismos contadores si aún faltan posiciones, termina la solicitud y conserva las escrituras ya ejecutadas. Si el lote ya finalizó, devuelve complete. No es una reversión; cancel descarta la solicitud/resultado sin deshacer efectos. Las operaciones individuales no se fuerzan mediante finish_batch. Se mantiene el alcance global del buzón y el contrato de un consumidor a la vez; no se declara API pública aún.

### Almacenamiento y concurrencia

Se amplía el asociativo de overrides a 16384 buckets de ocho entradas de 16 bytes, capacidad teórica 131072 registros y 2 MiB de memoria. El hash ahora desplaza el puntero dos bits en vez de cuatro; las colisiones siguen pudiendo agotar un bucket antes de llenar la tabla. El constructor y los destructores invalidan las ocho entradas posibles del bucket, y clear permite reutilizar su espacio. El perfil de material conserva 65536 registros de 16 bytes (ID 0 reservado) en +0x201000, 1 MiB. Total de tablas: 3 MiB; datos más cabecera 0x301000 y página de código 4 KiB. Reset limpia exactamente 786432 DWORD desde +0x1000 y no requiere borrar el bitmap por separado, pues submit lo reinicializa antes de publicar el siguiente estado pending. El código nativo de visita, invalidación, submit, poll y configurador usa el lock previo; los filtros previos al lock solo descartan visitas y sus condiciones se comprueban otra vez bajo lock. No se garantiza una tasa concreta ni ausencia de contención. El almacenamiento sigue ligado a puntero con invalidación en las rutas identificadas; cobertura excepcional y persistencia siguen pendientes.

### Verificación y límites

Se verificó SHA-256 de la copia de noita.exe (808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd), encabezado PE, bytes y contextos de los ocho sitios existentes. Se revisó el flujo de ambas visitas y sus coordenadas mediante objdump -d -Mintel. Se ensambló todo native.S con GNU as --32, se verificó que objdump -r no muestre relocaciones ELF, se extrajo el código con objcopy y se inspeccionó el desensamblado resultante (saltos, ABI cdecl, bounds, bitmap, offsets de tabla y de relocaciones). SHA-256 del bloque de 2304 bytes: f50b99acde83d66bc8b81782c6a4de40080aaefcf1aa1e1c839d0e69e1116a5a. Se cotejaron FNV-1a 955a64ea del blob y 8be5150b del fuente exacto de 6882 bytes antes de crear el commit. Los marcadores de almacenamiento y vtables fueron reubicados en el instalador según el bloque ensamblado. El marcador V3 y tamaño de datos nuevos impiden reanexión a V1/V2; cerrar completamente Noita antes de actualizar. No se ejecutó el juego ni se comprobó el proveedor Lua V3 en runtime. No se incorporan pruebas, sondas o infraestructura de diagnóstico. No hay perfiles de materiales configurados automáticamente ni efectos visibles nuevos. La etapa 4 alcanza su primer alcance funcional de almacenamiento y lotes, pero sigue pendiente de confirmación específica y revisión de rendimiento/ciclo de vida. Siguiente: etapa 5, transferencia entre celdas y fuentes con garantías de acceso a vecinos, sin mutación de material antes de etapa 6.


## Etapa 5 — intercambio térmico con fuentes (V4, 2026-11-29)

Primera entrega funcional de transferencia de calor acotada: una celda ordinaria visitada puede intercambiar energía con una fuente de temperatura fija (reservorio), sin acceder a vecinos ni escribir en objetos del motor. Se conservan los ocho detours, la capacidad de tablas y el buzón único. No se instalan nuevos hooks. V4 exige reiniciar completamente el proceso.

### Modelo y contrato interno

physics.lua implementa source_fraction(G,C,seconds), donde G es conductancia térmica en W/K, C capacidad calorífica de la celda en J/K y seconds el intervalo de contacto en segundos. Se integra la ecuación C*dT/dt=G*(Tsource-T), con parámetros constantes, usando f=1-exp(-G*seconds/C) y Tnew=(1-f)*Told+f*Tsource. Se valida C>0, G y tiempo no negativos, todos finitos; se evita desbordamiento intermedio mediante logaritmos y cancelación para tasas pequeñas con expansión local. La saturación a f=1 cuando G*seconds/C>=40 es una aproximación de precisión double. La temperatura de una fuente fija no cambia: es un sistema abierto, no conservación energética de dos celdas.

El proveedor interno añade exchange_source(x,y,target,G,C,seconds) y exchange_source_rect(x,y,w,h,target,G,C,seconds). Las operaciones encolan un contacto explícito por posición, no un proceso automático ni una tasa por frame; se aplica la misma capacidad indicada a cada posición atendida de un lote. No se asignan valores de capacidad/conductancia a materiales originales ni a azerita. La temperatura previa se toma del override o del perfil actual; si no hay ninguno, el resultado es unset. El valor nuevo se calcula dentro de la visita bajo lock. No se crea override si el valor no cambia. La rutina SSE2 preserva XMM0..2 y MXCSR, enmascara excepciones durante el cálculo y restaura el estado original, acota redondeo al intervalo de ambas temperaturas y rechaza resultado no finito. No modifica la combustión ni los materiales. La aritmética está protegida por el mismo lock, sin acceso a vecinos ni nuevas referencias prestadas. Sigue vigente la limitación de una visita por coordenada en lote (no una visita por identidad) y cierre parcial para regiones inactivas. El resultado individual ok devuelve la temperatura resultante; numeric indica error numérico. Los lotes informan además unset y numeric y los incluyen en visited. 

### Fundamentos de conducción entre dos celdas

physics.lua también incluye interface_conductance(ka,kb,area,distance), para dos mitades de igual espesor, con media armónica de conductividades y geometría explícita, y exchange_pair(a,b,ca,cb,G,seconds). Para dos celdas aisladas de capacidades constantes, la capacidad efectiva es Ca*Cb/(Ca+Cb). El factor de relajación utiliza esa capacidad y el intercambio se reparte con pesos Cb/(Ca+Cb) y Ca/(Ca+Cb); en aritmética exacta conserva Ca*Ta+Cb*Tb sin sobrepasar equilibrio. Los valores devueltos son números, no una transacción sobre celdas. No se han identificado aún todos los requisitos de propiedad simultánea de vecinos; no se aplicarán como get/set secuenciales porque una celda podría desplazarse o ser sustituida entre operaciones. Falta un mecanismo nativo de intercambio de dos identidades verificadas, con aceptación de ambos cambios o ninguno y política de orden temporal. También faltan fuentes autónomas, perfiles físicos por material, control del coste y validación dentro del juego. No hay efectos térmicos visibles ni conversiones.

### Verificación realizada

Se verificó la copia de noita.exe mediante SHA-256 (808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd), encabezados PE y los contextos de los ocho sitios mediante lectura de bytes y objdump. Se revisaron los dos bucles de visita, los seis puntos de ciclo de vida y la lectura del ID de material. Se ensambló íntegramente native.S V4 con GNU as --32, se extrajo con objcopy, objdump -r no muestra relocaciones ELF y se inspeccionó el desensamblado y los marcadores (sin desplazamiento de entradas ABI ni de relocaciones respecto de V3). Bloque de 2304 bytes SHA-256 96039a4ca56a53ffe1f1458899c246c5ea706a5e51684051e4d2fdc0d9977b17; FNV-1a 80cb9934, fuente FNV-1a 0ae24a8e. Se verificó sintaxis de physics.lua mediante texluac -p, fuente FNV-1a f3ae34ec. Se cotejan los bytes destinados al repositorio con dichos FNV. No se ejecutó el núcleo nativo ni Noita, ni se verificó la sintaxis del instalador V4 completo con intérprete. No se incorporaron pruebas, sondas o diagnósticos. Etapa 5 permanece en curso.


## Etapa 5 — contacto horizontal nativo explícito (V5, 2026-11-29)

Se añade exchange_pair(x,y,ca,cb,G,seconds) al proveedor interno. A la izquierda se toma (x,y), a la derecha (x+1,y); Ca y Cb corresponden a esos lados (J/K), G es conductancia W/K y seconds el intervalo de contacto. Requiere dos overrides individuales ya existentes; no materializa perfiles implícitos ni reserva espacio durante el intercambio. La petición comparte el buzón único, no es un proceso automático. Rechaza cruces de chunk (x módulo 512 = 511), coordenadas inválidas y parámetros físicos no válidos. Si alguna de las celdas no se visita, o las comprobaciones de contacto no se satisfacen, la solicitud puede quedar pending hasta una visita compatible o cancelación. No se cubren celdas vacías, cuerpos rígidos, contactos verticales ni cruces de región de trabajo.

### Evidencia de los slots y concurrencia

Se verificó nuevamente SHA-256 del ejecutable, cabecera PE y los ocho sitios y sus contextos. En 0x72A5C6 se carga ESI desde [ECX], 0x72A5C8 resta 4 y 0x72A5CB conserva ECX (siguiente slot) en [ESP+0x44]. En la dirección opuesta, 0x72A680 carga ESI, 0x72A682 suma 4 y 0x72A685 conserva el siguiente slot en el mismo desplazamiento. Los bucles decrementan/incrementan EBX en 0x72A638 y 0x72A6F2. La Y se conserva en [ESP+0x24] antes del PUSH de 0x72A5D3/0x72A68D y el siguiente slot en [ESP+0x44]. Con dicho PUSH, PUSHFD y PUSHAD del trampoline, se leen Y en [ESP+0x4C] y siguiente slot en [ESP+0x6C]; EDI es el objeto de trabajo (asignado desde ECX en 0x72A15C). Se pasan dirección (-4/+4) y siguiente slot a un dispatcher, sin nuevos detours. Se conserva la reproducción de las instrucciones originales y se restaura la pila antes de retornar a la simulación.

El candidato se registra bajo lock durante una visita con vtable ordinaria y override existente. Al visitar el otro lado se exige el mismo objeto de trabajo, otra coordenada, distinto puntero, el mismo slot previo que resulta de la aritmética de la fila, y que los slots actuales aún contengan los punteros observados. La muestra puede renovarse si no coinciden. Nunca se desreferencia el puntero retenido de la primera celda; el slot previo que se lee se deriva del slot nativo actual, y solo tras verificar coincidencia. Se vuelve a buscar el registro lateral de la primera identidad. La invalidación de ciclo de vida elimina además el candidato correspondiente, y cancelación/reset lo descartan. No se utiliza 0x71A7C4, ni se llama a Lua desde un worker, ni se escriben objetos del motor.

Esta comprobación limita el riesgo de trabajar con datos obsoletos y evita el acceso al objeto vecino por un puntero prestado. No constituye una barrera global: el lock protege memoria lateral, no la cuadrícula nativa, y no se ha demostrado que otro subsistema no pueda mover una celda después de verificar el slot ni que todas las rutas excepcionales de vida estén interceptadas. El contacto es muestreado durante visitas, no una instantánea simultánea certificada del mundo. Las capacidades son explícitas, no derivadas de materiales que puedan haber cambiado in situ. No se presenta como conducción universal ni como propiedad completa de vecinos.

### Transacción térmica

physics.lua centraliza pair_fractions, calculando ambas fracciones del mismo factor de relajación y rechazando underflow asimétrico de las fracciones cuando el factor es positivo. La operación aislada exchange_pair del módulo matemático reutiliza estas fracciones. El proveedor nativo transporta los dos double a la entrada cdecl en 0xC80 del bloque propio. Al comprobar ambas identidades, pair_compute en 0xB00 calcula los dos resultados bajo el mismo lock antes de escribir. Conserva XMM0..5 y MXCSR; rechaza resultados no finitos antes de almacenar cualquiera y limita el redondeo al intervalo original. La conservación Ca*Ta+Cb*Tb es matemática, sujeta a redondeo de doble precisión. Ambas escrituras se publican juntas respecto de los consumidores de la tabla; no hay modificación de materia. 

poll() devuelve pending, unset, unsupported, numeric o ok con tabla {left=temperatura, right=temperatura}, y consume el resultado terminal. finish_batch no termina una petición de par. cancel cancela o descarta resultado sin revertir un intercambio completado. Se mantiene el funcionamiento anterior del buzón y de las fuentes/lotes. Cambia el marcador a V5 y el tamaño del bloque x86; es necesario reiniciar completamente Noita. 

### Verificación y pendientes

Se comprobó SHA-256 de noita.exe: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se desensamblaron las dos rutas de visita y la inicialización/limitación de los rectángulos de trabajo en 0x72A150–0x72A4C2. Se verificaron todos los bytes/contextos de las firmas originales y valores de cabecera PE mediante lectura directa del archivo. Se ensambló el fuente x86 completo con GNU as --32, se extrajo mediante objcopy, objdump -r no muestra relocaciones ELF, se revisó el desensamblado de trampolines, despacho, búsqueda, transacción y ABI. SHA-256 del bloque de 3392 bytes: 121e34f69cd09a563ad40e0dc22f8e93db0177afa089c4d6bc93f8070d4d321f; FNV-1a 3bab4651. Fuente de 13304 bytes FNV-1a 8795b3ae, módulo matemático FNV-1a 871ee154, comprobado con texluac -p. Se cotejan los bytes y fuentes destinados al repositorio con esos resultados. No se ejecutó Noita ni el núcleo Windows; el instalador Lua completo no se comprobó con intérprete en esta sesión. No se añaden pruebas, sondas o infraestructura diagnóstica. Etapa 5 sigue en curso: reserva transaccional para perfiles implícitos, contactos verticales y entre regiones, programación autónoma con coste acotado, materiales físicos y cobertura de vida. No hay efectos nuevos visibles ni fuentes configuradas automáticamente.


## Etapa 5 — reserva conjunta de temperaturas implícitas (V6, 2026-11-29)

Se conserva el contrato de exchange_pair(x,y,ca,cb,G,seconds) y sus límites horizontales de V5. Ya no se exige que ambas celdas tengan overrides: se consulta primero su registro individual y, si no existe, el perfil de material. Una celda sin ninguna temperatura devuelve unset. La primera muestra guarda los bits de temperatura y la dirección del registro de perfil cuando procede; no retiene el material nativo para desreferenciarlo después. Al llegar la segunda visita se comprueban de nuevo los slots, el worker, los dos punteros distintos, la existencia del registro individual o perfil de la primera muestra y la igualdad de sus bits térmicos. Un perfil modificado o eliminado invalida esa coincidencia. La invalidación de identidad, reset y cancelación de V5 siguen vigentes.

El cálculo se hace en dos registros temporales de 16 bytes (+0x400 y +0x410 de la cabecera), reutilizando pair_compute. Después se buscan los dos destinos, sin escribir la tabla real: un override existente o un slot libre en el bucket de ocho entradas. Si ambos comparten bucket, la segunda reserva excluye el destino de la primera. No se ocupa ningún registro cuando la temperatura no cambia. Si cualquiera de los dos destinos no puede reservarse, poll devuelve capacity y ninguna temperatura de la tabla cambia. Los resultados no finitos también se rechazan antes de escribir. Solo tras ambas reservas se aplican los dos cambios bajo el lock compartido. Esto constituye una actualización conjunta de la tabla lateral, no una transacción sobre la cuadrícula del motor. Se conserva su capacidad teórica de 131072 entradas, perfiles existentes y buzón único.

Límites: se conserva el modelo de contacto muestreado; no se ha demostrado que la primera celda conserve su material durante toda la ventana, especialmente ante cambios in situ, ni que todos los subsistemas respeten la propiedad de la fila. La revalidación del perfil verifica el registro propio de SpellCraft, no el ID actual del material de una celda retenida. No se introduce una desreferencia adicional de esa celda. El contacto vertical sigue excluido: no se demostró control simultáneo de filas distintas, y no se adopta aritmética de slots vertical sin esa evidencia. No hay cambios de estado, fuentes automáticas, propagación autónoma ni nuevos puntos de interceptación.

Verificación realizada: SHA-256 de noita.exe coincide con 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se contrastaron los ocho bytes de entrada originales con el PE y se revisó el desensamblado de ambos bucles (0x72A5A5–0x72A6FD), con avance horizontal de cuatro bytes. Se ensambló con GNU as --32 el salto sustituto en 0x940 y el nuevo tramo desde 0xD40, con las etiquetas de destino a sus posiciones V5; objdump -r no presenta relocaciones ELF y se revisó el desensamblado. Fuente del tramo FNV-1a 6958abc9; bloque aislado con padding FNV-1a 534c073c. Se verificó el bloque V5 contra FNV-1a 3bab4651, se sustituyó su rutina de par y se anexó el nuevo tramo; el bloque compuesto de 4352 bytes tiene FNV-1a b1acd953. Se cotejaron todos los marcadores de relocación. No se ha recompilado independientemente el fuente combinado completo, ni se ha ejecutado el núcleo en Windows/Noita. La página de código reservada pasa a 8 KiB y el marcador a V6; reiniciar Noita por completo antes de actualizar. No se añaden pruebas, sondas, diagnósticos ni otros mods. Etapa 5 sigue en curso.


## Etapa 5 — contacto vertical acotado y caducidad de muestras (V7, 2026-11-29)

### Evidencia de la ruta de filas

Se recuperó el ejecutable local y se verificó SHA-256 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd. Se examinó con objdump -d -Mintel 0x72A150–0x72A710 y 0x89C0D0–0x89C140. La primera función carga el límite superior del recorrido en 0x72A53F, conserva Y en [ESP+0x24] y desciende por las filas con DEC ESI en 0x72A6FD, almacenamiento en 0x72A6FE y comparación/salto en 0x72A702–0x72A706. Cada fila obtiene su slot inicial por 0x89C0D0 (llamadas 0x72A5B1 y 0x72A66A); ese accesor construye (Y&511)*512+(X&511) y escala por cuatro en 0x89C11A–0x89C12E. Dos filas contiguas de la misma columna dentro del mismo bloque difieren por 2048 bytes. Se verifican las firmas PE y los bytes/contextos de los ocho detours previos, más el prólogo de 0x72A150: 55 8B EC 83 E4 F8; contexto posterior 83 EC 4C 53 56 57 8B F9 8D 4F 08.

### Alcance funcional

El proveedor conserva exchange_pair(x,y,ca,cb,G,seconds), y añade exchange_pair_vertical(x,y,ca,cb,G,seconds), que intenta el intercambio entre (x,y) superior y (x,y+1) inferior. Rechaza cruce de chunk (Y módulo 512 = 511). Se usan capacidades y fracciones explícitas como en V6. Para un par vertical, solo acepta una muestra inferior seguida por visita superior del mismo worker, dos identidades distintas, y coincidencia del slot inferior previamente observado con slot superior +2048. Revalida el contenido del slot y los registros laterales como V6; no desreferencia el objeto retenido. El filtro barato de coordenadas precede al lock y se vuelve a comprobar dentro. Conserva cálculo en scratch, reserva conjunta y rechazo sin modificar temperaturas ante falta de capacidad. poll devuelve ok con {top,bottom} para verticales y {left,right} para horizontales. Pending puede persistir si las visitas necesarias no ocurren o no coinciden.

Se añade un noveno detour en 0x72A150 (RVA 0x32A150), puente en offset 0x1200 del código propio. Bajo el mismo lock invalida la muestra pendiente de ese worker al entrar en una nueva ejecución del recorrido. Reproduce los seis bytes del prólogo (PUSH EBP; MOV EBP,ESP; AND ESP,-8, equivalente en codificación) y salta a 0x72A156; preserva registros y flags antes de reproducir las instrucciones. No invoca Lua ni altera celdas. La intención es excluir la reutilización de una muestra por invocaciones sucesivas del mismo worker, no imponer una barrera general. La ruta de horizontal también se beneficia. Se sigue sin demostrar ausencia de acceso concurrente por otros subsistemas, cobertura completa de identidad ni que el material de la primera muestra no cambie in situ. Las rutas de sólido 0x70D229 y líquido 0x70D0CC escriben el puntero de material; se comprobaron estáticamente pero no se interceptan en esta entrega. No se habilita contacto entre bloques ni simulación autónoma.

### Verificación y límites

Se ensamblaron los tramos nuevos de poll (0x740), pair_submit (0xC80), contacto (0xD40) y prólogo del worker (0x1200) mediante GNU as --32 con las etiquetas de los destinos V6 en sus posiciones conocidas. Se extrajo .text con objcopy, objdump -r sin relocaciones ELF y se inspeccionó el código generado con objdump y nm. Bloque aislado de 4736 bytes (padding incluido) SHA-256 254f463cef73c51811026375ad311f3b226ded4cf4afac7e114967f944a1558b, FNV-1a 1130d7fc. Se cotejaron los tres fragmentos de fuente destinados al repositorio con sus FNV (50581734, 1dfd2816, e29d1f9f). Se verificó V6 contra FNV b1acd953 y se compuso el bloque de V7 con los cuatro tramos; FNV-1a d35b2c57. Se comprobó el conjunto completo de marcadores, incluido el nuevo destino 0x1241. No se recompiló de manera independiente todo el fuente combinado ni se ejecutó Noita o el núcleo Windows en esta sesión. No se comprobó el instalador Lua con intérprete. Sin nuevos materiales, fuentes predeterminadas, efectos visibles, pruebas automatizadas o sondas. El marcador V7 exige reiniciar Noita por completo al actualizar. Etapa 5 en curso.


## Etapa 5 — perfiles físicos y planificación recurrente (2026-11-29)

Se añade configuration.lua y scheduler.lua dentro de extensions/thermodynamics, sin cambiar el código máquina, instalador ni los nueve detours de V7. El nombre de la versión nativa sigue siendo V7. El planificador prepara contactos recurrentes y delega sus cálculos y escrituras al proveedor nativo existente; no implementa un segundo simulador de píxeles en Lua.

La configuración contiene materials (claves: nombres exactos de Noita) y contacts (lista densa). Cada perfil declara temperature en °C, conductivity en W/(m K) y heat_capacity en J/K por celda. Se exige temperatura finita >= -273,15, conductividad no negativa y capacidad estrictamente positiva. Los contactos de par declaran material_a, material_b, axis, x, y, area en m², distance en m y seconds como duración física del contacto. La conductancia se calcula con interface_conductance del módulo physics. Las fuentes declaran material, target, conductance, coordenadas y dimensiones opcionales 1..64; se usa la capacidad del perfil declarado por posición. Ambas clases requieren interval_frames y admiten timeout_frames (30 por defecto; 1..3600 permitido). Se valida la geometría, parámetros numéricos, límites int32, lista densa y fronteras de chunk antes de registrar temperaturas por defecto. Máximo provisional de 256 perfiles y 256 contactos. No se asignan valores de Azerita ni materiales originales.

En OnWorldInitialized se conserva el callback previo, se limpia el proveedor, se carga y valida la configuración, y se registran los defaults por orden de nombre. Un fallo de carga/validación/registro impide activar el planificador y limpia las asignaciones parciales de esa inicialización. OnWorldPostUpdate conserva su callback previo y llama al planificador con GameGetFrameNum. No se toca la cuadrícula desde Lua. El planificador mantiene una única solicitud propia en curso: alterna contactos preparados en orden circular, intenta como máximo una solicitud por frame y consulta únicamente mientras tiene una solicitud propia. Las fuentes pendientes se cierran parcialmente al vencer el plazo; los pares se cancelan. Se reprograma a partir del frame de finalización/abandono, sin acumular tiempo de atraso ni repetir solicitudes en el mismo frame. El timeout no revierte efectos ya completados. Se preserva la restricción de un consumidor exclusivo del buzón: no combinar solicitudes externas con este planificador sin arbitraje. No se garantiza frecuencia efectiva si una región no se actualiza o el buzón está ocupado.

Los nombres de materiales de un contacto **declaran los parámetros físicos esperados**. No constituyen un filtro nativo de identidad/material: el proveedor V7 puede aplicar ese contacto a otra celda ordinaria que llegue a la posición. Usar únicamente en regiones de composición conocida; no habilitar difusión general con ese supuesto. Tampoco se resuelve todavía la estabilidad del material de la primera muestra, el descubrimiento de vecinos, los cruces de chunk ni la conservación frente a transformaciones nativas. La duración física del contacto es explícita, no se deduce del tiempo real ni del número de visitas. El planificador automatiza contactos configurados, no una simulación autónoma universal. La configuración entregada está vacía: no hay efectos nuevos ni solicitudes térmicas recurrentes por defecto.

Verificación de esta entrega: se leyó el contrato V7 en el repositorio, se revisó la lógica de estados y se comprobó sintaxis de los dos nuevos módulos mediante texluac -p en el entorno local. SHA-256 scheduler.lua 33852176485ac86c5944f93f819eb68ac489b98927565c00fa347d133807c216; configuration.lua 4c4e19a866401b44b0d00ee14599ca575935766770b59d65fd26ef69ab2d5dd4. FNV-1a 9e7d1343 y 820fbe2d respectivamente, cotejados antes de publicar. Se revisó la composición de callbacks en init.lua; no se ha ejecutado el planificador ni validado el init completo con intérprete. No se recompiló ni modificó V7. No se ha ejecutado Noita. Sin pruebas automatizadas, sondas, diagnósticos ni mods adicionales. Etapa 5 sigue en curso.


## Etapa 5 — reconocimiento de materiales y descubrimiento regional (V8, 2026-11-29)

V8 obtiene el ID real durante la visita de una celda ordinaria, desde cell+0x14 y material+0x30 (DWORD, rango 1..65535, 0 no representable). Una lectura get que termina ok devuelve adicionalmente el ID como tercer resultado de poll. Las fuentes aceptan un ID esperado opcional y los pares dos IDs esperados opcionales, en orden izquierda/derecha o arriba/abajo. Se validan durante las visitas, bajo el lock; discrepancia devuelve unsupported y se contabiliza en lotes. Las llamadas sin filtros mantienen el comportamiento anterior; el planificador exige filtros. No se desreferencia el primer objeto retenido.

Se inspeccionaron las escrituras a cell+0x14 en 0x70D229 (sólido), 0x70D0CC (líquido) y 0x4AC0C6 (setter común). Nuevos detours en 0x70D229 (89 4E 14 85 C9), 0x70D0CC (89 4E 14 8B CE), 0x4AC0C3 (8B 45 0C 89 41 14). Reproducen las instrucciones y mantienen el lock lateral durante la escritura original y la invalidación de candidato si coincide su identidad. Se conservan los overrides existentes ante cambios in situ (política energética pendiente). Cubren las tres rutas observadas, no necesariamente otras escrituras ni todos los accesos concurrentes. Doce detours; puede aumentar la contención. No se introducen conversiones propias.

configuration.lua admite kind="region", con x,y,width,height (1..64, al menos dos celdas), area,distance,seconds,interval_frames y timeout_frames. Se resuelven nombres de perfiles a IDs y se recorren contactos horizontal/vertical de la región: (w-1)*h+w*(h-1), hasta 8064 candidatos para 64×64, omitiendo cruces de chunk. Una solicitud de lectura A y otra B, ambas ok y con perfil, preceden al cálculo de G y al intercambio filtrado. Una solicitud como máximo por frame y plazo por fase. Las lecturas iniciales no fijan identidades: una nueva celda del mismo material puede participar si satisface comprobaciones durante el contacto. Los contactos explícitos y fuentes también se filtran por material real. No es barrido simultáneo ni global; regiones inactivas/vacías pueden consumir el timeout y la tasa efectiva puede ser baja. Configuración vacía, sin efectos visibles por defecto.

Verificación real de esta sesión: SHA-256 de noita.exe 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd; lectura PE confirma firmas/contextos de 12 sitios y tres campos de cabecera. Desensamblado de setters. Se ensambló el tramo incremental con GNU as --32, enlazó con ld -m elf_i386 -Ttext=0 (sin relocaciones pendientes en ELF), extrajo con objcopy y revisó el desensamblado. Parche aislado con padding 5184 bytes SHA-256 6d5fbf6dd3a54d843aa9021d76c319e6be0fd7181e77155c75b93c8d7175a2f4, FNV 827b0e2f; cotejo de bloque V7 (d35b2c57), cinco sustituciones y todos los marcadores; FNV compuesto e603b4ba. scheduler.lua comprobado con texluac -p, SHA-256 e20da2a62b7ff0aac3bf388466bd8f825b3b1a79ef9159ad61fd2d0e4d52d294, FNV d8d95f68. No se ha recompilado independientemente el conjunto completo ni comprobado sintaxis de native.lua V8 con intérprete. No se ejecutó Noita ni código Windows. No se añadieron pruebas, sondas, diagnósticos ni otros mods. Cerrar Noita antes de actualizar. Pendiente optimizar descubrimiento, revisar ciclo de vida y propiedad, y generalizar difusión. Etapa 5 sigue en curso.


## Etapa 5 — muestreo regional y lotes nativos (V9, 2026-11-29)

Se recompiló íntegramente native.S de V8 reconstruido con GNU as --32, objcopy -O binary -j .text. El fuente coincide con FNV-1a c755cabf del repositorio y su bloque de 5184 bytes con FNV e603b4ba; SHA-256 a1b96e4860f23acde0122d0e6564b58d03fa16f0ac0a426f43a9bd8e3d2e7f5c. La revisión no requiere corregir divergencias entre fuente y blob de V8. Se verificó nuevamente SHA-256 del ejecutable 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd, sus tres campos de cabecera y los bytes/contextos de los doce detours por lectura del PE. Se conservan todos los sitios.

### Muestreo regional

Operación nativa 6: scan_materials(x,y,w,h) (1..64 por dimensión), una solicitud en buzón. Reutiliza bitmap de coordenadas, comprobación de vtable ordinaria y el ID real de la celda visitada; no requiere perfil térmico ni escribe temperaturas. Almacena IDs uint16 en arreglo de 4096 entradas (índice y_rel*w+x_rel) a storage+0x301000. Cero indica desconocido/ausente/no compatible/no visitado, no aire confirmado. scan_poll(finish) devuelve pending/complete/partial, arreglo independiente de 4096 uint16 en resultado terminal y contadores de restantes, válidos, incompatibles, sin ID; el plazo permite terminar parcialmente. La copia se realiza bajo el lock antes de consumir la solicitud. No retiene punteros nativos y no es una instantánea simultánea del mundo. No provoca actualización de regiones inactivas. Las consultas genéricas no consumen este resultado.

### Lotes de contactos

exchange_batch(entries,seconds) prepara hasta 64 registros de 36 bytes (coordenadas, eje, dos IDs esperados, dos fracciones double calculadas por physics.lua). El núcleo copia los registros a +0x303000 bajo lock después de validar tamaño, eje, fronteras e IDs. Cada par se procesa mediante la transacción ya existente de V8, con comprobaciones de slots, muestra, material y reserva conjunta. Tras finalizar un par (éxito o rechazo), el núcleo carga el siguiente registro sin intervención Lua. No es ejecución simultánea; solo hay un contacto activo y el orden depende de las visitas del motor. Cada par conserva el intercambio matemático de energía con los límites de precisión, vida y concurrencia anteriores. batch_poll(finish,skip_remaining) entrega contadores de restantes, éxito, capacidad, incompatibles, sin temperatura, numérico y vencidos. El parámetro de expiración compara el número esperado de pendientes bajo lock para no cancelar un par posterior si hubo progreso concurrente. Cierre parcial deja intactos intercambios ya realizados. El estado complete indica agotamiento de cola, no éxito de todos los pares. Se preservan los métodos de operaciones individuales y de fuentes y el contrato de un único consumidor. No se permite cruce de chunk. El mapa y cola añaden 12 KiB de memoria de datos; reserva de datos+cabecera 0x304000 y código 8 KiB.

### Planificación

Las regiones configuradas usan un muestreo nativo seguido por lotes de hasta 64 candidatos por turno, con cálculo de perfiles/medias armónicas en Lua y revalidación nativa. Se reutiliza el mapa hasta 256 candidatos, 180 frames o fin de recorrido, lo primero que ocurra; se invalida si retrocede el número de frame. No se usa como autoridad sobre identidad. Se saltean IDs desconocidos, perfiles inexistentes y fronteras. El planificador hace una sola solicitud propia a la vez y un máximo de una entrega por frame; el plazo por contacto se reinicia al observar progreso y el plazo global del lote es max(timeout, min(240,timeout*count)) frames. Si no se visitan posiciones o no se satisfacen las garantías de V8, el lote puede terminar parcial; los candidatos se recorren de nuevo en siguientes ciclos. Valores de presupuesto provisionales, no rendimiento medido. La configuración sigue vacía. No se activa difusión general ni cambios de estado.

### Verificación de la entrega

Se compiló el fuente V9 completo con GNU as --32, se extrajo .text con objcopy, objdump -r no muestra relocaciones ELF y se inspeccionaron ABI, ramas, límites y marcadores del bloque resultante. Fuente FNV-1a 92e0ce0a; binario de 6208 bytes FNV-1a 8090e08d, SHA-256 9dc4deb9af33ae5751804429dc2665af8a3f898aaf9cb9a5e0ae84320038fbff. Se cotejaron los bytes y fuente que se publican con los del ensamblado completo. El planificador modificado supera texluac -p, FNV-1a d9398872. El instalador Lua se revisó estáticamente; no se ha ejecutado ni se ha verificado su sintaxis completa con intérprete. No se ejecutó código x86 Windows ni Noita. Sin sondas ni pruebas añadidas. Falta validar rendimiento y funcionamiento real, cobertura exhaustiva de vida/material, propagación autónoma global y conversiones de materia. Cerrar completamente Noita para actualizar a V9.


## Etapa 5 — activación regional automática acotada (2026-11-29)

Se amplía scheduler.lua sin cambiar el núcleo V9, el proveedor, init.lua ni los doce detours. configuration.lua admite automatic con enabled booleano (false en la distribución), radius_tiles entero 0 o 1 (1 por defecto), area, distance, seconds, interval_frames y timeout_frames (30 por defecto), usando las mismas unidades y validación física de los contactos existentes. Requiere al menos un perfil de material si se habilita. Los contactos explícitos se conservan.

Cada ocho frames como máximo se localiza un jugador vivo con la etiqueta player_unit, excluyendo spellcraft_spirit; si hubiera varios candidatos se elige el ID menor. Se usan únicamente EntityGetWithTag, EntityGetIsAlive, EntityHasTag y EntityGetTransform, APIs ya empleadas en el mod. El centro se calcula con coordenadas de celda enteras. Cada chunk de 512×512 se divide en nueve ventanas por eje, con inicios cada 63 píxeles y tamaño máximo 64 (última ventana de 8). Con radius_tiles=1 se eligen hasta nueve ventanas contiguas al jugador; con 0, solo una. La selección puede abarcar varios chunks pero cada ventana permanece dentro de uno y ningún par cruza sus límites. Se reutiliza la planificación, el mapa y la posición de recorrido de ventanas que permanezcan en el conjunto; al abandonar una ventana se descarta su estado de planificación y se cancela su solicitud propia pendiente, sin revertir efectos ya efectuados. No se borra el almacenamiento térmico de las celdas que salen de la zona. Sin jugador válido se retiran las ventanas automáticas. El retroceso de frame invalida mapas y reactiva el refresco.

Las ventanas contiguas dentro de un chunk comparten una fila/columna. La titularidad del borde excluye contactos horizontales de la fila superior compartida y verticales de la columna izquierda compartida en ventanas posteriores; si la ventana titular no está activa, esos contactos se omiten. No se deduplican fuentes/contactos/regiones explícitos que el consumidor configure además. El conjunto total contiene hasta 256 trabajos explícitos y nueve automáticos; comparten una única solicitud en curso, un máximo de una entrega por frame, los límites de 4096 muestras y 64 pares por lote y los plazos de V9. No se fuerza la visita o carga de celdas; regiones inactivas pueden terminar parcialmente. No es difusión por toda la cuadrícula ni integración de calor en tiempo real por frame; la duración física sigue siendo explícita. La geometría y presupuestos elegidos son provisionales. No se asignan perfiles ni fuentes predeterminados y no se activa por defecto.

Verificación: se cotejó scheduler.lua base V9 con la copia local (FNV-1a d9398872), se aplicaron cambios y se comprobó sintaxis del nuevo módulo con texluac -p. SHA-256 65338398072f9cfb8f3eea9ee250a520075c193d589d047a16cbb291454fc2da, FNV-1a b93b2e34; se coteja el fuente destinado al repositorio. Se revisó el cálculo de ventanas, límites de coordenadas, titularidad de borde y estados de planificación. No se ejecutó Noita ni se midió rendimiento. Sin pruebas, sondas o mods nuevos. La base de conducción de etapa 5 queda implementada en alcance regional acotado; cobertura de vida, concurrencia, cruces de chunk, rendimiento y validación real siguen abiertos.

## Preparación de etapa 6 — transiciones numéricas

Se verificó nuevamente SHA-256 del ejecutable local 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd y se revisaron mediante objdump -d -Mintel las rutas 0x72B170, 0x72AC60–0x72ACA5, 0x71B2D0 y 0x71B140–0x71B2C8. El productor threaded 0x72B170 usa ECX y cuatro argumentos DWORD, RET 0x10, y añade a +0x49C registros de 16 bytes (x, y, ID destino y byte de reemplazo). En 0x72AC7D el consumidor invoca virtual +0x20 del mundo subyacente, pasando dichos argumentos; 0x71B2D0 resuelve el ID mediante stride 0x290 y llama 0x71B140. La conversión comprueba límites y bloque cargado, y con flag de reemplazo puede llamar +0x44 en 0x71B1F7 para retirar la celda anterior. La ruta ordinaria crea mediante 0x7048C0 (llamada 0x71B28D), escribe puntero nuevo en 0x71B2A5 y devuelve EAX=puntero en 0x71B2B2. La ruta tipo 3 es distinta y devuelve NULL. No se ha instalado un hook nuevo ni invocado esas rutinas.

Contrato de diseño de etapa 6 (aún no implementado): regla direccional por material de origen y destino, umbral Celsius finito, sentido de calentamiento/enfriamiento y energía latente por celda en J. Umbrales de fusión, solidificación, vaporización, condensación y otras transiciones deben poder declararse de forma independiente; no fijar valores de materiales ni Azerita sin ficha. Se propone acumular energía de cambio de fase en el umbral antes de reemplazar, conservar el balance energético incluyendo capacidad calorífica del material de destino, y evitar oscilaciones con reglas de dirección y umbrales explícitos. La cola nativa existente no contiene identidad esperada de la celda ni energía: encolar solo coordenadas e ID no basta. Antes de activar conversiones, validar identidad/material y estado térmico en la aplicación real, asegurar transferencia de energía al nuevo registro tras el constructor/destructor, definir comportamiento si la conversión falla, y excluir tipos no cubiertos (incluido Box2D). El lock lateral no puede mantenerse al llamar una rutina que reentre en los hooks de ciclo de vida. No utilizar reemplazo directo en el worker, ni afirmar que la barrera global está resuelta. Siguiente: implementación de reglas y transacción de conversión acotada, con la evidencia de esta ruta.
