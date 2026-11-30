# Estado de desarrollo — SpellCraft

Actualizado: 2026-11-29. Rama única: main.

## Tarea activa

EXT-003: etapas 1/2 completadas; compatibilidad general V1, V9 y V14 confirmada por el autor (estrés de lava sin pérdida perceptible), no mediciones térmicas. Etapas 3/4/5: base acotada implementada. Etapa 6 en curso: V19 añade vaporización/condensación experimental por pares individuales con calor latente positivo. Limita Q al requisito de fase, reserva y publica Q/−Q en ambos extremos; una celda totalmente cargada genera solicitud V15 diferida con excedente cero. Si falla la sustitución, la transferencia ya realizada no se repite; phase_charged distingue fallo previo a inserción. Un solo cambio de clase por contacto, sin otra conversión simultánea; lotes regionales mantienen V18. Conserva pares mixtos y gas→gas V18. Configuración vacía, conversiones desactivadas por defecto, 13 detours. Parche V19 ensamblado y cotejado, no recompilado fuente combinado completo. V15–V24 sin validación en Noita. Investigación previa V20: consumidor 0x71D020 y destrucción de excluidos 0x71DFD8 resueltos en ruta ordinaria; supervivientes reasociados conservan identidad, rama destructiva recrea por IDs. Hook existente de destructor invalida estado por puntero. Fábrica 0x71BD10 devuelve cuerpo, no celda ni garantía de inserción. Caso sin supervivientes deriva a eliminación integral 0x71C780→0x9BF200; limpieza compara identidad de slot. Ventana 0x71A7C4 anterior al flag de física +0x191D8 verificada, notificaciones y callbacks de retirada identificados; cell+0x18 es puntero directo de cuerpo. Candidato insertar líquido precreado→eliminar cuerpo exacto; falta recuperación ante fallo posterior a inserción. V20 introduce preflight explícito 3→1; V21 corrige llamada inválida 0x90C→0x90E a pair_find y excluye listas físicas +0xC4/+0xC8 activas y cuerpos sin una única fixture. V22 comprueba enlaces inversos +0xB4 de lista física y documenta posible finalización dirigida 0x9BF200 si la retirada integral quedó incompleta; no se habilita esa llamada. V23 valida ID lógico 64 bits de cuerpo y celda (+0x110/+0x114, +0x38/+0x3C), pertenencia, enlace inverso de asociación y ausencia de duplicados; identifica que el listener elimina por ID sin verificar valor. V24 exige callback y listener conocidos y mapa ID→cuerpo exacto, búsqueda acotada; fusión bloqueada por falta de recuperación postinserción y efectos de fixture/callback no resueltos. No cambia materia/energía ni habilita sustitución. Parche incremental ensamblado/cotejado; fuente completo no recompilado ni validación Noita. Pendientes: fusión/solidificación y contrato de propiedad/reconstrucción de cuerpos rígidos, conversiones regionales, continuación de excedente y exactitud numérica, propiedad/concurrencia, cruces de chunks, persistencia y validación térmica. Cerrar Noita antes de actualizar. Ver docs/THERMODYNAMICS.md.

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

- Las cuatro etapas funcionales de muerte y reaparición siguen cerradas. EXT-003: etapa 6, continuar investigación V20 (consumidor +0x59C resuelto: 0x71D020→0x71E120→0x71D230); vida de excluidos y ramas de reasociación/destrucción documentadas. Caso sin supervivientes deriva a 0x71C780 (elimina registro/celdas/asociación) y 0x9BF200 (física, retorno ignorado). Ventana/notificaciones/callbacks documentados. Preflight V24 verifica propiedad en mapa de listener; finalización dirigida 0x9BF200 no habilitada por efectos de callbacks/fixtures y falta de rollback postinserción. No ampliar filtros sin resolver contrato. Próximo avance independiente: reintento de fase líquido↔gas cargada sin intercambio nuevo, y verificar fuente/bytecode combinado antes de mutaciones; mantener fusión deshabilitada; reutilizar preflight y repetir tras constructor; excluir ramas especiales +0x1AF y fragmentos destructivos; resolver mapeo térmico de supervivientes recreados y verificación/rollback de creación sólida; no usar fábrica de líquidos/gases para tipo 3. V19 ya conecta carga térmica y sustitución líquido↔gas en un par individual; revisar integración, tratamiento de conversiones en lotes, reintentos de fase cargada sin flujo y energía restante. Mantener opciones opt-in. No añadir sondas ni alterar reaparición.

## Referencias

- docs/THERMODYNAMICS.md: plan y evidencia estática de EXT-003.
- AGENTS.md: instrucciones permanentes.
- ENGINE_EXTENSIONS.md: historial técnico.
- docs/DAMAGE_API.md: contrato y limitaciones de EXT-002.
- CATALOGO.md: contenidos disponibles.
- docs/RESPAWN.md: plan, implementación y límites de reaparición.
