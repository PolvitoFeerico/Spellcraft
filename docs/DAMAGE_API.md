# EXT-002 — API de eventos de daño (v1 experimental)

Estado: contrato y normalización disponibles; proveedor nativo aún no implementado. La API no se carga automáticamente y no interviene en los daños de Noita.

## Contrato del proveedor

Cada evento representa un daño individual ya resuelto, en unidades internas de HP de Noita. sequence: entero positivo, único y creciente por sesión del proveedor; frame: fotograma; attacker: ID responsable (0 si desconocido); target: receptor; projectile: ID opcional (0 si no existe); kind: tipo de daño confirmado por el proveedor (DAMAGE_HOLY, otro DAMAGE_*, o MIXED); amount: cantidad final; holy_amount: porción sagrada efectiva obligatoria si MIXED. No se deduce el tipo por el nombre del proyectil, mensaje de muerte ni proximidad. El contrato exige que un proveedor real valide el tipo y cantidad antes de emitirlo. Los IDs de secuencia deben proceder de una única cola ordenada; no se garantiza deduplicación entre estados Lua separados ni se debe usar el frame como ID. No se distingue todavía exceso de daño sobre HP restante; se investigará el comportamiento nativo antes de fijar esta semántica.

D.normalize(event) devuelve una copia canónica o nil y razón. D.new_stream(listener) crea un consumidor ordenado dentro del mismo estado Lua, que descarta secuencias repetidas o atrasadas. No agrega impactos distintos del mismo frame. Si el listener falla, la secuencia se considera consumida para evitar repetir efectos.

## Arcángel — diseño y lógica aislada

Perk pasivo no acumulable; no tiene cooldown ni vencimiento de carga. Primer daño sagrado positivo atribuido al jugador carga el perk; el siguiente impacto sagrado positivo consume la carga y cura 16% de su daño sagrado efectivo. Curación limitada a la salud máxima. No sumar impactos; un bloqueo total, daño ajeno y daño no sagrado no alteran el estado. Tras consumir vuelve a inactivo. Aura ovalada translúcida #FEC601 que pulsa mientras está cargado. Propuesta visual: ciclo 2 s, opacidad 20–80%; ajustar con prueba física. La lógica pura está implementada en `spellcraft/perks/archangel/state.lua`, con controlador y aura aislados; aún no se conecta al proveedor ni se registra el perk.

## Implementación y limitaciones

El callback estándar damage_received ofrece importe, mensaje, responsable, fatalidad e ID de proyectil, pero no garantiza el tipo. El callback death expone un bit field solo al morir. NoitaPatcher documenta un parche para GetDamageDetails como precedente, no como dependencia ni código adoptado. No se conoce una firma nativa verificada para la compilación del autor. No se deduce el tipo por etiquetas ni nombres.

El controlador expone attach(player), is_charged(player) y new_session(player), con una instancia de consumidor por sesión ordenada. Guarda la carga en VariableStorageComponent y limita la curación al HP máximo, sin revivir. Un error al aplicar HP puede consumir la carga sin curar. La deduplicación no se comparte entre estados Lua. La persistencia y la escritura de HP en Noita real no están verificadas.

El aura utiliza un SpriteComponent propio inicialmente transparente, visual.lua y aura_tick.lua; ciclo cosenoidal de 120 frames, alpha 0.20–0.80 con carga y 0 sin carga. Textura RGBA 40x48, color #FEC601, offset provisional (20,29); iconos originales 16x16. No altera el sprite del jugador.

## Método de trabajo vigente

Por instrucción expresa del autor se eliminan la sonda autónoma, la sonda automática del laboratorio principal y los scripts de pruebas añadidos para EXT-002/Arcángel. No se añaden más pruebas ni instrumentación sin petición explícita. El autor verifica el funcionamiento jugando normalmente. El historial de pruebas anteriores queda en Git y ENGINE_EXTENSIONS.md; no implica validación en el motor real. No se modifica la mecánica de otros contenidos.

Referencias: https://noita.wiki.gg/wiki/Documentation:LuaComponent ; https://noita.wiki.gg/wiki/Damage_Types ; https://dexter.xn--dpping-wxa.eu/NoitaPatcher/noitapatcher.html .
