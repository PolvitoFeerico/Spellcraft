# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-30. Rama única: main.

## Tarea activa

EXT-003: recorrido de las ocho etapas cerrado con alcance parcial. Etapas 1/2 completadas; V1/V9/V14 compatibles según autor (sin mediciones térmicas); 3/4/5 base acotada; 6 V25 conversiones líquido↔gas y gas→gas experimentales, sólidos aplazados; 7 API local y puente Globals limitado a callbacks serializados; 8.1 presupuesto fijo 9,535 MiB, escaneo remoto optimizado y aislamiento de sesiones. 8.2 persistencia incompleta/deshabilitada: rutas de E/S y consumidor de marca identificados, codec SCTHERM1, captura y restauración x86 compiladas pero no enlazadas/instaladas. Falta contrato global de ownership y guardado/carga. El 2026-11-30 el autor confirma compatibilidad general de 061b3f3, incluidas interacciones vanilla, partida, hechizos, ventajas, estrés lava, reaparición y guardado/carga normal; no acredita instalación efectiva de hooks ni rutas experimentales desactivadas. Sin medición de FPS. Auditoría inicial: 84/84 marcadores y 13/13 firmas de detour coinciden, FNV V25 1d940974 y parche de reintento reensamblado idéntico. Instalador añade comprobación de integridad completa. Reensamblado independiente del tramo de sólidos V20–V24 (0x4800–0x4F00), coincidencia en seis segmentos; resto del fuente completo pendiente por transferencia/DNS. V26 añade guarda de job previo world+0x4F8; V27 verifica ownership cuerpo/fixture/física y exige tipo de cuerpo 0 en preflight inicial. Confirmada ruta 1x1 tipo 0 mediante solid_static_type>0; solid_retirement.c coordina preparación, inserción, retirada dirigida, notificación y verificación terminal en thermal_solid_execute; compilado/enlazado x86 con .text de 7116 bytes, sin referencias absolutas a .rodata ni instalación. Modo interno 6 reservado, no publicado por V27. Verificado orden de física, iluminación/niebla y tres grupos de píxeles de la invocación coordinadora; carga ordinaria integra descriptor listo y descarga ordinaria ocurre después del candidato. DeleteCellsJob identificado y handle 0x1207004 corregido: rastrea destrucción, no E/S; celdas líquidas/sólidas usan new/delete de MSVCR120, con cola compartida de asociaciones diferidas. Cola diferida global inicializada para 262144 referencias; RTTI as::Sprite/VegetationSprite; drenaje captura longitud y pone handle a cero antes de destructores, y el productor publica índice antes que puntero. Identificado intervalo encolado→publicación de handle. GridWorld +0x88/+0x8C vinculan/desvinculan sprites de CLiquidCell; worker difiere callbacks a listas +0x508/+0x514, reproducidas antes de ventana 0x71A7C4. Retirada activa estudiada invoca +0x9C antes de destructor, distinto de DeleteCellsJob. Desvinculación gráfica transfiere sprite a objeto registrado en vector global 0x1227014/18/1C; destructor 0xDB7C90 y consumidor 0xDB6A10 identificados. Notificación 0x718BB0 actualiza índice regional, sin prueba global de reentrada. Worker+0x458 se inicializa/reutiliza desde contexto de [scheduler+0x40]+0x10; relación local con mundo candidato acreditada en camino estudiado, no con singleton global. Retirada 1x1 omite notificación rectangular; inserción puede marcar asociación de vecino superior y notifica dos coordenadas. Exclusividad global y reentrada pendientes. tools/build_solid_retirement.py reproduce .text y manifiesto fuera del mod, sin instalación. Contención de incertidumbre integrada: status 14 prioritario, suspensión del planificador de la sesión y descarte de cola no admitida ante conversión incierta o timeout de conversión. Sin mutaciones de sólidos; FNV 791dd700, trece detours intactos; configuración vacía y conversiones opt-in. Revisión posterior a etapa 8 activa. Ver docs/THERMODYNAMICS_STABILITY.md. Cerrar Noita antes de actualizar.

