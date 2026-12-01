# EXT-003 — Hoja de ruta de cierre

Aprobada el 2026-11-30 tras el commit 88ddf5e. Complementa las ocho etapas originales, recorridas con alcance parcial; no renumera ni declara completadas funcionalidades pendientes. Es la referencia de progreso operativo de la revisión.

## Bloques y criterios de cierre

| Bloque | Estado actual | Criterio de salida |
|---|---|---|
| 1. Coordinador de fusión | Completado en alcance privado 1x1 | Transacción de sólido estático a líquido, comprobaciones de identidad y retirada, compilación reproducible; no equivale a fusión jugable. |
| 2. Seguridad y concurrencia | V28 integrado; compatibilidad general aceptada por autor | Dominio propietario acotado, barreras existentes suficientes frente a productores pertinentes, reentrada y fallos de entrega tratados, decisión de admisión explícita. |
| 3. Integración y activación de fusión | Catálogo universal V29, fusión 1x1 y clases ordinarias; validación pendiente | Dispatcher separado opt-in, ticket local, entorno FP conservado, reserva y ABI cotejados, status 5/12/14 publicado; verificación de integridad y validación manual del autor. |
| 4. Solidificación | Cerrado en alcance del prototipo V31; comportamiento visual aceptado | Conversión líquido→sólido, creación y retirada coherentes, ownership y rollback delimitados, verificación estática/compilación y validación manual. |
| 5. Ampliación de transiciones | V39: implementación cerrada en alcance de portadores admitidos; validación manual pendiente | Contratos para multicelda, dinámicos, supervivientes recreados y casos restantes; conservar deshabilitado lo no acreditado. |
| 6. Persistencia termodinámica | V42: persistencia ordinaria y cuerpos rígidos integrados en alcance admitido; validación manual pendiente | Transferencia y vida de imágenes, compatibilidad, guardado/carga integrados sin corromper partida, validación manual. |
| 7. Integración y validación final | V44: revisión conjunta acotada terminada; validación manual pendiente | Integración conjunta, revisión de exactitud, estabilidad y rendimiento; pruebas manuales del autor, limitaciones registradas; no confundir validación general con cobertura exhaustiva. |

## Prioridad vigente — solidificación (2026-12-01)

El autor confirma funcionamiento normal de V29 y solicita terminar exclusivamente el bloque 4. V30 integra la transacción 1→3 en el instalador, con perfiles y reglas por clase; no declara validación real ni agrupación multicelda. Corregir los fallos concretos de solidificación antes de avanzar. La interrupción anterior dejó el fuente y el build publicados en 37b474b, no el runtime; esta entrega los sincroniza.

## Decisión histórica — universalización V29

El autor rechaza el desarrollo material por material. Se habilita catálogo de todas las familias enumerables, perfiles por clase y declaraciones extensibles. El planificador usa nombres sólo para registro y resolución de ID, nunca para elegir una implementación nativa. V29 integra 1→1 líquido/polvo, conserva 1↔2 y 2→2, corrige la admisión de fusión 3→1 estática 1x1 sin progreso previo. Persisten restricciones nativas por geometría, asociación, clase y efectos; no son listas de materiales. Run 46488488405: payload idéntico y sintaxis de nueve Lua correcta. La validación será por clases y estabilidad general, no por cada perfil. No se declara completado multicelda/dinámicos, líquido→sólido o plasma por registrar un perfil. Las secciones siguientes conservan historia de V28 y de los bloqueos anteriores, no una orden de pausa vigente.

## Entrega funcional V28 — 2026-11-30

Decisión del autor: cerrar la integración en una única entrega funcional, no acumular más helpers privados. V28 conecta dominio común a productores nativos comprobados, protege `lua_pcall` del PE y excluye nuevas publicaciones en tres entradas del scheduler; bajo exclusión comprueba 16384 slots nativos, difiere si alguno está activo. Modo 6 conectado al recorrido de propuesta y despacho de mundo. Configuración habilita conversiones cross-class con perfiles explícitos. Instalador verifica las 53 firmas/punteros, mantiene V27 como plantilla base y añade payload compilado, página de control y cuatro overlays. No equivale a prueba manual ni a exclusión de cualquier código arbitrario/FFI fuera del dominio; no afirmar R1/R2 universalmente resueltos. Validación del autor: arranque en frío, juego normal y transición 1x1 con regla y aporte de calor. 4.2 y siguientes permanecen pausados hasta resultado. Las siguientes secciones conservan la trazabilidad de la investigación anterior; los estados privados de 3B y bloqueos históricos no describen la instalación V28 actual.

