# EXT-003 — Etapa 8: rendimiento, estabilidad y persistencia

## 8.1 — Límites y ciclo de vida (2026-11-29)

Base revisada: HEAD 144b029, proveedor nativo V25, ejecutable de referencia SHA-256 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd (PE32 i386, base preferida 0x400000). Esta revisión reutiliza los contratos de memoria y hooks registrados en THERMODYNAMICS.md. No se introducen direcciones nuevas ni se modifican native.S/native.lua/code.lua. No se ejecutó Noita ni se midieron tiempos reales.

### Presupuesto de memoria

| Región desde storage | Tamaño | Finalidad |
|---|---:|---|
| 0x000000 | 4 KiB | Cabecera, lock, buzón, temporales y bitmap |
| 0x001000 | 2 MiB | 16384 buckets × 8 registros × 16 bytes |
| 0x201000 | 1 MiB | Defaults por material, 65536 × 16 bytes |
| 0x301000 | 12 KiB | Scratch de scan y batch, incluida separación hasta tabla siguiente |
| 0x304000 | 2 MiB | Energía latente asociada al registro por desplazamiento +0x303000 |
| 0x504000 | 4 MiB | Dos reglas de fase de 32 bytes por material |
| 0x904000 | 512 KiB | Capacidades double por material; ID cero reservado |
| 0x984000 | 20 KiB | Bloque de código RX V25 |

Datos: 9 977 856 bytes (9,515625 MiB); código: 20 480 bytes; reserva conjunta: 9 998 336 bytes (9,53515625 MiB), sin contar objetos Lua ni sobrecarga del sistema. El máximo teórico de 131072 overrides no garantiza admitir esa cantidad: un bucket puede saturarse con ocho identidades aunque haya capacidad libre en otros. El registro de override (puntero, dirección, temperatura) ocupa 16 bytes y su espacio de energía latente se reserva por separado. Las búsquedas/invalidados inspeccionan hasta ocho entradas bajo el lock existente. Las tablas son fijas, no crecen con el mapa; clear y las invalidaciones permiten reutilizar slots. No existe expulsión automática de un registro térmico vivo para admitir otro. Los detours siguen añadiendo coste por visita; no deducir FPS ni memoria residente a partir del tamaño reservado.

Verificación: native.S, macro life/visit_hook, bucket 0x200, acquire/release, invalidate, reset 0x840, reglas 0x504000 y capacidades 0x904000; native.lua DATA_SIZE=0x984000 y CODE_SIZE=0x5000. Reset bajo lock desactiva state +72 y active +68, limpia candidato +152 y pone a cero 0x260c00 DWORD (9 973 760 bytes) desde storage+0x1000 hasta fin exacto de datos. No es una limpieza de todo el encabezado y no sustituye las inicializaciones de cada submit. No se toca MAGIC ni el código. El coste de reset es proporcional al tamaño fijo, por sesión, no por frame.

### Rendimiento del puente

Antes, owner.update recorría hasta ocho slots y escribía heartbeat cada actualización, aun sin solicitudes. Ahora lee la secuencia compartida y, cuando aumenta, inicia un presupuesto de inspección circular de 32 slots. Cada update inspecciona hasta ocho (máximo dos admisiones, sin cambiar ese límite), descuenta exactamente los slots inspeccionados y conserva el recorrido pendiente cuando alcanza el tope de admisiones. Una nueva secuencia renueva la cobertura completa desde el cursor vigente. Cuando se agota el presupuesto y no hay nueva publicación, omite leer los slots; continúa consultando los tickets que ya admitió. No se necesita rastrear resultados d: el consumidor libera su slot al leerlo, o un productor lo reutiliza tras TTL. El heartbeat pasa de escribir cada actualización a cada 30 frames; el umbral de validez sigue en 120. Retroceso de secuencia o valor inválido detiene el transporte. Esto reduce en reposo hasta ocho lecturas de slots por frame a una lectura de secuencia y evita escrituras de heartbeat repetidas; no se afirma una ganancia medida. Se presupone la publicación serializada (sequence y registro escritos dentro del mismo callback, sin reentrada). No amplía el contrato multihilo; no es un mecanismo CAS.

### Estabilidad y ciclo de sesión

En 144b029, un retroceso de frame invalidaba tickets y recreaba el puente, pero no reiniciaba el almacenamiento nativo de overrides asociados a punteros. Se centralizan retiro e inicio de sesión en init.lua. El retiro retira la API pública, deshabilita el puente, invalida el controlador anterior mediante stop y resetea las tablas del proveedor. En OnWorldInitialized, se ejecuta antes del callback anterior y se registran perfiles/reglas después. En retroceso de frame se trata el evento como discontinuidad conservadora, se retira y crea una nueva sesión; la API antigua queda inactiva. Si el reset o inicialización Lua falla, no se vuelve a publicar la API. En error Lua de scheduler.update, se retira la sesión y no se reintenta automáticamente el trabajo; se vuelve a inicializar solo en un futuro inicio de mundo. Esto no promete capturar excepciones de máquina, recuperar una mutación nativa parcial o impedir un crash por puntero inválido. La limpieza puede descartar progreso térmico legítimo ante un retroceso benigno: se prefiere evitar reutilizar punteros de una sesión anterior, hasta tener un contrato de persistencia. Las solicitudes inciertas no se repiten. No se alteran los callbacks de otras mecánicas.