Mecánica de muerte y reaparición, etapa 1 completada y funcionamiento confirmado manualmente por el autor el 2026-11-28. Etapa 2 completada: el autor confirma el sistema de estatuas y el HUD de corazones (61a6323 y 015b240). Etapa 3 completada: el autor confirma el funcionamiento del estado espiritual tras la corrección de ControlsComponent (24a7d98). Etapa 4 completada: el autor confirma el funcionamiento general de la pantalla de muerte tras la entrega del código abd37e7 y el ZIP de recursos. Los siete PNG requeridos están publicados y sus hashes Git coinciden con los del ZIP; la distribución de esta mecánica es autosuficiente. EXT-002 y Arcángel: etapa anterior completada y funcionamiento confirmado el 2026-11-28.

## Plan de reaparición confirmado por el autor

1. Hacer funcional la reaparición en el mismo mundo.
2. Estatua de checkpoint junto al corazón de cada Montaña Sagrada, activación por interacción E, cinco vidas; quinta muerte devuelve al inicio y desactiva el checkpoint. Estatua con física e indestructibilidad prevista. HUD pequeño de corazones debajo de las varitas; cinco slots consumibles o un corazón infinito en inicio. Inicio ilimitado.
3. Tras morir, regresar como alma al checkpoint o inicio; vuelo libre intangible, sin combate ni recogida, filtro etéreo blanco/azul, mano direccional que se reduce al acercarse al cadáver íntegro, E para resucitar.
4. Pantalla Derrotado con Rendición (izquierda, fuego frío, finalizar partida actual y comenzar otra por menú nativo) y Resurrección (derecha, fuego cálido, cerrar y seguir como alma). Informe cerrable de causa, tipo, hechizo/proyectil y daño letal.

Etapa 1 confirmada. La detección automática de etapa 2 falló según el autor; reemplazo y ajuste gráfico confirmados por el autor. Etapa 3 confirmada funcionalmente por el autor; etapa 4 confirmada funcionalmente por el autor. Las cuatro etapas quedan cerradas en cuanto a funcionamiento general; publicación de recursos gráficos completada. La recuperación de HP máximo continúa provisional.

## Decisiones confirmadas

- EXT-003: ingeniería inversa y ampliación nativa del motor para termodinámica numérica, dentro del mod SpellCraft existente, únicamente en main. Ocho etapas aprobadas; no crear otro mod ni infraestructura de pruebas no solicitada. Azerita será el primer consumidor previsto; valores y ficha técnica pendientes.

- El autor autoriza una extensión nativa propia y reutilizable de EXT-002; NoitaPatcher es solo referencia técnica.

- Primer impacto de daño sagrado positivo atribuido al jugador: carga.
- Siguiente impacto sagrado positivo: consume la carga y cura el 16 % de la porción sagrada efectiva de ese impacto, hasta el HP máximo.
- Sin cooldown, acumulación ni expiración. Daño ajeno, no sagrado o totalmente bloqueado no altera la carga. No revive al jugador.
- Aura ovalada translúcida, pulsante, color #FEC601, visible solo con carga. Ciclo de 2 s y opacidad 20–80 % provisionales.
- Trabajar exclusivamente en el mod principal y main. El autor prueba manualmente jugando. No añadir automatizaciones de prueba, sondas, diagnósticos, scripts de test ni modificaciones de laboratorio sin petición explícita.

## Estado del código

- Etapa 4: death_screen.lua presenta un modal al entrar en estado espiritual, congela su desplazamiento sin pausar el mundo, oculta HUD/guía, muestra informe cerrable y dos botones. EXT-002 agrega metadato opcional lethal desde HP antes/después sin modificar hooks. Rendición termina la partida por GameTriggerGameOver (la API pública no inicia otra automáticamente; se usa Nuevo juego nativo). Resurrección cierra modal y mantiene alma/cadáver. Se usa fallback textual si faltan las imágenes originales. Los siete recursos gráficos están incorporados al directorio assets y verificados contra el ZIP. Ver docs/RESPAWN.md.

