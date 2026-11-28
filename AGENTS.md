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
- Realizar pruebas del autor dentro del mod principal spellcraft, mediante su laboratorio existente y hooks temporales claramente identificados; retirar al concluir. No pedir instalar otros mods, renombrar carpetas, manipular ni enviar guardados. Presentar resultados visibles en el juego y solicitar solo la comprobación indispensable. Mantener separado el código de diagnóstico de las reglas de producción. No introducir hooks, offsets o APIs nativas no verificados. No activar contenido incompleto en el catálogo natural.
- Verificar el comportamiento y las regresiones pertinentes antes de dar una tarea por finalizada. Distinguir pruebas escritas, pruebas ejecutadas con simulaciones, verificaciones estáticas y pruebas reales en Noita. Registrar comando, resultado y limitaciones; no declarar PASS sin ejecución ni confundir pruebas simuladas con el juego real.
- Si no se puede ejecutar una prueba, documentar el impedimento y no presentar el cambio como validado. Los avances aislados no activados pueden publicarse con su estado explícito.

## Cierre y publicación

1. Actualizar DEVELOPMENT_STATE.md en el mismo commit del avance: estado actual, decisiones, verificación, bloqueos y próximo paso accionable. Sustituir información obsoleta; no acumular un historial de sesiones.
2. Actualizar ENGINE_EXTENSIONS.md y docs/ cuando cambien extensiones o contratos; CATALOGO.md cuando cambie contenido disponible al jugador; README.md y otros documentos cuando corresponda. No modificar documentos sin motivo.
3. Revisar el diff y el HEAD, realizar commit descriptivo y push a main al finalizar cada etapa con cambios. No forzar el push ni sobrescribir cambios ajenos. Confirmar el commit publicado. Si no hubo cambios, no crear un commit vacío.
4. Comunicar brevemente al autor: cambios, pruebas realmente ejecutadas, pendientes/bloqueos, próximo paso y enlace al commit. Evitar transcribir código, logs o documentación extensa salvo petición expresa.

## Gestión del contexto

DEVELOPMENT_STATE.md es el punto de reanudación operativo, no un reemplazo del código ni del historial Git. Mantenerlo breve (objetivo: hasta 100 líneas). Conservar las decisiones duraderas en el documento especializado correspondiente. Ante una tarea extensa, registrar checkpoints coherentes al completar subetapas, sin esperar a agotar el contexto. Cualquier trabajo no publicado debe identificarse explícitamente; no asumir que existe en otro chat.
