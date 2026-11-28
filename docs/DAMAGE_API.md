# EXT-002 — API de eventos de daño (v1 experimental)

Estado: contrato y normalización disponibles; proveedor nativo aún no implementado. La API no se carga automáticamente y no interviene en los daños de Noita.

## Contrato del proveedor

Cada evento representa un daño individual ya resuelto, en unidades internas de HP de Noita. sequence: entero positivo, único y creciente por sesión del proveedor; frame: fotograma; attacker: ID responsable (0 si desconocido); target: receptor; projectile: ID opcional (0 si no existe); kind: tipo de daño confirmado por el proveedor (DAMAGE_HOLY, otro DAMAGE_*, o MIXED); amount: cantidad final; holy_amount: porción sagrada efectiva obligatoria si MIXED. No se deduce el tipo por el nombre del proyectil, mensaje de muerte ni proximidad. El contrato exige que un proveedor real valide el tipo y cantidad antes de emitirlo. Los IDs de secuencia deben proceder de una única cola ordenada; no se garantiza deduplicación entre estados Lua separados ni se debe usar el frame como ID. No se distingue todavía exceso de daño sobre HP restante; se investigará el comportamiento nativo antes de fijar esta semántica.

D.normalize(event) devuelve una copia canónica o nil y razón. D.new_stream(listener) crea un consumidor ordenado dentro del mismo estado Lua, que descarta secuencias repetidas o atrasadas. No agrega impactos distintos del mismo frame. Si el listener falla, la secuencia se considera consumida para evitar repetir efectos.

## Arcángel — diseño y lógica aislada

Perk pasivo no acumulable; no tiene cooldown ni vencimiento de carga. Primer daño sagrado positivo atribuido al jugador carga el perk; el siguiente impacto sagrado positivo consume la carga y cura 16% de su daño sagrado efectivo. Curación limitada a la salud máxima. No sumar impactos; un bloqueo total, daño ajeno y daño no sagrado no alteran el estado. Tras consumir vuelve a inactivo. Aura ovalada translúcida #FEC601 que pulsa mientras está cargado. Propuesta visual: ciclo 2 s, opacidad 20–80%; ajustar con prueba física. La lógica pura está implementada en `spellcraft/perks/archangel/state.lua`; todavía no se conecta a entidades ni se registra el perk en el catálogo del jugador.

## Diagnóstico opcional

El callback estándar damage_received ofrece importe, mensaje, responsable, fatalidad e ID de proyectil, pero no garantiza el tipo. El callback death expone un bit field solo al morir. NoitaPatcher documenta un parche para GetDamageDetails, lo que sirve como precedente, no como dependencia ni como código adoptado. No se conoce aún una dirección o firma verificada para la compilación del autor.

Para probar en una partida desechable, copiar tests/manual_damage_probe/ como Noita/mods/spellcraft_damage_probe/, activar únicamente SpellCraft - Damage Probe, iniciar partida nueva y esperar el mensaje de fin. El diagnóstico ejecuta siete daños sobre seis entidades de prueba, no sobre el jugador. Registra casos sagrado, proyectil, resistencia 50%, inmunidad, dos impactos en el mismo frame y daño sin propietario. Registra resultados por print, GamePrint y GlobalsSetValue (spellcraft_damage_probe_log). El texto de daño de entrada es igual en todos los casos; los nombres de caso son etiquetas de laboratorio, no una detección de tipo. En un daño bloqueado el motor podría omitir el callback. No se requiere otro mod. Retirar el diagnóstico después. Los resultados reales todavía no se conocen.

## Verificación y próximos pasos

Pruebas locales: texlua tests/damage_api_mock.lua spellcraft (4 grupos PASS); texlua tests/damage_probe_mock.lua (1 grupo PASS); sintaxis de todos los Lua nuevos y XML bien formados. Se simulan las funciones de Noita; no se ejecutó el motor real. La parte sagrada de impactos mixtos debe comprobarse por separado. Primero ejecutar la sonda existente y continuar los componentes independientes de Arcángel. Si se confirma que hace falta un proveedor nativo, reutilizar la investigación disponible y verificar firmas/ABI de la compilación correspondiente con fallo seguro; no solicitar el ejecutable hasta justificar su necesidad. No se han modificado direcciones de memoria, ni init.lua, ni perk_list.lua. No se añade dependencia externa.