- Etapa 3: spirit.lua conserva la entidad jugador, suspende componentes y restaura los previamente activos al revivir. ControlsComponent permanece activo a nivel del motor con su miembro enabled=false durante el estado espiritual; se restaura su valor original. Cadáver visual intacto independiente, coordenadas guardadas, arte de alma GIF convertido a 12 fotogramas de 24x24 y mano direccional, filtro shader privado. Consumo de una vida solo al entrar al estado espiritual, sin devolución al recuperar cuerpo. Movimiento WASD a 4 unidades/frame y radio 14 provisionales. No se confirma cobertura de IA por scripts, efectos de eliminación directa, guardado/carga ni visibilidad a través de terreno. Si no puede comenzar, conserva retorno directo previo. Ver docs/RESPAWN.md.

- Reaparición etapa 2: checkpoint.lua v2 elimina detección por bioma. Estatua junto a spawn_hp (corazón), con InteractableComponent, material Box2D protegido y sin DamageModelComponent. Se guardan identidad de origen, posición móvil y cinco vidas. Se integra HUD de corazones (arte aportado por el autor) y migración de montañas ya generadas si conservan el marcador coop_respawn. Primera a cuarta muerte retornan junto a la estatua, quinta vuelve al inicio. Misma estatua activa no recarga. Ver docs/RESPAWN.md.

- Reaparición etapa 1: módulo spellcraft/mechanics/respawn.lua y callbacks encadenados en init.lua. Espera nativa de eliminación, HP <= 0, traslado de la misma entidad en el mundo actual, restauración de HP; sin cadáver, interfaz ni reglas de pérdida de inventario. Ver docs/RESPAWN.md. Funcionamiento general confirmado por el autor.

- EXT-001: categorías nativas/Hestiagores; no repetir ingeniería inversa anterior. Pluma angelical y Apoteosis incorporadas al catálogo natural.
- EXT-002: proveedor nativo propio en spellcraft/extensions/damage/native.lua, conectado a la API normalizada mediante cola ordenada. Se verificó estáticamente el ejecutable aportado (SHA-256 registrado). Funcionamiento de la integración con Arcángel confirmado por el autor jugando en Noita.
- Arcángel: lógica, controlador, aura e iconos existentes; conectado en init.lua y registrado mediante append condicional al catálogo nativo cuando EXT-002 se instala. Sin entrega inicial.
- Se retiró la infraestructura de pruebas añadida específicamente para EXT-002 y Arcángel, incluidos los hooks automáticos en init.lua. Se restauraron init.lua y el test previo de inicio a sus versiones anteriores a 020c2fe. Las pruebas y el laboratorio de funcionalidades anteriores se conservan.

## Validación y límites

- Etapa 4: el autor confirma «listo, funciona» tras abd37e7 y la entrega del ZIP de recursos. Confirmación funcional general en su instalación, sin resultados individuales ni cobertura exhaustiva comunicados. Se mantienen los límites del informe y del reinicio nativo. Publicación completa: siete de siete PNG, verificados por hash en ccb2405.

- Etapa 3 (bec08cb): captura del autor muestra acceso inválido en VA 0xB5176E, lectura de 0x130. Análisis estático de noita.exe aportado y SHA-256 coincidente: instrucción mov ecx,[eax+0x130] tras consulta de ControlsComponent habilitado (RTTI comprobado); al suspenderlo se obtiene NULL. Se conserva activo el componente y se bloquea la entrada mediante su campo enabled. No se modifica el ejecutable ni EXT-002. El autor confirma «funciona, podemos continuar» sobre 24a7d98. Confirmación funcional general; no se garantiza ausencia de otras dependencias nativas ni cobertura exhaustiva.

- Etapa 2 original (4c2a298): el autor informa que no se guardó su checkpoint en la Montaña Sagrada. La causa exacta no se confirmó; se elimina la dependencia de la detección por bioma. El reemplazo fue confirmado funcionalmente por el autor en 61a6323; las capturas muestran el contador de texto superpuesto a las varitas. Se sustituye por iconos y se desplaza de GUI (7,32) a (23,48). El autor confirma el funcionamiento del ajuste gráfico publicado en 015b240 («funciona, podemos continuar»). No se garantiza protección ante eliminación explícita por scripts ni montaje exacto del HUD en toda resolución.

