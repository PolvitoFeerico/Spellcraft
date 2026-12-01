# AGENTS.md — Protocolo de desarrollo de SpellCraft

Estas instrucciones se aplican a cualquier agente que trabaje en el repositorio (ChatGPT, Work, Codex u otros). No dependen de la memoria de una conversación.

## Inicio y continuidad

1. Consultar el HEAD actual de main y leer este archivo y DEVELOPMENT_STATE.md antes de actuar. Leer solo las secciones pertinentes de los documentos técnicos y el código necesario.
2. Continuar desde el próximo paso registrado, respetando decisiones confirmadas por el autor. No repetir investigaciones, tareas completadas ni preguntas respondidas.
3. Si hay discrepancias entre chat, documentación y código, contrastar evidencia; señalar la discrepancia sin inventar resultados. Una nueva decisión explícita del autor prevalece y debe registrarse.
4. Si existe un bloqueo, distinguir la parte afectada de las tareas que pueden avanzar independientemente. No reiniciar una investigación por pérdida de contexto. Solicitar únicamente información indispensable que no pueda recuperarse.

## Desarrollo

- Trabajar exclusivamente en main. No crear ramas adicionales ni cambiar la estrategia sin autorización explícita. Los cambios históricos en otras ramas no son instrucciones vigentes.
- Limitar cambios al alcance solicitado. Preservar mecánicas, extensiones y contenido ajenos a la tarea; evitar dependencias innecesarias.
- El autor realiza personalmente las pruebas manuales jugando normalmente en Noita. No añadir pruebas automatizadas, sondas, diagnósticos, entidades de prueba, hooks de laboratorio, mods auxiliares, entregas temporales ni scripts de test salvo solicitud explícita. No solicitar capturas de diagnósticos ni archivos de guardado. Limitar el desarrollo al código funcional solicitado. No introducir hooks, offsets o APIs nativas no verificados.
- Revisar el código y los cambios sin introducir infraestructura de pruebas. No afirmar que el funcionamiento en Noita está verificado hasta que el autor comunique el resultado de sus pruebas manuales.
- Si existe una limitación técnica, comunicarla brevemente y continuar solo dentro del alcance autorizado. No imponer requisitos ni etapas de prueba por iniciativa del agente.
- EXT-003, decisión del autor 2026-11-29: priorizar el avance de las ocho etapas. Los bloqueos específicos de funcionalidades (en particular fusión y solidificación de sólidos) y los fallos no imprescindibles para continuar quedan registrados en la lista de pendientes para después de completar la etapa 8 (rendimiento, estabilidad y persistencia). Mantener deshabilitadas las rutas inseguras o incompletas; resolver durante el recorrido únicamente impedimentos necesarios para continuar con las funcionalidades independientes o preservar su integridad. No confundir una etapa recorrida con validación exhaustiva ni declarar resuelto un pendiente aplazado.

- EXT-003, decisión del autor 2026-11-30 (revisión de cierre): suspender el avance de 4.2 y bloques 5–7 hasta resolver los dos riesgos R1 (mutadores físicos externos) y R2 (integración/descarga y destrucción diferida) del bloque 2. Priorizar su corrección y luego completar propiedad de mailbox/activación 3C. No declarar riesgos resueltos por checks de flags o compilación privada; preservar rutas deshabilitadas mientras falte exclusión. Esta decisión prevalece sobre la autorización histórica de avanzar por bloques independientes.

- EXT-003, decisión del autor 2026-11-30 (entrega funcional): terminar R1/R2, integrar e instalar la fusión en una única entrega jugable para validación manual. No volver a subdividir el mismo bloqueo en preparaciones privadas ni repetir auditorías sin una decisión de implementación. Resolver impedimentos concretos en el mismo avance cuando sea posible; distinguir límites experimentales de errores comprobados y no afirmar validación manual inexistente. La primera fusión sigue acotada a sólido estático 1x1 y reglas explícitas; no inventar materiales ni ampliar a multicelda/dinámicos.