**Validación V28 (2026-11-30):** el autor comunica que todo funciona según lo esperado en 85c937b. Se acepta compatibilidad general, no instalación efectiva ni mutación confirmada. Se añade integración jugable de calentamiento por reservorios fire/lava para ice_glass→water y rock_box2d→lava, mediante descubrimiento local y fuente de fase nativa. Parámetros provisionales, cuerpos únicamente 1x1 estáticos aceptados por el coordinador. Run 46485733831: sintaxis Lua correcta y runtime intacto. Pendiente observación real de conversión; no avanzar 4.2 por ahora.

## Bloque 2 — alcance finito

**Prioridad revisada por el autor (2026-11-30):** no avanzar 4.2 ni bloques posteriores hasta resolver R1/R2. Reutilizar la evidencia anterior. R1: dos APIs de transformación física identificadas por registro, falta dominio de VM y otros productores. R2: productor y consumidor de destrucción y entradas de integración cotejados; guarda privada de admisión ante mapa/handle/cola no vacíos, compilada en run 46471962763 (10572 bytes). Es solo mitigación parcial, no exclusión. Dominio de admisión común privado compilado (enter/leave/domain_dispatch, run 46473901272, 10944 bytes), sin productores conectados; falta acreditar cobertura y límites de espera seguros. R2: cuatro sitios de encolado y callbacks verificados; adaptadores privados de transferencia de admisión compilados (run 46476606269, 11351 bytes), sin instalación. Falta conectar raíces, completitud de callbacks y dominio R1; no habilitar por flags.

- [x] 2A. Identidad y fase: implementar comprobaciones necesarias basadas en plataforma, propietario activo, fase de cierre y correspondencia de las referencias al mundo. Compilar el componente privado y conservar modo 6 sin publicar. Hecho: world_phase_ready.
- [ ] 2B. Trabajos y productores relevantes (matriz terminada; exclusión global no acreditada): cotejar la espera 0x84C3A0 y handles de trabajos; precisar cuándo puede haber productores de física (incluido 0x9BD8D0), integración/descarga de chunks y cola diferida activos respecto a 0x71A7C4. Aprovechar las barreras ya acreditadas, revisar alias de descriptor+0x74, evitar barreras nuevas y no recorrer todo el árbol. Cierre: matriz de productor, dominio, orden/barrera y riesgo residual; si no se puede excluir un productor, identificar el bloqueo concreto.
- [ ] 2C. Reentrada y contrato de admisión (decisión de no admisión registrada; condiciones pendientes): evaluar callbacks que efectivamente pueden llegar a la ventana y callees de la transacción; establecer dominio del dispatcher y manejo de fallo irreversible de entrega. Usar evidencia del ciclo de transición ya obtenida, analizar las dos lambdas alternativas 0x6CC2A0/0x6CC330, cola de eventos y otros VM/caminos de cierre solo si afectan a la ventana. Cierre: decisión fundada de admisión restringida o bloqueo específico; no declarar éxito por checks de identidad/flags.

No ampliar alcance a cuerpos dinámicos o multicelda hasta bloque 5; no instalar el coordinador ni publicar modo 6 hasta acreditar bloque 2 y preparar bloque 3. Los casos fuera del contrato se rechazan. Si un subpaso no se puede acreditar, no abrir una cadena indefinida de auditorías: registrar exactamente la condición faltante, su impacto y alternativa funcional independiente. Continuar por tareas independientes autorizadas y conservar deshabilitada la operación bloqueada. Una decisión de bloqueo no equivale a bloque completado.

## Resultado 2B — decisión de admisión

- Física ordinaria y los tres grupos de píxeles: barreras de handles específicos acreditadas en la ruta candidata.
- La espera global 0x84C3A0 consulta un qword distinto del contador de cada handle. No se acredita como drenaje universal; no utilizarla para habilitar mutación.
- Dos riesgos residuales: (R1) mutadores externos de física, incluidas llamadas de script, con flags de actividad que no constituyen exclusión; (R2) integración/descarga y cola diferida, cuyos dominios de publicación/consumo no están completamente acreditados y pueden usar referencias de mundo diferentes. No se observó una carrera efectiva.
- 2B no se marca completado: matriz de evidencia terminada, pero falta acreditar la exclusión de R1/R2. 2C debe emitir una decisión concreta de admisión para la transacción estática 1x1 usando la evidencia existente. Si no puede hacerlo, mantener activación bloqueada y avanzar solo con integración privada deshabilitada y auditoría de integridad de native.S, sin añadir esperas o nuevos hooks no verificados. No reabrir una investigación indefinida de todos los llamadores.