- Reaparición etapa 1: el autor confirma «funciona, podemos continuar» sobre el commit cfedf6c; confirmación funcional general, sin cobertura exhaustiva comunicada. Se conservan los límites de docs/RESPAWN.md.

- El autor confirma «comprobe y funciona» respecto de la implementación cfbbfd8. Confirmación funcional general; no se comunicaron resultados individuales ni cobertura exhaustiva. Esta confirmación corresponde a la etapa anterior, no a la reaparición.
- Limitaciones vigentes: entrega al final de la actualización; máscara sagrada combinada no desglosable se descarta, aunque la ruta de daño por tipos estudiada separa los impactos. No se aplica un límite adicional de overkill a la resta nativa. Ver docs/DAMAGE_API.md.

## Próximo paso

- EXT-003: revisión posterior a las ocho etapas. Tramo de sólidos V20–V24 reensamblado/cotejado; V26 refuerza exclusión de job previo. V27 delimita primera ruta a cuerpo tipo 0 con fixture propio, y se confirma que limpieza de celda 0x70D260 respeta slot de líquido sustituto. Tipo 0 posible por solid_static_type>0, sin confirmar materiales concretos; núcleo solid_retirement.c preparado. Contrato de suspensión por incertidumbre integrado en scheduler.lua/native.lua. Siguiente: acreditar propiedad de la ventana propietaria frente a otros productores y reentrada; diseñar dispatcher opt-in separado del preflight que forme ticket local, conserve entorno FP y publique resultado de thermal_solid_execute. Empaquetado reproducible del componente acreditado con herramienta de construcción; resta ampliar reserva y conectar dispatcher tras acreditar propiedad exclusiva; tres barreras de píxeles ya identificadas, job de descarga y asignador de celdas identificados; rastrear publicación/retirada de singleton+0x10, productor/consumidor de marca de asociación vecina +0x2F y caminos de notificación regional y retirada física; revisar llamadas externas que puedan solaparse y delimitar propietario común sin introducir esperas. Acreditar exclusividad y manejo irreversible si falla entrega pendiente antes de habilitar; no ampliar a dinámicos ni multicelda. No repetir investigaciones. Cotejar resto del fuente completo cuando pueda transferirse; no habilitar nuevas mutaciones sin auditar sus rutas. Persistencia nativa permanece deshabilitada hasta resolver integración. Las cuatro etapas de reaparición siguen cerradas.

## Pendientes de revisión posterior a la etapa 8

- Fusión/solidificación y cuerpos rígidos: reutilizar preflight V20–V24; resolver recuperación tras inserción, callbacks/fixtures, identidad, mapeo térmico de supervivientes recreados y creación/rollback de sólidos. No habilitar rutas incompletas.
- Conversiones regionales, reintento automático de pares/lotes cargados, continuación de excedente y exactitud numérica, casos límite de concurrencia y cruces de chunks que no impidan las etapas 7/8. Registrar fallos específicos nuevos aquí o en el documento técnico. Persistencia y estabilidad básicas sí pertenecen a la etapa 8; no aplazarlas por defecto.
- Compatibilidad general V25 validada por el autor sobre 061b3f3; quedan por validar rutas experimentales activadas, instalación efectiva del proveedor, el nuevo control de integridad, guarda V26 y cotejo del resto de fuente/bloque; verificar lo imprescindible antes de cada nueva mutación. No declarar resuelto lo aplazado.
- Persistencia: reutilizar SCTHERM1, capture.c y restore.c; completar vida/transferencia de imagen asíncrona, exclusividad global, compatibilidad/compresión, integración nativa y validación de guardado/carga. No modificar partidas hasta resolver el contrato.

## Referencias

- docs/THERMODYNAMICS.md: plan y evidencia estática de EXT-003.
- docs/THERMODYNAMICS_API.md: contrato, propiedad, uso y límites de API v1.
- docs/THERMODYNAMICS_STABILITY.md: presupuesto, rendimiento, estabilidad y persistencia.
- AGENTS.md: instrucciones permanentes.
- ENGINE_EXTENSIONS.md: historial técnico.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- CATALOGO.md: contenidos disponibles.
- docs/RESPAWN.md: plan, implementación y límites de reaparición.
