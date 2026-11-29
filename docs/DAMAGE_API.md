# EXT-002 — API de eventos de daño (v1 experimental)

Estado: proveedor nativo propio experimental implementado para el ejecutable Windows x86 identificado; conectado a Arcángel. Verificación estática realizada, funcionamiento de la integración con Arcángel confirmado manualmente por el autor el 2026-11-28.

## Contrato del proveedor

Cada evento representa un daño individual ya resuelto, en unidades internas de HP de Noita. sequence: entero positivo, único y creciente por sesión del proveedor; frame: fotograma; attacker: ID responsable (0 si desconocido); target: receptor; projectile: ID opcional (0 si no existe); kind: tipo de daño confirmado por el proveedor (DAMAGE_HOLY, otro DAMAGE_*, o MIXED); amount: cantidad final; holy_amount: porción sagrada efectiva obligatoria si MIXED. No se deduce el tipo por el nombre del proyectil, mensaje de muerte ni proximidad. El contrato exige que un proveedor real valide el tipo y cantidad antes de emitirlo. Los IDs de secuencia deben proceder de una única cola ordenada; no se garantiza deduplicación entre estados Lua separados ni se debe usar el frame como ID. La implementación conserva la resta efectiva que ejecuta el motor, incluso si deja HP negativo; no aplica todavía un límite adicional por HP restante.

D.normalize(event) devuelve una copia canónica o nil y razón. D.new_stream(listener) crea un consumidor ordenado dentro del mismo estado Lua, que descarta secuencias repetidas o atrasadas. No agrega impactos distintos del mismo frame. Si el listener falla, la secuencia se considera consumida para evitar repetir efectos.

## Arcángel — diseño y lógica aislada

Perk pasivo no acumulable; no tiene cooldown ni vencimiento de carga. Primer daño sagrado positivo atribuido al jugador carga el perk; el siguiente impacto sagrado positivo consume la carga y cura 16% de su daño sagrado efectivo. Curación limitada a la salud máxima. No sumar impactos; un bloqueo total, daño ajeno y daño no sagrado no alteran el estado. Tras consumir vuelve a inactivo. Aura ovalada translúcida #FEC601 que pulsa mientras está cargado. Propuesta visual: ciclo 2 s, opacidad 20–80%; ajustar con prueba física. La lógica pura está implementada en `spellcraft/perks/archangel/state.lua`, con controlador y aura aislados; conectado al proveedor y registrado condicionalmente cuando este se instala.

## Implementación y limitaciones

El callback estándar damage_received ofrece importe, mensaje, responsable, fatalidad e ID de proyectil, pero no garantiza el tipo. El callback death expone un bit field solo al morir. NoitaPatcher documenta un parche para GetDamageDetails como precedente, no como dependencia ni código adoptado. La compilación del autor fue analizada estáticamente; los puntos de captura y sus firmas se detallan abajo. No se deduce el tipo por etiquetas ni nombres.

El controlador expone attach(player), is_charged(player) y new_session(player), con una instancia de consumidor por sesión ordenada. Guarda la carga en VariableStorageComponent y limita la curación al HP máximo, sin revivir. Un error al aplicar HP puede consumir la carga sin curar. La deduplicación no se comparte entre estados Lua. El autor confirma el funcionamiento general de Arcángel; no comunicó resultados separados de persistencia ni mediciones de HP.

El aura utiliza un SpriteComponent propio inicialmente transparente, visual.lua y aura_tick.lua; ciclo cosenoidal de 120 frames, alpha 0.20–0.80 con carga y 0 sin carga. Textura RGBA 40x48, color #FEC601, offset provisional (20,29); iconos originales 16x16. No altera el sprite del jugador.

## Investigación del proveedor nativo propio (2026-11-28)

El autor autoriza desarrollar EXT-002 como extensión nativa propia y reutilizable, con Arcángel como primer consumidor, sin adoptar NoitaPatcher como dependencia. Se inspeccionó el código de referencia externo en el commit bbcc587d2f1ffe82905431b4518ba43c8f56e075, sin copiarlo al mod.