## Resultado 2C y preparación independiente 3A

Decisión: no autorizar mutación de sólidos en 0x71A7C4 hasta acreditar el dominio común de R1/R2. Las guardas de fase, pertenencia y flags no son una adquisición de exclusión. La contabilidad de handles ordena únicamente los grupos acreditados. No hay evidencia de que una espera global, comprobación adicional de puntero o lock privado de SpellCraft impida mutadores nativos externos. No se propone un hook de sincronización adicional sin contrato comprobado.

2C termina como evaluación con bloqueo, no como cierre seguro. Se pasa a la preparación independiente de bloque 3 sin activar nada. El futuro dispatcher debe adquirir/poseer la solicitud exclusiva, impedir reentrada propia, formar ticket local y preservar FP, ejecutar una sola vez y publicar resultado terminal. Si la entrega no puede realizarse, debe impedir otra ejecución y suspender la sesión sin reintentar energía ni reparar estructuras inciertas. El timeout existente contiene únicamente la solicitud original todavía pendiente; no acredita protección contra reutilización de mailbox. Antes de integración resolver este último contrato (latch de contención o propiedad de solicitud demostrada). No instalar hasta resolver R1/R2.

- [x] 3A. Primera pieza privada: thermal_solid_publish_result, estados 5/12/14 y entrega bajo side lock, compilada. Sin caller.
- [x] 3B. Preparación del dispatcher privado (sin integración en runtime).
  - [x] 3B.1. Integridad de plantilla V27 y firmas: 20480 bytes, FNV 791dd700, 84/84 marcadores, 13/13 detours.
  - [x] 3B.2. Reensamblado completo: run GitHub Actions 46457761501, de52a2a, 20480/20480 bytes idénticos, SHA-256 9171599b0299bf7a95b49800b08a1aace6baf8d4c5992d5f24c8b7acc96bec17. La construcción se trasladó a GitHub; la conectividad local no se reparó. Workflow puntual retirado.
  - [x] 3B.3. Dispatcher privado implementado y compilado: ticket local, wrapper cdecl con FXSAVE/FXRSTOR, gate externo atómico y cuarentena ante 14/entrega fallida. Run 46459124957. Contención del caller y exclusividad del mailbox quedan en 3C.
- [ ] 3C. V28 enlazado e incorporado al instalador; pendiente validación manual del autor de exclusión, estabilidad y fusión 1x1. Revisión acotada: escritores de mailbox y consumidores de cancelación/reset delimitados, contrato de gate compartido propuesto (no implementado); R1/R2 permanecen sin exclusión acreditada. Preparación independiente 4.1 histórica completada; no avanzar 4.2 por prioridad revisada del autor.

## Bloque 4 — solidificación estática 1x1

- [x] 4.1. Contrato de fábrica y verificación de publicación: análisis completado, helper privado thermal_solid_created_cell compilado, run 46469754726 (10524 bytes, entrada 0x2720). No confundir retorno de cuerpo con publicación del slot.
- [x] 4.2. V30 prepara cuerpo, reserva térmica y revalida; rollback dirigido antes del reemplazo bajo precondiciones. Fallo incierto se pone en cuarentena. No garantiza recuperación ante fallos internos de fábrica.
- [x] 4.3. Integración V30/V31 y compatibilidad visual aceptada por el autor; cierre funcional del alcance implementado. Sin atribución inequívoca de la reacción a la extensión ni agrupación multicelda.
- Validación del autor 2026-12-01: seis mares de lava y agua, funcionamiento normal; condensación observada no acredita la conversión propia. V31 permite expirar sólo tickets de solidificación aún no ejecutados sin detener el controlador. Mantener el bloque 4 como único objetivo.

## Bloque 5 — ampliación de transiciones (prioridad vigente)