- EXT-003, decisión del autor 2026-11-30 (universalización): desarrollar por clase nativa y propiedades declarativas, no por listas de materiales ni iteraciones material por material. El catálogo abarca materiales de Noita y mods; los destinos/umbrales de fase son datos, nunca supuestos arbitrarios. Autoriza avanzar la generalización de clases sin detenerse por validar cada material individual. Ampliar sólidos multicelda/dinámicos, solidificación y plasma mediante contratos propios, sin confundir perfiles registrados con soporte nativo de una transformación. Preservar guardas que todavía no tienen sustituto funcional. Esta decisión reemplaza la pausa anterior por validación individual de hielo/roca.

- EXT-003, decisión del autor 2026-12-01: prioridad exclusiva bloque 4 (solidificación líquido→sólido) hasta completar implementación y validación funcional. No avanzar fusión multicelda, plasma, persistencia ni otros objetivos mientras esté abierto. Reutilizar mecanismos integrados, evitar reauditorías repetitivas y preparaciones privadas sin conexión; trabajar por clase y corregir fallos concretos. No declarar completitud absoluta sin evidencia. El autor valida jugando en Noita, no material por material. Esta decisión prevalece sobre las anteriores.

- EXT-003, decisión del autor 2026-12-01 (bloque 5): aceptar cierre funcional del bloque 4 en el alcance del prototipo V31, con la limitación documentada de que las reacciones visuales no identifican el origen vanilla o EXT-003, y sin agrupación multicelda. Prioridad actual: ampliar transiciones por clase nativa, reutilizar el dominio existente, no reabrir solidificación salvo defecto concreto. No avanzar persistencia ni validación final por iniciativa propia. Esta decisión reemplaza la prioridad exclusiva anterior.

- Decisión del autor 2026-12-01: al finalizar y validar EXT-003 al 100 %, migrar a DLL propias de 32 bits cargadas desde LuaJIT FFI, sin inyector externo. No iniciar la migración durante las implementaciones vigentes; conservar contratos y fuentes C/ASM reutilizables.

- EXT-003, decisión del autor 2026-12-01: iniciar bloque 7 tras V42. Revisar integración conjunta y corregir defectos concretos; no ampliar mecánicas ni repetir bloques cerrados en su alcance. Validación funcional del autor sigue siendo manual. Migración a DLL únicamente tras completar y validar EXT-003.

- Azerita, decisión del autor 2026-12-01: completar cada etapa en su alcance funcional de prototipo antes de iniciar la siguiente. Funcionalidad primero, no perfección científica ni ampliaciones no imprescindibles. Los defectos observados por el autor durante sus partidas y los ajustes de comportamiento se corrigen al final (etapa 010), salvo impedimento indispensable para ejecutar la mecánica básica. No exigir validación manual de cada etapa para continuar; no afirmar pruebas en juego inexistentes. No duplicar EXT-003. Esta decisión reemplaza la exigencia anterior de resolver toda limitación física en 003. El autor delega la creación y elección de texturas PNG, color, forma y recursos visuales del prototipo; mantenerlos salvo necesidad funcional y revisar su aspecto sólo en 010 si no le convence.

## Conservación obligatoria del conocimiento técnico