### Persistencia: alcance y siguiente paso

Los perfiles declarativos se vuelven a registrar por sesión. No confundir eso con persistencia de temperatura por celda. El registro nativo depende de la identidad de un objeto en memoria; no guardar su puntero, el lock, el buzón, los tickets o el bloque bruto como partida. Un ID de material y una coordenada por sí solos no demuestran identidad de un líquido/gas que se mueve, de dos celdas intercambiadas ni de un chunk descargado y reconstruido. Guardar y restaurar calor latente exige además reproducir regla/dirección, umbral y progreso, no solo llamar a set_temperature (que borra dirección). Se rechaza implementar una restauración silenciosa por coordenada que pudiera atribuir energía a otra celda. Próximo avance: reconstruir la ruta de serialización/carga de celdas y chunks y localizar un vínculo estable con los registros térmicos, incluyendo restauración atómica de temperatura y energía latente bajo propiedad del mundo. Si solo puede acreditarse persistencia de un subconjunto, delimitarlo explícitamente y dejar las demás rutas desactivadas. No reanudar solicitudes guardadas. No reabrir fusión/solidificación antes de terminar etapa 8.

### Reutilización, verificación y reversión

Comparar bridge.lua owner.start/update con la versión 144b029: seen_sequence/remaining, presupuesto de escaneo y heartbeat; seguir cada transición q→p→d y la renovación tras otra publicación. Comparar init.lua retiro/inicio, actualización y callbacks de mundo. Inspeccionar los contratos y límites de native.S y native.lua con los offsets publicados arriba; no hace falta repetir ingeniería inversa del PE para este cambio Lua. Revisión estática, sin medición de FPS, ejecución Lua/Noita ni pruebas automatizadas añadidas. Última validación manual registrada V14. Se mantienen 13 hooks, configuración vacía y conversiones opt-in. Reversión: restaurar bridge.lua e init.lua conjuntamente a 144b029 mediante commit, con Noita cerrado. Conservar los hallazgos y no afirmar validación de los cambios posteriores.


## 8.2 — Persistencia: correspondencia con la imagen serializada del chunk (2026-11-29)

Checkpoint de investigación estática sobre HEAD 20a9598. Se verificó la copia local de noita.exe (15 460 864 bytes, PE32 i386, ImageBase preferida 0x400000, SHA-256 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd). Las direcciones son VA preferidas; obtener RVA restando 0x400000. No se ejecutó el juego ni se modificaron sus archivos. Se reutiliza la secuencia de desvinculación de bloques ya acreditada en etapa 3; no se presupone una barrera general entre simulación y guardado.

### Captura de la imagen de guardado

El caller 0x740E70 retira el bloque de la tabla activa (0x74194B–0x741959), copia el descriptor de 0x5C bytes a pila (0x741AA4–0x741AB0) y llama a 0x740250 en 0x741AB8. En el callee CL lleva la opción del caller; [EBP+0x0C] es puntero de bloque. 0x740337 llama al constructor 0x73E2B0 con ECX=objeto temporal de 0xA4 bytes y dos dimensiones 512; no confundir este objeto de serialización con el bloque de celdas original. La función crea hasta 16 trabajos por franjas de 32 filas (0x740396–0x740427), vtable 0xFEEFDC; su virtual +8, 0x9A5030, ajusta ECX +4 y salta a 0x7406B0. El callable recibe [ECX+0] fila inicial, +4 número de filas, +8 puntero al bloque y +0xC objeto temporal. El grupo se espera en 0x740440–0x74045A antes de programar DeleteCellsJob (0x7404F2) o ejecutar la eliminación síncrona (0x7405FC).

En 0x7406B0 (ECX, RET sin argumentos de pila), el bucle obtiene la celda desde **block->array[(fila<<9)|columna]** (0x7406D3–0x7406F4). ESI es la identidad viva del píxel para esa iteración; EBX columna 0..511 y [EBP-4] fila. Para una celda no nula llama virtual +0x30 (0x7406FC), lee WORD [resultado+0x34] en 0x740701 y lo usa como material en la imagen temporal. No confundir este campo de serialización con el DWORD +0x30 del registro CellData ya usado por EXT-003. Compara virtual +0x20 contra +0x14 (0x74070A–0x740716); si difieren, guarda el DWORD de +0x14 en el buffer de atributos (+0x8C, stride de fila +0x74) y marca bit 15 de la palabra de material (0x74071D–0x74073D). En 0x740748–0x740753 guarda WORD en el buffer +0x6C usando stride +0x54. Celda nula produce WORD cero. Si virtual +4 devuelve clase 3, se limpia byte de celda +0x61 (0x74075F–0x740767). Esta rutina no es una consulta inocua sobre un chunk activo. Recorre cada fila hasta 512 y termina en 0x740798.