- [x] V32: extender fusión a cuerpos tipo 2 unicelulares aislados y a pares de intercambio térmico, preservar guardas existentes y carga de calor latente si se difiere. Validación manual de la entrega pendiente.
- [x] V33: retirar una celda de cuerpos de 3..1024 celdas cuyos supervivientes formen un componente ortogonal conectado; preservar identidad, material y registros térmicos, fragmentador nativo dirigido. Compilación reproducible; validación en juego pendiente.
- [x] V34: partición en hasta cuatro componentes de al menos dos celdas cada una, reasignación a cuerpos registrados e identidad térmica conservada; permiso contado para transformaciones internas. Validación manual pendiente.
- [x] V35/V36: cuerpos de dos celdas, fragmentos unitarios, geometría dinámica; guardas de recursos y física conservadas. Validación manual pendiente.
- [x] V37: supervivientes recreados por modo 4 hacia clase 1 con perfil conservativo acreditado, reserva previa y publicación nativa. Validación manual pendiente; otros destinos, entalpías incompatibles, modos mixtos, contactos/uniones permanecen excluidos. No reabrir la misma ruta salvo defecto concreto o ampliación necesaria para otra transición.
- [x] V38: sublimación 3→2 y deposición 2→3 directas, propuestas individuales/pares, expiración modo6. Validación manual pendiente; deposición crea sólido 1x1 y sublimación conserva guardas V35–V37.
- [x] V39: estado plasmático declarativo, material independiente sobre transporte líquido, capacidad finita y reglas directas (incluidas gas→plasma y plasma→sólido); matriz 1/2/3 reutilizada. Polvo como estado granular, fuego no se convierte en plasma ni se considera fase material. No se crea clase PE nueva; exclusiones físicas V37/V38 y validación manual permanecen registradas.

Cierre de implementación del bloque 5 en el alcance del prototipo: las cinco familias de materia tienen representación semántica y las conversiones térmicas admitidas dependen de reglas explícitas y clase real. No se exige un material de ejemplo ni se afirma ionización microscópica, transiciones de combustión, soporte universal de toda geometría o validación real. Próximo bloque 6 al autorizarlo el autor.

Cierre del bloque 4 por decisión del autor en este turno: conservar evidencias históricas sin exigir una nueva prueba de la misma estabilidad. No ampliar a persistencia o validación final hasta que lo autorice.

## Bloque 7 — integración y validación final (prioridad vigente)

- [x] V43: unificar propiedad de cancelación/reset y retirada de catálogo, conservar estado ante incertidumbre, comprobar resultado real de reinicio, retirar API y puente al suspender. Sin sitios PE nuevos.
- [x] V44: cotejo conjunto acotado de persistencia, fase, integridad, recursos y scheduler. Corregidos rechazo general de restauración por buzón ordinario, retry de sólido, declaraciones sin ruta y copia repetida del staging; caché de conductancia y exclusión de contactos entre dos reservorios. 81 firmas PE cotejadas. No se abren más subetapas sin defecto concreto; validación manual pendiente.
- [ ] Validación manual por el autor jugando normalmente, incluida conservación de datos al guardar/cargar y estabilidad/rendimiento. Sin nuevas entidades de prueba o sondas. Registrar resultados y restricciones; no declarar completado por compilación.

## Pendientes y trazabilidad

- Cotejo completo de native.S terminado (3B.2). Reutilizar tools/verify_native_block.py desde una copia exacta del repo o mediante construcción puntual GitHub Actions si no hay DNS/conexión local; ver procedimiento en docs/THERMODYNAMICS.md. V27 runtime FNV 791dd700 y 13 detours intactos; primera ruta estática 1x1 tipo 0. Build privado 2B trabajos R2: 11351 bytes, dispatch 0, execute 0x1C90, publish_result 0x2160, created_cell 0x27D0, domain_enter 0x29D0, domain_leave 0x2A30, domain_dispatch 0x2A60, submit_stream_job 0x2B40, complete_stream_job 0x2C00, no instalado; GCC 15.2.0, binutils 2.46. No reutilizar offsets históricos de otros builds.
- Conservar investigaciones de vida de GridWorld y retirada de referencias, escritores de estados, dominios de Lua/0xC42D30 y callbacks indirectos, física y chunk ownership en docs/THERMODYNAMICS.md. No repetirlas ni completarlas exhaustivamente si no afectan al contrato concreto.
- Cotejo de otros despachos de VM, transición por contador y scheduler global según relevancia a 2B/2C; evidencia histórica no se borra.
- Reintentos regionales, pares/lotes, excedente, exactitud numérica, casos límite y cruces de chunks: bloques 5/7 según dependencia. Persistencia SCTHERM2/SCSOLID1: V41/V42 conectan imágenes ordinarias y cuerpos rígidos; validación manual y casos excluidos registrados.
- Validación del autor sigue siendo manual jugando normalmente; no añadir pruebas automatizadas, sondas, scripts de diagnóstico ni nuevas entidades de prueba.

Cada avance debe indicar bloque actual, subpaso cerrado o pendiente, resultado verificable, próximo paso y commit. Actualizar esta hoja y DEVELOPMENT_STATE.md cuando cambie el progreso. No expresar porcentaje de tiempo a partir de bloques de complejidad desigual. No inventar estimaciones de duración ni cerrar funcionalidades no habilitadas.