- Punto candidato: `TakeDamage_Impl`. La referencia localiza la función mediante una referencia en código a la cadena `TakeDamage_Impl() - DamageModelComponent couldn't be found` y determina los límites de función. Es un anclaje de investigación, no una dirección ni una firma validadas para nuestro ejecutable.
- La referencia describe una convención de llamada x86 no estándar con argumentos en ECX, EDX y XMM2, además de argumentos de pila. La estructura contiene una región de 0x40 bytes asociada a daños por tipo; no se conoce todavía su distribución ni si representa daño efectivo después de resistencias. El hook de referencia conserva una máscara de tipos en el contexto de los callbacks de daño, pero GetDamageDetails no devuelve importes por tipo ni una secuencia global de impactos. No basta para cumplir el contrato MIXED de EXT-002.
- Compilación objetivo ya identificada en ENGINE_EXTENSIONS.md: master, hash de versión 9dbd52ced019a643169a2db02f46c77f8766c6e5, SHA-256 de noita.exe 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD.
- Próximo paso: inspeccionar estáticamente esa compilación o el desensamblado existente de TakeDamage_Impl y de la ruta que aplica el daño. Confirmar punto de captura, ABI, identificación de entidades, orden de eventos y semántica de importes por tipo tras modificadores. No instalar hooks ni publicar importes inferidos hasta disponer de evidencia. Preservar ejecución nativa y entregar eventos normalizados al consumidor Lua desde un contexto válido. El autor realizará las pruebas jugando normalmente.