**Candidato de captura térmica:** antes de finalizar el procesamiento de cada celda en esta imagen, o en la función propietaria antes de lanzar las franjas, consultar la tabla lateral bajo su lock mientras la identidad está viva y el bloque ya desvinculado. Emparejar por índice local de la imagen exacta, no por dirección de puntero en disco. La ruta de franjas permite identificar el índice sin leer coordenadas internas por clase. No se ha aprobado un hook: falta decidir el punto con exclusión suficiente, conservar ABI y contexto, y demostrar duración del búfer térmico hasta escritura. Un lock por cada píxel de un bloque entero sería costoso; preferir una captura acotada por bloque de overrides existentes o agrupación, con presupuesto de memoria y sin retener lock durante E/S o llamadas nativas de destrucción. El reset y la invalidación por destructor no deben invalidar el búfer de captura que ya tenga ownership propio.

### Codificación y lectura del archivo

La ruta síncrona invoca 0x921F10 con ECX apuntando a string de ruta y EDX a objeto temporal (0x740631–0x74063B); también se llama desde el trabajo de escritura (0x740A30–0x740A36). 0x921F10 construye un escritor (0x44E080), llama 0x73E590 con ECX=imagen y stream por pila, y pasa al procedimiento 0x56CCC0 (0x921F71–0x921F77). 0x921F10 termina con RET; no se ha demostrado un estado de éxito de guardado que pueda utilizarse como confirmación transaccional. No inferir commit durable del retorno.

0x73E590 es una rutina bidireccional (ECX objeto, stream por pila, RET4 en 0x73E946). Consulta virtuales del stream +4/+8; en la rama de escritura, recorre los WORD de material y traduce IDs a índices de paleta mediante 0x73E430. Esa función busca ID en el vector +0x94/+0x98 (stride 4); si falta, obtiene representación string mediante 0x704E70 (0x73E4E7), agrega a vector de paleta +0x20 mediante 0x8961D0 y al vector de IDs. El índice se devuelve en AL; el escritor combina los siete bits de índice con bit 7 de atributo (0x73E66B–0x73E6A7) y agrega valores DWORD de atributos al vector +0x2C/+0x30. No usar el índice de paleta como ID global ni reutilizarlo en otro archivo. La rutina inicializa versión a 0x18 (24) en 0x73E7A8, llama a virtual +0x28 del stream con puntero a versión, publica versión a TLS+0xC y serializa mediante 0x9217C0, 0x9218A0 (vector +0x20), 0x921930 (+0x2C), 0x9219A0 (+0x3C), 0x921A20 (+0x48 si versión >=18 decimal, comparación 0x12). No se ha reconstruido toda la representación en disco ni comprobado compatibilidad con una extensión de versión. No añadir datos al final del archivo original, cambiar versión ni interpretar bits libres como almacenamiento térmico sin verificar lector y escritor completos.

La ruta de lectura 0x921AB0 recibe ECX string de ruta y EDX objeto temporal, obtiene contenido por 0x56CAA0, construye stream mediante 0x44E790 y llama la misma rutina 0x73E590 en 0x921B1B. La rama de lectura reconstruye la paleta de IDs en +0x94 (0x73E82C en adelante) y remapea campos de los registros +0x3C (0x73E900–0x73E914). La correspondencia propuesta debe incluir la imagen de guardado real (huella/versionado de contenido) y el material resuelto por identidad estable de nombre, no el ID numérico histórico por sí solo.

### Reconstrucción de las celdas

La función 0x73E950 (ECX descriptor de carga, RET en 0x73ED41) marca descriptor+0x79=1, resuelve el contenedor de material por virtual +0x58 sobre descriptor+0x74 (0x73E986–0x73E992), prepara la ruta con coordenadas del descriptor +0x20/+0x24 y nombre de base VA 0x1015138 (0x73E998–0x73E9CB), construye la imagen 512×512 y llama a 0x921AB0 en 0x73EB0C. Guarda descriptor+0x30 como bloque de destino en [EBP-0xB0]. El bucle 0x73EBC0–0x73ECF9 lee cada byte de la imagen; cero se omite, bit 7 indica consumo de un valor DWORD del vector de atributos, bits bajos seleccionan paleta remapeada. IDs no positivos se omiten. Material se resuelve con stride 0x290 y se excluye explícitamente clase 3 (0x73EC1C–0x73EC35). No usar este camino como restauración de sólidos.

