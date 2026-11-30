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