Fuentes técnicas de referencia: [localización de TakeDamage_Impl](https://github.com/dextercd/NoitaPatcher/blob/bbcc587d2f1ffe82905431b4518ba43c8f56e075/src/main.cpp), [estructura y hook de contexto](https://github.com/dextercd/NoitaPatcher/blob/bbcc587d2f1ffe82905431b4518ba43c8f56e075/src/damage_detail.cpp), [contrato GetDamageDetails](https://github.com/dextercd/NoitaPatcher/blob/bbcc587d2f1ffe82905431b4518ba43c8f56e075/Documentation/noitapatcher.lua).

Estado histórico de la investigación de referencia. La inspección del binario aportado y la implementación posterior se describen a continuación.


## Implementación propia — compilación verificada estáticamente

El archivo noita.exe aportado coincide exactamente con el SHA-256 registrado: 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD. PE32 x86, base preferida 0x400000, TimeDateStamp 0x6794EE3C, SizeOfImage 0xEE9000, entry RVA 0x9FD290. No se ejecutó ni modificó ni publicó el archivo original.

- TakeDamage_Impl: RVA 0x6B9A90; referencia a la cadena de error en 0x6B9AF7. ECX receptor, EDX DamageModelComponent, XMM2 importe inicial, [EBP+8] descripción, [EBP+0xC] máscara, [EBP+0x10] argumento de daño. El llamador limpia 12 bytes. La conversión nativa de DAMAGE_HOLY devuelve 0x100000 en RVA 0x5D727; el caso correspondiente multiplica por [DamageModel+0xA4] en RVA 0x6B9D83.
- La ruta de distribución que comienza en RVA 0x6B8F10 procesa por separado los tipos; su llamada sagrada en 0x6B9579 recibe exclusivamente 0x100000. No se afirma que todas las rutas del motor separen todas las máscaras.
- Escrituras de HP en TakeDamage_Impl: RVA 0x6BB45E (normal, XMM1; antes de la limitación por HP máximo), 0x6BB1DE y 0x6BB34F (protecciones letales, XMM0). Los dos casos especiales desactivan la resta normal. HP es double en [ESI+0x48], máximo en [ESI+0x50]. El receptor se conserva en [ESP+0x14] y los argumentos en [ESP+0x48] antes de pushes locales; los casos especiales requieren sumar 8 bytes. El ID de entidad está en el primer DWORD, corroborado por EntityGetRootEntity (RVA 0x394081); responsable y proyectil en +0x58 y +0x64 del argumento de daño, coherentes con la construcción del mensaje en 0x6BACA8 y 0x6BACBF. GameGetFrameNum confirma la lectura del primer DWORD del objeto cuyo puntero global está en RVA 0xE2374C.
- native.lua verifica cabecera PE, firmas de contexto y bytes originales, reserva datos RW y código RX; instala tres saltos de cinco bytes en la misma página durante inicialización del mod. Los stubs preservan registros, flags y SSE, copian únicamente valores escalares en una cola de 8192 registros con exclusión mutua, reproducen la escritura desplazada y saltan a la continuación. No se llama a Lua desde el código nativo. El consumidor drena la cola con una función propia cdecl, conserva el orden y asigna secuencias crecientes. Se reengancha a una instalación propia completa solamente si el marcador y todos los bytes coinciden. No se reemplazan detours ajenos ni se modifica el ejecutable en disco.
- Se emite la diferencia de HP antes/después de la escritura nativa; para aumentos de HP se respeta el límite máximo, y no se interpreta una protección letal como curación. Las escrituras sin cambio no producen evento. Para máscaras únicas se usa la tabla de nombres obtenida de la conversión nativa de RVA 0x5D6A70. Las máscaras combinadas sin bit sagrado reciben holy_amount=0; las combinadas con bit sagrado que no permiten desglose se descartan, nunca se estima su porción. La resta que deja HP negativo conserva el exceso de daño hasta que el autor determine una semántica de overkill distinta. Si la cola se desborda, se descarta el lote y se suspende la entrega hasta la siguiente sesión para evitar paridad incorrecta por pérdida de eventos.
- El init instala el proveedor de forma condicional, registra Arcángel mediante append propio solo si la instalación tiene éxito, y entrega eventos al final de la actualización del mundo. El controlador existente decide si el jugador posee el perk, alterna carga y cura 16 %. Reinicia el consumo al inicializar el mundo. Sin entrega inicial ni diagnóstico. El procesamiento al final de la actualización puede diferir de una reacción sincrónica en el mismo fotograma (por ejemplo, adquisición del perk y daño en ese fotograma o muerte antes de recibir una curación). No se resucita al jugador. No se garantiza cobertura de daños que no pasen por los tres puntos de escritura, mods que alteren esos puntos ni máscaras sagradas combinadas no desglosables. El autor confirma que la implementación funciona en Noita real; no se comunicó cobertura exhaustiva de las rutas ni resultados individuales.

Se inspeccionaron las instrucciones del ejecutable y se ensamblaron/desensamblaron estáticamente las plantillas x86 propias para revisar la preservación de la instrucción y registros. No se ejecutó código de prueba ni se añadió infraestructura de pruebas.

## Validación manual — 2026-11-28

El autor confirma «comprobe y funciona» tras la integración publicada en cfbbfd8710fbfd442f26de3ff76a0c37d7772eda. Se registra como confirmación funcional general en el juego, no como certificación de todos los casos ni eliminación de las limitaciones descritas. No se realizan pruebas adicionales ni cambios de código.

## Método de trabajo vigente

Por instrucción expresa del autor se eliminan la sonda autónoma, la sonda automática del laboratorio principal y los scripts de pruebas añadidos para EXT-002/Arcángel. No se añaden más pruebas ni instrumentación sin petición explícita. El autor verifica el funcionamiento jugando normalmente. El historial de pruebas anteriores queda en Git y ENGINE_EXTENSIONS.md; no implica validación en el motor real. No se modifica la mecánica de otros contenidos.

Referencias: https://noita.wiki.gg/wiki/Documentation:LuaComponent ; https://noita.wiki.gg/wiki/Damage_Types ; https://dexter.xn--dpping-wxa.eu/NoitaPatcher/noitapatcher.html .

## Consumidor de informe de muerte — etapa 4

El proveedor nativo añade a su evento normalizado el metadato opcional `lethal`: verdadero solo para una resta positiva que cruza de HP anterior > 0 a HP posterior <= 0. No se añaden hooks ni campos obligatorios al contrato de normalización. El informe de muerte consume este dato para el jugador normal, conserva el evento del fotograma actual o inmediatamente anterior, y no deduce el tipo ni el importe si no se dispone de un evento válido. La identidad se resuelve a partir de los IDs si las entidades siguen accesibles; no se garantiza identificar la carta exacta de hechizo. La cantidad se convierte a HP visible multiplicando por 25. La implementación del consumidor está en spellcraft/mechanics/death_screen.lua; se mantienen las limitaciones de cobertura y los resultados de validación anteriores.