0x73EC3B–0x73EC61 llama fábrica 0x7048C0 con ECX contexto descriptor+0x74 y argumentos de pila x absoluto, y absoluto, material y cero (RET 0x10 según etapa 6). El retorno EAX se conserva en ESI; 0x73EC6E–0x73EC7B publica el puntero en el índice de fila/columna del bloque nuevo. Si es nulo, no hay celda a restaurar. Para clase distinta de gas (material+0x38 !=2) llama virtual +0x3C con parámetros observados en 0x73EC8C–0x73EC97. Si hay atributo no nulo, realiza ajustes de byte y llama virtuales +0x24 y +0x1C (0x73EC9A–0x73ECCA). Luego continúa el bucle. 0x73ED09 destruye el objeto temporal antes de retornar. Un punto candidato de restauración es después de que terminen los setters para la celda concreta, antes de perder el contexto de la imagen; todavía hay que probar que el chunk no está publicado a workers y que esos setters no hayan cambiado su identidad/material. No restaurar antes del constructor ni antes de setters que invalidan meseta. No asumir que se carga toda la partida por esta función o que el retorno por sí solo es confirmación de publicación de bloque.

### Contrato propuesto y límites

La coordenada local de un píxel dentro de la **misma imagen serializada**, vinculada a su chunk y mundo/snapshot, es una identidad de serialización suficiente como candidato para celdas líquidas/gaseosas que se reconstruyen por ese recorrido; no es un ID universal de objeto ni prueba de que dos guardados idénticos de material tengan la misma energía. El registro persistente necesita índice 0..262143, material estable, temperatura double, dirección y calor latente double, además de versión y regla física compatibles, identidad de snapshot y comprobación de integridad. Debe excluir punteros y solicitudes. No restaurar progreso si cambió regla (origen/destino/dirección/umbral/latente/capacidad), ni cargar valores no finitos o fuera de dominio. Una celda sin registro recibe el perfil predeterminado por las reglas vigentes. La restauración válida debe reservar y publicar override y energía conjuntamente bajo el lock; no usar set_temperature seguido de una adición de energía, pues duplicaría o alteraría el progreso. Colisión de bucket debe provocar rechazo explícito, no expulsión de otra identidad.

Se considera preferible un almacenamiento térmico auxiliar ligado al guardado nativo, sin alterar el archivo original. Queda por demostrar cómo coordinar su publicación con el éxito de escritura nativa, gestionar descargas/regrabaciones/autosaves, resolver namespace y limpieza de partida (el ejecutable contiene el aviso DONT PLACE ANY FILES HERE para world/), y descartar sidecars obsoletos incluso cuando el contenido ordinario coincida. Una huella de material sola no prueba sincronía entre dos generaciones del guardado. No se debe guardar fuera de una ruta de partida verificada ni prometer restauración tras una interrupción de escritura. No se habilita persistencia falsa por coordenadas. Si no se demuestra un contrato global, delimitar una primera cobertura a chunks líquidos/gaseosos con vínculo de snapshot probado; dejar el resto como pendiente explícito. No reabrir sólidos.

### Reproducción y estado

Comandos locales ejecutados (sin modificación del PE):
```sh
sha256sum noita.exe
objdump -h noita.exe
strings -a -t x noita.exe
objdump -s --start-address=0xfeefdc --stop-address=0xfeeffc noita.exe
objdump -d -M intel --start-address=0x9a4fb0 --stop-address=0x9a5040 noita.exe
objdump -d -M intel --start-address=0x740250 --stop-address=0x740820 noita.exe
objdump -d -M intel --start-address=0x740820 --stop-address=0x740930 noita.exe
objdump -d -M intel --start-address=0x741a70 --stop-address=0x741af0 noita.exe
objdump -d -M intel --start-address=0x921f10 --stop-address=0x922180 noita.exe
objdump -d -M intel --start-address=0x73e430 --stop-address=0x73ed50 noita.exe
objdump -d -M intel --start-address=0x921ab0 --stop-address=0x921c00 noita.exe
```
Escaneo de CALL rel32: sobre .text (offset archivo 0x400, longitud 0xB05E1E, VA 0x401000), para cada byte E8 calcular VA+5+int32 little-endian siguiente; cotejar candidatos mediante desensamblado, no asumir instrucciones válidas a partir del patrón. Resultados confirmados 0x73EAF7/0x740337→0x73E2B0; 0x74063B/0x740A36→0x921F10; 0x741AB8→0x740250. La entrada 0x7406B0 se alcanza por JMP de 0x9A5033, no por CALL rel32 directo. No se analizaron datos reales de partidas. Sin hooks nuevos, cambios de código, pruebas ni mediciones. Proveedor V25 sigue intacto. El hallazgo corrige la duda sobre relación de píxel guardado y reconstruido, pero no acredita persistencia implementada. Próximo avance: cerrar sincronización de escritura/carga de imagen y almacenamiento auxiliar (ruta, confirmación, generación, exclusión de workers), después implementar captura/restauración acotada de líquidos/gases. No solicitar archivos de guardado al autor.


## 8.2 — Checkpoint 2: flujo compartido de persistencia y publicación (2026-11-29)