Referencias: https://noita.wiki.gg/wiki/Documentation:LuaComponent ; https://noita.wiki.gg/wiki/Damage_Types ; https://dexter.xn--dpping-wxa.eu/NoitaPatcher/noitapatcher.html .

## Lógica aislada de Arcángel

`transition(charged, player, event)` recibe eventos normalizados y ordenados por EXT-002 y devuelve el nuevo estado y la curación solicitada. `heal_hp(hp, max_hp, amount)` limita la curación, sin resucitar ni reducir HP. Pruebas escritas: `texlua tests/archangel_mock.lua spellcraft` (5 grupos; ejecución no verificada). La afirmación anterior de PASS para estos grupos fue incorrecta. Se consume la carga aun con HP completo. No se añade cooldown, expiración ni acumulación. No se conecta un proveedor nativo no verificado ni se modifica el catálogo. El controlador persistente, aura, iconos y conexión a un proveedor verificado (no localizado en el árbol publicado) quedan pendientes; no se repite su ingeniería inversa.

## Controlador aislado de Arcángel — etapa 2

`controller.lua` expone `attach(player)` idempotente, `is_charged(player)` y `new_session(player)` (una sola instancia de consumidor ordenado por sesión del proveedor, en su estado Lua). El booleano se almacena en el VariableStorageComponent del hijo del jugador y se conserva al recargar el módulo en la simulación. El consumidor lee HP y HP máximo, guarda la transición antes de aplicar la curación directa y no revive. Reiniciar el consumidor solo al comenzar una nueva sesión de proveedor; la deduplicación no se comparte entre estados Lua. El controlador no se carga automáticamente ni registra el perk. La persistencia de partidas y la escritura de HP en Noita real están pendientes; un error durante la aplicación puede consumir la carga sin curar.

Verificación actual en texlua: `tests/archangel_mock.lua spellcraft` (5 PASS), `tests/damage_api_mock.lua spellcraft` (4 PASS), `tests/damage_probe_mock.lua` (1 PASS), `tests/archangel_controller_mock.lua spellcraft` (5 PASS); total 15 grupos simulados. Los siete archivos Lua originales se cotejaron con sus hashes Git. Los dos Lua nuevos pasaron texluac -p y el XML fue validado como bien formado. Esto sustituye el estado histórico de pruebas de Arcángel no ejecutadas, sin alterar el hecho de que el reporte previo era incorrecto. Siguiente: aura e iconos; después sonda real y conexión del proveedor.

## Aura e iconos — etapa 3

El controlador incorpora un SpriteComponent propio, inicialmente transparente, que sigue la posición del jugador sin modificar su sprite. visual.lua calcula una curva cosenoidal de 120 fotogramas (2 s a 60 fps), alpha 0.20–0.80 si está cargado y 0 si no. aura_tick.lua sincroniza cada fotograma; un registro ausente oculta el efecto y un controlador huérfano se elimina. Aura RGBA original de 40x48 con anillo ovalado #FEC601 y borde suave; offset provisional (20,29), emisivo. Iconos RGBA originales de 16x16, halo y alas doradas; variante de mundo con contorno oscuro. No se registra el perk ni se modifica el proveedor. `texlua tests/archangel_visual_mock.lua spellcraft`: 3 grupos PASS reales con simulación de componentes. Lua nuevo y prueba pasan texluac -p; XML bien formado; dimensiones PNG verificadas. No se reejecutaron las 15 pruebas anteriores. Posición, opacidad efectiva, apariencia, iconos y comportamiento real del sprite están pendientes de revisión en Noita. Siguiente: validar sonda EXT-002 en juego y resolver proveedor.

## Método de prueba vigente — laboratorio principal

Se sustituye el procedimiento de instalación independiente para el autor por un hook temporal al final de spellcraft/init.lua. El módulo de laboratorio damage_probe.lua reproduce los seis casos de la sonda, con entidades propias eliminadas al terminar o al abortar (LifetimeComponent de respaldo). El observador guarda los resultados en el componente temporal del objetivo, sin extracción de archivos de guardado. El usuario actualiza SpellCraft y entra al juego normalmente; una vez por carga del módulo se muestran resultados abreviados S/P/R/B/D/N, daño/atribución/tipo de GetDamageDetails. Las etiquetas son los estímulos conocidos, no detección nativa; la presencia de una función no prueba su contrato. El proveedor de EXT-002 sigue pendiente. El hook debe retirarse después de la prueba. No se ha ejecutado esta adaptación en Lua ni en Noita en esta sesión.
