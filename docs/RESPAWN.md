# Mecánica de muerte y reaparición

## Etapas definidas por el autor — 2026-11-28

1. Implementar la reaparición funcional en el mismo mundo tras morir.
2. Checkpoints en Montañas Sagradas con cinco vidas; quinta muerte devuelve al inicio. La zona inicial no tiene límite de vidas.
3. Según la decisión anterior, considerar la recuperación del propio cadáver u otra mecánica complementaria. No se ha aprobado ninguna de estas variantes todavía.
4. Crear una interfaz de muerte que se pueda cerrar, que explique quién mató al jugador y cómo (entidad, tipo de daño y/o hechizo cuando se pueda identificar), y una pantalla de muerte original de estilo soulslike. Diseñar su estética y comportamiento al llegar a esta etapa.

## Etapa 1 — implementación

Se emplea el campo nativo `DamageModelComponent.wait_for_kill_flag_on_death` para diferir la eliminación definitiva de la entidad jugador. El campo está documentado en la API de Noita y existe un precedente público de reaparición con ese mecanismo. No se copia código de terceros ni se modifica el ejecutable.

El ejecutable aportado por el autor (SHA-256 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD) confirma estáticamente que la ruta normal de daño en TakeDamage_Impl compara el HP con cero en RVA 0x6BB47E y salta sobre el tratamiento letal si es positivo. El módulo comprueba HP <= 0, después del procesamiento del daño, sin impedir que el impacto reduzca el HP a cero. No toma el indicador fatal del callback como criterio, porque puede preceder a protecciones nativas.

`spellcraft/mechanics/respawn.lua` prepara el campo de espera en el jugador normal y comprueba su vida en los callbacks de actualización, incluyendo la aparición. Si la vida llega a cero o menos, traslada la misma entidad a un destino y restaura su HP. Se conserva el mundo actual, no se crea una nueva entidad ni se reinicia la partida. Se conserva implícitamente el inventario y el progreso ligados a esa entidad; no se implementan reglas de pérdida ni recompensas. Se pone a cero la velocidad del personaje al trasladarlo, sin modificar otros estados. Los callbacks se encadenan con los ya existentes, incluido EXT-002 y el laboratorio anterior.

**Valores provisionales exclusivamente para hacer funcionar la etapa 1:** coordenadas de inicio definidas por las Magic Numbers nativas DESIGN_PLAYER_START_POS_X/Y y recuperación hasta la vida máxima. No representan una decisión definitiva de checkpoints, destino, salud de reaparición ni penalizaciones. No se crean checkpoints, cadáveres ni interfaces. No se regeneran cargas de hechizos, no se limpia el terreno y no se otorga invulnerabilidad.

**Límites:** es una muerte lógica con HP letal y reaparición de la misma entidad antes de su eliminación, no una muerte nativa irreversible con ragdoll y recreación del jugador. Se excluyen las formas polimórficas, los kills explícitos y el final completado; no se garantiza cobertura de otras rutas de eliminación directa. Un destino provisional puede estar modificado o resultar peligroso. El mod no elimina efectos persistentes; podrían volver a causar daño después del traslado. No se confirma guardado/carga, interacción con mods ajenos ni cobertura exhaustiva de casos en el motor real. No se añade infraestructura de pruebas.