Base 945768e. Se verificó SHA-256 de /mnt/data/files/noita.exe: 808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd, PE32 i386, VA preferidas base 0x400000. No se ejecutó el juego. Se reutilizan las rutas del checkpoint anterior.

### Resultado de E/S y alternativa al sidecar

0x921F10 serializa primero toda la imagen mediante 0x73E590 (CALL 0x921F6C); inmediatamente después, LEA EDX,[ESP+0x14] en 0x921F71 prepara el string de bytes y ECX=EDI (ruta) para 0x56CCC0 (CALL 0x921F77). La escritura no retorna un indicador inequívoco: 0x56CCC0 obtiene el backend a través de virtual +0x24 de objeto VA 0x1221BC0. En rama de tamaño <128, comprueba puntero de flujo [EBP-0x34] antes de las tres llamadas virtual +0x10 de 0x56CD80/92/AB. Si es nulo pasa a cierre 0x56CDBD. Rama comprimida (0x56CDF6 en adelante) usa 0x422350 para tamaño <65536 y 0x4228B0 en caso contrario. Escribe longitud original, longitud comprimida y bytes; comprueba [EBP-0x2C] antes de llamadas 0x56CE5C/6E/7E. No se observa verificación de resultado tras cada escritura; cierre y destructor por virtual +0x1C/+0x20/+0, epílogo común 0x56CEFB RET. El llamador 0x921F10 libera el string y retorna 0x921FAC sin examinar resultado; las rutas 0x74063B y 0x740A36 tampoco comprueban éxito. No equiparar retorno con commit durable. Una actualización separada del sidecar al retornar podría dejar datos térmicos nuevos al lado de una imagen antigua, incluso si sus materiales coinciden. No habilitar esa alternativa sin una confirmación real y un identificador común de generación.

**Alternativa preferida para investigar:** un registro térmico opcional, estrictamente delimitado, al final del *payload descomprimido de la propia imagen*, antes de la compresión y escritura nativas. No es un segundo archivo ni un añadido de bytes fuera del contenedor comprimido. Ambas partes pertenecerían al mismo flujo, eliminando la carrera entre dos publicaciones independientes. No garantiza integridad de una escritura interrumpida. Se debe verificar compatibilidad y límites antes de modificar formatos guardados. Conservar el prefijo original y la versión nativa 24 únicamente si la compatibilidad queda demostrada; no reutilizar los bits de material ni declarar soportado el archivo original modificado todavía.

### Contrato de búfer en memoria

El constructor escritor 0x44E080 instala vbtable 0x10046A0, cuyo segundo DWORD es 0x2C, y vtable del subobjeto escritor 0xFF9A7C (0x44E0B4–D0). El objeto contiene string MSVC a +4, longitud +0x14 y capacidad +0x18 (SSO si capacidad <16); contador +0x20 y flag +0x24. Inicialización del string: 0x44E0E3–F1, reserva de 0x400 en 0x44E102–135, contador cero en 0x44E135. El constructor lector 0x44E790 (RET8) usa vbtable 0x101150C, mismo desplazamiento 0x2C, vtable secundaria 0x1022890 (0x44E7C2–DB), copia el string recibido en +4 y pone a cero cursor +0x1C y flag +0x24; copia **capacidad** del string +0x18 a +0x20 en 0x44E81A–1D (no se debe usar ese valor como longitud lógica). Para ambos objetos las entradas de vtable ajustan ECX por [ECX-4] mediante thunks 0x9B3142–0x9B31A1 y 0x9B31B2–0x9B3211.

Ejemplos: writer vtable+0x3C contiene 0x9B3142 -> 0x44E160 (byte por puntero en pila, RET4; append de un byte e incremento de contador en 0x44E178–7D); +0x2C contiene 0x9B3162 -> 0x44E2E0 (DWORD por puntero, conversión y append); +0x28 contiene 0x9B316A -> 0x44E370. Para un apéndice de bytes completos sin llamadas virtuales por cada byte, el contrato reutilizable de append es la función de string 0x43A890: ECX destino, argumentos pila string fuente, offset, count, RET0xC. Comprueba offset y tamaño (0x43A89B–D4), prepara capacidad, copia bytes con longitud explícita (0x43A901–913), actualiza longitud y terminador (0x43A916–93F). Acepta ceros embebidos; no construir un falso objeto MSVC sin demostrar allocator/ownership. Se observa llamada a 0x43A890 desde 0x44E20E/0x44E29E/0x44E32D y 0x44E6D2. No llamar desde Lua ni retener puntero del string si el append lo realoca.