- En cada avance o subetapa, registrar no solo qué se hizo sino cómo se hizo, por qué se eligió ese método y cómo reproducirlo o reutilizarlo. Registrar también hallazgos útiles de investigaciones sin cambios de código y métodos de trabajo generales, aunque no pertenezcan al objetivo inmediato. No dejar conocimiento reutilizable exclusivamente en el chat, en logs temporales ni en mensajes de commit.
- Antes de investigar o implementar una operación, consultar ENGINE_EXTENSIONS.md, el índice de referencias de DEVELOPMENT_STATE.md y los documentos pertinentes de docs/; reutilizar métodos existentes y verificar su vigencia para la versión estudiada. No repetir ingeniería inversa ya resuelta salvo evidencia de incompatibilidad, discrepancia o cambio de versión.
- Documentar cada método de forma accionable en el documento especializado correspondiente (crear uno en docs/ si no existe y enlazarlo desde ENGINE_EXTENSIONS.md o el índice pertinente). Mantener AGENTS.md como protocolo y DEVELOPMENT_STATE.md como estado operativo, no como depósitos del historial técnico. Actualizar la entrada existente y enlazar referencias en vez de duplicar contenido.
- Cada registro técnico debe contener, cuando aplique: objetivo y mecanismo; versión/build y SHA-256 del ejecutable estudiado; prerrequisitos, herramientas, rutas y comandos exactos; procedimiento paso a paso; funciones Lua/nativas, firmas, clases, estructuras, offsets, RVA/VA y su base de referencia, contratos de memoria, ownership y condiciones de validez; archivos y puntos de integración; referencias a código/commits y evidencia; resultado, límites, riesgos, método de reversión y forma de reutilización. Identificar explícitamente los datos desconocidos o no aplicables. No publicar binarios originales del juego, credenciales ni información sensible.
- Conservar los intentos fallidos, errores relevantes, causas confirmadas o aún desconocidas, alternativas descartadas y correcciones que funcionaron. Distinguir análisis estático, hipótesis, ensamblaje/compilación comprobados y validación manual comunicada por el autor; no confundirlos ni asumir compatibilidad con otros builds. No introducir pruebas, sondas ni infraestructura experimental que el autor no haya solicitado.
- Incorporar los registros duraderos al repositorio en el mismo commit del avance correspondiente; si se obtiene conocimiento técnico sin cambios funcionales, publicar un commit documental cuando aporte información nueva. Revisar que el procedimiento quede comprensible para otro agente sin acceso a la conversación original.

## Información faltante y bloqueos

- Antes de intervenir sobre una parte que dependa de información desconocida, comprobar primero el repositorio, el historial y la documentación disponible. Si la información imprescindible no puede recuperarse, informar al autor antes de avanzar sobre esa parte.
- Explicar concretamente qué falta (archivo, versión, recurso, acceso, herramienta, dato o decisión), por qué es necesario, cómo localizarlo u obtenerlo paso a paso y cómo proporcionarlo (ruta, archivo, enlace, comando o resultado pertinente). No pedir información ya registrada ni exigir diagnósticos, archivos de guardado o pruebas no autorizadas.
- No sustituir evidencia faltante por offsets, contratos, resultados o suposiciones inventados. Distinguir el bloqueo real de los aspectos que pueden continuar independientemente; si una decisión requiere autorización, solicitarla antes de aplicarla. Respetar siempre el alcance aprobado por el autor y las restricciones de Desarrollo.

## Cierre y publicación

1. Actualizar DEVELOPMENT_STATE.md en el mismo commit del avance: estado actual, decisiones, verificación, bloqueos y próximo paso accionable. Sustituir información obsoleta; no acumular un historial de sesiones.
2. Actualizar ENGINE_EXTENSIONS.md y docs/ cuando cambien extensiones o contratos; CATALOGO.md cuando cambie contenido disponible al jugador; README.md y otros documentos cuando corresponda. No modificar documentos sin motivo.
3. Revisar el diff y el HEAD, realizar commit descriptivo y push a main al finalizar cada etapa con cambios. No forzar el push ni sobrescribir cambios ajenos. Confirmar el commit publicado. Si no hubo cambios, no crear un commit vacío.
4. Comunicar brevemente al autor: cambios, validación comunicada por el autor, pendientes/bloqueos, próximo paso y enlace al commit. Evitar transcribir código, logs o documentación extensa salvo petición expresa.

## Gestión del contexto

DEVELOPMENT_STATE.md es el punto de reanudación operativo, no un reemplazo del código ni del historial Git. Mantenerlo breve (objetivo: hasta 100 líneas). Conservar las decisiones duraderas en el documento especializado correspondiente. Ante una tarea extensa, registrar checkpoints coherentes al completar subetapas, sin esperar a agotar el contexto. Cualquier trabajo no publicado debe identificarse explícitamente; no asumir que existe en otro chat.