Fuentes: [DamageModelComponent](https://noita.wiki.gg/wiki/DamageModelComponent); [precedente público de espera de muerte y reaparición](https://steamcommunity.com/app/881100/discussions/3/1749023254245163127/). Análisis estático propio del ejecutable aportado: RVA 0x6BB479–0x6BB482.

## Validación de la etapa 1 — 2026-11-28

El autor confirma «funciona, podemos continuar» respecto de la implementación publicada en cfedf6c7677548385aedf09913df3d02134d0bf2. Se cierra la etapa 1 con confirmación funcional general en el juego; se conservan los límites técnicos y no se atribuyen resultados individuales no comunicados. No se modifica el código.

## Etapa 2 — checkpoints mediante estatuas

El autor confirma el fallo del checkpoint automático de 4c2a298: no se guardó en la Montaña Sagrada. Se abandona la detección mediante BiomeMapGetName y regiones contiguas; no se afirma una causa específica del fallo.

- Cada llamada nativa a spawn_hp en data/scripts/biomes/temple_altar.lua conserva su comportamiento (corazón de curación, recarga de hechizos y demás contenido) y genera una estatua a su izquierda. La identidad persistente deriva de las coordenadas originales de generación, no de la posición física móvil. Se evita duplicar por flag de partida. Para montañas ya generadas, se intenta incorporar la estatua junto al marcador nativo coop_respawn cuando se encuentra cargado; si el marcador no existe en una partida antigua, no se infiere una posición ni se restaura el corazón.
- La estatua reutiliza la silueta nativa temple_statue_01 y PhysicsBody2Component/PhysicsImageShapeComponent con gravedad y colisiones normales. Material propio spellcraft_checkpoint_stone, derivado de rock_box2d_hard sin reacciones heredadas, HP 1000000, durabilidad 16, crackability 0, etiquetas indestructible, sunbaby_ignore_list y matter_eater_ignore_list. No tiene DamageModelComponent ni etiquetas de entidad mortal o hittable. La protección del cuerpo material se basa en las propiedades nativas de material indestructible; no se garantiza protección contra eliminación directa de entidades por otros scripts o efectos excepcionales. Su posición puede cambiar cuando cae o es desplazada.
- Interacción mediante InteractableComponent (radio 34, acción Activar checkpoint, tecla de interacción nativa E por defecto). Solo un jugador normal vivo activa; guardar al pulsar, nunca al entrar automáticamente. Cinco vidas al activar una estatua distinta o una sin checkpoint activo. Interactuar con la misma estatua activa no repone vidas. Se informa en el juego al activar.
- Se usa una clave de estado v2; no se migran estados automáticos v1 que podrían ser inválidos. Se guarda identidad estable, última posición real y vidas restantes en GlobalsSetValue. El script de seguimiento actualiza la posición mientras la estatua activa está cargada; al morir se consulta su transform actual si está cargada, o se usa el último guardado si está descargada. Reaparición junto al cuerpo (offset provisional -24,-8). No se restaura terreno ni se garantiza que el destino siga siendo seguro. No se invoca la física de zonas descargadas.
- Primera a cuarta muerte retornan a la estatua (4, 3, 2, 1 vidas restantes); quinta muerte vuelve a la zona inicial y borra estado activo. Después se puede activar de nuevo una estatua al regresar. Sin checkpoint activo, reapariciones ilimitadas al inicio. Se mantienen la vida máxima provisional, el inventario y las reglas de etapa 1.
- HUD de solo lectura mediante GuiText: Vidas: N/5, o Vidas: sin límite (inicio) sin checkpoint activo. Coordenadas GUI (7,32), debajo de la zona de la barra nativa de varitas; ajuste visual pendiente del autor. No constituye la interfaz de muerte de la etapa 4.

Implementación: spellcraft/mechanics/checkpoint.lua, directorio spellcraft/mechanics/checkpoint/ (statue.xml, materials.xml, interact.lua, track.lua, temple_append.lua, hud.lua), integración en respawn.lua e init.lua. Referencias: [spawn_hp nativo](https://github.com/vexx32/noita-data/blob/main/scripts/biomes/temple_altar.lua), [estatua nativa](https://github.com/vexx32/noita-data/blob/main/entities/props/temple_statue_01.xml), [materiales nativos](https://github.com/vexx32/noita-data/blob/main/materials.xml), [InteractableComponent](https://noita.wiki.gg/wiki/Documentation:InteractableComponent), [LuaComponent](https://noita.wiki.gg/wiki/Documentation:LuaComponent), [API Lua](https://noita.wiki.gg/wiki/Lua_api). Se emplean recursos del juego y APIs documentadas, no dependencias externas.

Pendiente de confirmación manual del autor: aparición, interacción, física, resistencia, seguimiento, contador y retorno. No se han validado guardado/carga, mapas modificados, mundos paralelos ni NG+. No se incorporan pruebas ni diagnósticos. Cadáver y pantalla de muerte siguen pendientes.