La lectura de bytes en 0x44E840 comprueba flag, cursor+1 contra [ECX-0xC] y luego lee desde string, incrementando cursor. Las lecturas WORD/DWORD en 0x44E8C0/0x44E940 convierten orden de bytes; 0x44E940 usa BSWAP. **Advertencia:** el límite usado por esas rutas corresponde al campo inicializado desde capacidad en 0x44E81A, no se ha demostrado que sea la longitud lógica. Para el bloque propio se debe validar cursor y tamaños mediante la longitud real del string +0x14 y operaciones sin overflow; no utilizar las lecturas nativas como parser de un footer no confiable. En 0x56CAA0 se leen dos longitudes; rama <128 copia bytes directamente (0x56CB82–8C), rama comprimida usa 0x4226E0/0x422D70 según primer byte del payload (0x56CC2D–54). No se ha acreditado una comprobación completa de error de descompresión ni de integridad en esa ruta.

### Puntos de enlace delimitados

0x921F71, inmediatamente después de serializar la imagen y antes de pasar su string a 0x56CCC0, es candidato para adjuntar los datos propios a los bytes nativos. No es seguro recuperar allí los punteros de píxeles originales: 0x7405FC los elimina antes de escribir en la variante síncrona; la variante asíncrona programa DeleteCellsJob en 0x7404F2 y escritura en 0x7405AD. En esta última 0x7409E0 construye string de ruta desde el objeto de trabajo, carga imagen desde [ESI+0x18] y llama 0x921F10 en 0x740A36; al retornar realiza LOCK XADD sobre imagen+0xA0 (0x740A76), y condicionalmente libera buffers e imagen (0x740A7E–A4). El contador es parte de la vida útil observada, no confirmación de éxito de E/S. La captura debe preceder ambas eliminaciones; necesita almacenamiento lateral asociado a la *imagen temporal*, no al bloque liberado, con liberación inequívoca incluso en errores o rutas sin escritura. No retener el lock térmico mientras se llama a funciones de guardado.

0x921AB0 obtiene el payload a través de 0x56CAA0 (0x921AF7), crea lector a [EBP-0x58] (0x921B04), pasa subobjeto +0x2C a 0x73E590 (0x921B1B) y libera sus strings a partir de 0x921B20. El cursor del lector tras interpretar los campos originales está disponible allí (objeto+0x1C). El serializador lee/escribe el último vector mediante 0x921A20 cuando versión >=18 decimal (0x73E809–16); luego reconstruye IDs y sale (0x73E81B–0x73E946). 0x921A20 procesa su contador de elementos de 0x88 bytes y no inspecciona fin de stream al retornar. En esta ruta se comprueba estáticamente que no se exige que el cursor final coincida con longitud del payload. Ello permite estudiar una extensión opcional detrás del prefijo, no demuestra compatibilidad universal con otros lectores, builds, guardados corruptos o herramientas externas. 0x921B20 es un candidato para obtener el bloque térmico mientras vive el lector, y vincularlo a ESI (imagen conservada por el llamador; inmediatamente después ESI cambia a la función de liberación). La restauración física sigue en 0x73E950 tras el último setter de cada celda. No usar una variable global única para varias cargas concurrentes.

El único CALL rel32 a 0x73E950 encontrado en .text es 0x73B343; al retorno invoca 0x73AF60 (0x73B34A), que recorre el bloque descriptor+0x30 y construye un mapa auxiliar; finalmente ejecuta XCHG DWORD PTR [EBX+0xC8],ECX con ECX=1 (0x73B34F–5A). Es una publicación atómica de marca después de reconstrucción y posprocesamiento. Falta seguir los lectores de +0xC8 para probar que ningún worker toca el bloque antes de esa marca. No se aprueba aún un hook de restauración ni se fuerza la marca.

### Formato candidato, no implementado

Para una primera cobertura de líquidos y gases, el apéndice debería contener magic y versión propia, tamaño total acotado, cantidad de registros <=131072 y <=262144 posiciones, identidad del chunk, huella del prefijo original completo y comprobación de integridad del apéndice. Cada registro contiene índice local único, material de nombre estable (o referencia a paleta explícita y verificada), temperatura y energía latente double, dirección y firma exacta de las reglas de fase pertinentes. Si falta el magic, tratar como guardado vanilla sin estado térmico; si magic presente y formato/tamaño/huella/regla inválidos, descartar la extensión sin escribir registros, no intentar reparar el juego original. Verificar el conjunto completo antes de aplicar cualquier override. La coincidencia de prefijo no sustituye una transacción del sistema de archivos; una huella reduce riesgo de mezclar datos en un guardado parcial. Sin punteros, tickets, locks o snapshots globales de memoria. El límite de bytes debe derivarse de tamaño de registro/paleta y ser compatible con los límites del escritor y descompresor; no se fija todavía una representación en disco definitiva. No hay codec, escritura ni carga añadidos.

### Reproducción

En el directorio que contiene la copia aportada:
```sh
sha256sum noita.exe
objdump -d -M intel --start-address=0x921f10 --stop-address=0x921fb0 noita.exe
objdump -d -M intel --start-address=0x56ccc0 --stop-address=0x56cf00 noita.exe
objdump -d -M intel --start-address=0x56caa0 --stop-address=0x56ccc0 noita.exe
objdump -d -M intel --start-address=0x740440 --stop-address=0x740650 noita.exe
objdump -d -M intel --start-address=0x7409e0 --stop-address=0x740ab9 noita.exe
objdump -d -M intel --start-address=0x44e080 --stop-address=0x44e350 noita.exe
objdump -d -M intel --start-address=0x44e670 --stop-address=0x44e790 noita.exe
objdump -d -M intel --start-address=0x44e790 --stop-address=0x44ebf8 noita.exe
objdump -s --start-address=0xff9a7c --stop-address=0xff9abc noita.exe
objdump -s --start-address=0x1022890 --stop-address=0x10228d0 noita.exe
objdump -s --start-address=0x10046a0 --stop-address=0x10046a8 noita.exe
objdump -s --start-address=0x101150c --stop-address=0x1011514 noita.exe
objdump -d -M intel --start-address=0x9b312a --stop-address=0x9b321b noita.exe
objdump -d -M intel --start-address=0x43a890 --stop-address=0x43a946 noita.exe
objdump -d -M intel --start-address=0x921ab0 --stop-address=0x921b75 noita.exe
objdump -d -M intel --start-address=0x921a20 --stop-address=0x921ab0 noita.exe
objdump -d -M intel --start-address=0x73e590 --stop-address=0x73e950 noita.exe
objdump -d -M intel --start-address=0x73b33a --stop-address=0x73b361 noita.exe
objdump -d -M intel --start-address=0x73af60 --stop-address=0x73b037 noita.exe
```
Escaneo rel32 según checkpoint anterior para 0x73E950, 0x921AB0 y 0x921F10; respectivamente 0x73B343, 0x73EB0C y 0x74063B/0x740A36, contrastados en desensamblado. Próximo avance: verificar consumidores de descriptor+0xC8 y vida útil del objeto imagen, definir almacenamiento de captura acotado y el formato propio; implementar únicamente los componentes con contrato verificado, manteniendo la persistencia opt-in y deshabilitada hasta integración segura. Sin cambios funcionales, 13 hooks, V25 intacto, sin validación en Noita. No se requieren recursos nuevos.


## 8.2 — Checkpoint 3: codec binario y preparación de capturas (2026-11-29)

Avance funcional independiente de los hooks de E/S: `spellcraft/extensions/thermodynamics/persistence.lua`. No se carga desde init.lua, no se habilita guardado térmico todavía. No hay nueva dependencia externa: LuaJIT ffi/bit y phase.lua existentes. Se ejecutó sha256sum sobre /mnt/data/files/noita.exe (808d2a0ab51ea0b46e9ad2aeb3327a4b0ce3feae04f32ba26326bf585b5779bd), y se reconfirmaron los tramos 0x921F71, 0x921B20, 0x73B343–0x73B35A y 0x73EC7B–0x73ECCF por objdump. 0x73ECCD es el primer punto común tras los setters, pero también se alcanza con ESI nulo (0x73EC80); no es garantía de celda válida. 0x73AF60 consulta descriptor+0x30, recorre el bloque y publica mapa auxiliar en descriptor+0x7C (0x73B02D), si existe el objeto auxiliar. La publicación +0xC8 posterior no demuestra aún exclusividad respecto de otros consumidores. No se introduce ningún hook, offset de escritura o llamada al juego nuevos.

### Formato SCTHERM1

El codec trabaja sobre dos strings distintos: prefijo original descomprimido y apéndice propio; la futura integración nativa debe preservar su pertenencia a la misma imagen. Todos los enteros se codifican little endian, coordenadas i32 en complemento a dos; doubles IEEE-754 de 8 bytes en plataforma little endian. El formato no usa IDs de material de Noita ni punteros. CRC-32/ISO-HDLC (polinomio reflejado 0xEDB88320, inicial/final XOR 0xFFFFFFFF) para detectar corrupción accidental; no es autenticación ni identifica por sí solo dos generaciones idénticas.

| Offset | Bytes | Campo |
|---|---:|---|
| 0 | 8 | ASCII SCTHERM1, versión 1 |
| 8 | 4 | Longitud del prefijo original |
| 12 | 4 | CRC-32 del prefijo |
| 16 | 4 | Coordenada X del chunk (misma convención en captura/carga) |
| 20 | 4 | Coordenada Y del chunk |
| 24 | 4 | Longitud del manifiesto |
| 28 | 4 | Número de registros |
| 32 | variable | Manifiesto de perfiles y reglas |
| 32 + manifiesto | 24 por celda | Registros térmicos |
| final - 4 | 4 | CRC-32 de todo el apéndice anterior al checksum |

Manifiesto canónico: u16 número de perfiles, orden lexicográfico de nombres, cada nombre precedido por longitud u8 (1..128 bytes, sin NUL), temperatura por defecto, conductividad y capacidad calorífica (tres f64), dos reglas en orden calentamiento/enfriamiento. Cada regla es u8 presente (0/1), y si presente u16 ordinal de destino más umbral y calor latente f64. Los ordinales empiezan en 1 y no corresponden a IDs nativos. Se valida configuration.lua con las restricciones de perfiles del planificador y phase.compile para coherencia de reglas; no se registran en el juego. La comparación de bytes del manifiesto completo es exacta, por lo que un cambio de perfil o regla, incluso no utilizado en el chunk, descarta conservadoramente el apéndice. Las opciones de conversión y contactos no forman parte de los datos físicos persistidos.

Cada registro: índice local u32 (0..262143, fila*512+columna); ordinal u16; clase u8 (1 líquido, 2 gas); dirección u8 (0 sensible, 1 calentamiento, 2 enfriamiento); temperatura f64; energía latente f64 no negativa. Si dirección es 0, energía debe ser cero. Para dirección activa se exige regla vigente, temperatura exactamente en umbral y 0 < progreso <= calor latente. Los números deben ser finitos y temperatura >= -273,15. No se aceptan sólidos, fuego, materiales sin perfil ni posiciones duplicadas. La clase declarada debe contrastarse posteriormente con la celda real y su vtable/material; el codec no tiene acceso al grid.

**Presupuestos iniciales deliberadamente conservadores:** prefijo máximo 8 MiB, manifiesto máximo 64 KiB, 32768 registros (768 KiB de registros), apéndice máximo 852 004 bytes (32 + 65536 + 32768*24 + 4). Estas cifras limitan esta capa, no certifican compatibilidad con la compresión nativa. Se adopta un subconjunto de la capacidad teórica nativa para no acumular datos sin límite. Si se alcanza capacidad, se descarta la captura completa; no se publica un subconjunto silencioso. Los objetos Lua/strings temporales añaden memoria sobre el tamaño binario. CRC-32 en Lua es lineal y no se ejecuta por frame.

### Procedimiento y ciclo de vida

1. Desde el estado Lua propietario, crear codec con persistence.new(config) usando los perfiles del mundo. La instancia mantiene copia de propiedades físicas y manifiesto, no punteros.
2. Abrir codec.begin_capture(cx,cy): solo una captura activa por instancia. capture.add({index,material,class,temperature,latent_j,direction}) recibe datos ya normalizados por una futura ruta de captura nativa. Conserva registros binarios y unicidad de índices; un error de datos o capacidad cierra y descarta toda la captura. capture.discard() libera el staging sin escritura.
3. Cuando el propietario disponga del prefijo original de la *misma* imagen, capture.seal(prefix) cierra y devuelve apéndice; si no hay registros devuelve string vacío (sin modificación del formato original). El codec no conserva staging después de sellar. No llamar a Lua desde jobs nativos; el método futuro de transferencia tiene que entregar una copia con ownership resuelto.
4. Tras identificar el fin exacto del prefijo en carga, codec.decode(cx,cy,prefix,appendix) valida longitudes y límites antes de acceder a registros, CRC de prefijo y apéndice, manifiesto y todas las entradas. Devuelve lista de datos o nil,motivo, nunca escribe celdas. Apéndice vacío devuelve lista vacía. Cualquier apéndice desconocido o inválido se rechaza. No interpretar bytes sobrantes del archivo nativo como estado térmico.
5. La integración futura debe validar identidades nuevas, coordenada, material, clase y regla, reservar slots y publicar temperatura/dirección/energía conjuntamente; no reejecutar solicitudes ni añadir calor. No utilizar set_temperature+apply_energy como sustituto de restauración exacta.

**Límite del avance:** staging y codec implementados en Lua sin integración a las rutas de guardado/carga. No se ha capturado ningún píxel real ni escrito datos en una partida. El paso pendiente de captura nativa debe ocurrir antes de destrucción de los originales y conservar vida de imagen hasta E/S; no se puede acceder a punteros antiguos en 0x921F71. La alternativa de Lua sobre worker nativo se descarta. Falta comprobar exclusividad de publicación, manejo de imagen asíncrona y límites de compresión; si no resulta posible integrarlo con seguridad, registrar persistencia incompleta sin detener indefinidamente el recorrido. No se reabre fusión de sólidos.

Reproducción de evidencia: sha256sum /mnt/data/files/noita.exe; objdump -d -M intel --start-address=0x921f10 --stop-address=0x921fb0, 0x921ab0–0x921b75, 0x73b280–0x73b3b0, 0x73af60–0x73b090 y 0x73e950–0x73ed42 sobre el mismo archivo. Revisión del codec por lectura, estructura, límites, propiedad y comparación con phase.lua/configuration.lua; sin ejecutar Lua/Noita ni introducir pruebas, sondas o diagnósticos. No se modifica el PE ni el bloque V25. Reversión: retirar persistence.lua y actualizar documentos, con Noita cerrado. Siguiente paso: determinar mecanismo acotado de transferencia nativa de captura y asociación con imagen temporal, y decidir integración segura o cierre de alcance pendiente tras etapa 8.
