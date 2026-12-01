# EXT-003 — API termodinámica propia v1

Estado: etapa 7 recorrida con API v1 y puente inter-VM acotado. Implementación Lua sobre proveedor nativo V25, sin nuevo hook ni modificación del bloque de 0x5000 bytes. Revisión estática; ejecución en Noita pendiente.

## Acceso y ciclo de vida

Desde el mismo estado Lua que ejecuta el init.lua de SpellCraft, después de OnWorldInitialized:

```lua
local thermal,err=dofile("mods/spellcraft/extensions/thermodynamics/api.lua")
if not thermal then return end
local ticket,why=thermal.get_temperature(100,200)
-- En una actualización posterior, no mediante espera bloqueante:
if ticket then
    local status,celsius,material,state=ticket.poll()
    -- status "ok": state.latent_j y state.direction (si aplica).
end
```

El acceso devuelve nil y motivo cuando no está disponible. La tabla publicada SpellCraftThermodynamics existe solo después de instalar y configurar correctamente el proveedor; version=1, available() indica que el controlador sigue activo. No utilizar dofile(native.lua).attach() para acceder paralelamente al buzón: el planificador es su único propietario. Desde estados independientes api.lua devuelve un cliente del puente si está disponible; no comparte tablas Lua ni adjunta otro proveedor. También se ofrece la ruta pública mods/spellcraft/api/thermodynamics.lua. Ver sección de transporte.

## Operaciones

Las coordenadas son enteros mundiales de 32 bits. Los nombres de material se resuelven por proveedor y las operaciones físicas que necesitan perfil usan únicamente perfiles configurados al inicio. Unidades: °C, J por celda, J/K por celda, W/K y segundos. Las siguientes funciones son asíncronas y devuelven ticket o nil,motivo:

| Función | Argumentos | Contrato |
| --- | --- | --- |
| get_temperature | x,y,options | Lectura en visita nativa. |
| set_temperature | x,y,celsius,options | Fija temperatura de celda presente en la visita; no representa energía conservada ni preservación de meseta. |
| clear_temperature | x,y,options | Elimina override de celda; no borra materia. |
| apply_energy | x,y,material,heat_j,options | Energía firmada no nula; requiere perfil con regla de fase. |
| retry_charged_phase | x,y,material,options | Q=0; propuesta para fase completamente cargada según clases soportadas por la ruta nativa. |
| exchange_source | x,y,material,target,G,seconds,options | Contacto con reservorio fijo; usa C registrada en perfil y ruta de fase cuando corresponda. |
| exchange_pair | x,y,axis,material_a,material_b,area,distance,seconds,options | Conducción entre dos celdas filtradas; axis horizontal/vertical; no atraviesa chunks. G calculada con conductividades configuradas. |

options puede omitirse. timeout_frames es entero 1..3600 (por defecto 30) desde la admisión al buzón, no desde la cola. convert=true solicita, para apply_energy/retry_charged_phase/exchange_source de fase, que el controlador prepare y ejecute la conversión si las opciones globales lo autorizan; por defecto devuelve propuesta sin commit. convert=true no habilita clases nuevas; se rechaza si no hay opción global. En exchange_pair no se admite convert: la conversión forma parte de la transacción nativa bajo la configuración global del mundo. En lectura/escritura directa y fuente sin fase, convert no cambia la operación. No se permite autorizar una propuesta antigua desde un ticket de consumidor: se conserva una única ventana de revalidación propiedad del controlador. V28 permite fusión estática 1x1→líquido en apply_energy/exchange_source con convert=true y regla compatible; multicelda, dinámicos, solidificación y plasma no se habilitan.

Funciones puras disponibles: propose_phase(state,heat_j) y prepare_conversion(proposal), contratos de phase.lua. Calculan estados/propuestas sin tocar el mundo. No equivalen a una operación nativa ni registran perfiles. El registro de perfiles, constantes y reglas continúa en configuration.lua durante el inicio de mundo; no se permite reconfigurar a mitad de una transacción.

## Resultados y propiedad

ticket.poll() devuelve status y hasta tres valores, sin consumir el resultado. queued: esperando cola. pending: admitido en el buzón; puede estar en fase de conversión. ok: valores según proveedor; para temperatura, celsius, ID de material, {latent_j,direction}; para pares, tabla left/right o top/bottom. transition_required: propuesta, no sustitución; converted: tabla from/to/temperature/latent_j; phase_charged: tabla from/to/conversion_status, carga ya aplicada, no repetir el débito; converted_unconfirmed: sustitución incierta, no repetir automáticamente. unset, unsupported, capacity, numeric, stale_transition, invalid e idle se transmiten tal cual. rejected devuelve motivo de rechazo de la admisión nativa. timeout_unconfirmed indica cancelación tras espera vencida; no garantiza ausencia de mutaciones. world_reset cancela solicitudes todavía en cola; world_reset_unconfirmed indica una operación previamente admitida, sin garantía de reversión. Los tickets terminados siguen siendo resultados históricos; no son identidad persistente de celda.

Cola FIFO de hasta 64 solicitudes en espera más un único trabajo activo; se alterna con contactos recurrentes cuando ambos tienen trabajo. Una admisión como máximo por frame; un contacto regional activo puede retrasar la cola hasta finalizar. Sin acumulación de resultados terminados en el controlador: el consumidor mantiene su ticket; su clausura retiene únicamente el estado y resultado. El controlador invalida solicitudes al reiniciar mundo o detectar retroceso de frame; el controlador antiguo queda inactivo al cambiar de mundo. Los límites de la cola local no incluyen los 32 slots de transporte remoto. No se exponen punteros ni métodos reset/cancel/poll del buzón. Las escrituras por coordenadas afectan a la celda que esté presente cuando se atienda la solicitud, no una instantánea de la que existía al encolar.

## Integración y reutilización

1. Mantener configuration.lua con perfiles y reglas declarados; V28 activa cross_class_conversion y configura perfiles experimentales ice_glass→water y rock_box2d→lava; automatic.reservoirs/melting aplica fuente de fase unilateral tras detectar y releer material caliente vecino. No es una pareja conservativa ni instantánea. La limitación 1x1 estático sigue vigente.
2. Obtener API con api.lua en estado propietario; comprobar disponibilidad.
3. Encolar operación, conservar ticket y consultar su estado en actualizaciones posteriores.
4. Tratar converted_unconfirmed, phase_charged y timeout_unconfirmed de forma explícita; nunca reenviar energía automáticamente.
5. Al iniciar otro mundo, obtener nueva API; las solicitudes antiguas no se transfieren.

La implementación está en scheduler.lua (cola, validación, arbitraje, resultados), api.lua (acceso) e init.lua (ciclo de vida). El proveedor V25 se conserva íntegro: native.S, native.lua y code.lua sin cambios. No se añaden pruebas, sondas ni consumidores de ejemplo ejecutables. Para revertir, restaurar conjuntamente scheduler.lua e init.lua, retirar api.lua y actualizar registros; cerrar Noita antes de actualizar. El registro continúa declarativo al inicio de mundo. Revisión de errores, rendimiento y vida útil en etapa 8. No se habilitan operaciones de sólidos aplazadas.

## Puente inter-VM v1 (2026-11-29)

La documentación de Noita describe GlobalsGetValue/GlobalsSetValue (strings) como comunicación entre contextos y advierte sobre comillas en el guardado. La guía de NoitaMP ilustra transferencia entre LuaComponent e init.lua. Referencias: https://noita.wiki.gg/wiki/Modding:Lua_API (GlobalsSetValue, GlobalsGetValue, SetTimeOut), https://ismoh.github.io/NoitaMP/contributing/CONTRIBUTING/ . No documentan una operación compare-and-swap ni garantizan serialización de productores arbitrariamente concurrentes. Se limita el contrato a callbacks Lua ordinarios serializados, sin yield ni reentrada durante publicación/consumo. No afirmar seguridad multihilo ni funcionamiento en juego antes de la validación del autor.

Desde un script de entidad/hechizo: cargar mods/spellcraft/api/thermodynamics.lua; solicitar una de las siete operaciones asíncronas de la tabla y conservar ticket en el estado consumidor para consultar posteriormente. El cliente devuelve version=1, transport="globals", available() y las siete operaciones; las dos funciones de cálculo puro siguen disponibles solo en el estado propietario, no se transportan. La validación semántica se ejecuta en el propietario. Un ticket remoto aceptado en transporte no significa que el planificador haya admitido el trabajo; rejected devuelve motivo del propietario. No se añaden hechizos ni entidades consumidores hasta contar con sus diseños.

bridge.lua usa prefijo spellcraft_ext003_bridge_v1_, cuatro claves de control (epoch, sequence, ready, heartbeat) y 32 slots fijos. Registro completo epoch|seq|fase|frame|payload; q en cola, p reclamado, d terminal. Identificadores enteros positivos 1..2147483647 sin wrap; agotamiento rechaza. Inicio de mundo incrementa epoch, deshabilita antes de limpiar slots y reinicia secuencia; publica ready al final. Heartbeat válido hasta 120 frames, invalidez del contexto o reinicio deshabilita cliente. Ante retroceso de frame, init.lua invalida puente, scheduler cancela su sesión de trabajos y se crea época nueva. Se intenta invalidar ready al inicializar aunque proveedor no esté disponible. El transporte no es persistencia de operaciones: no se reanuda ni reenvía trabajo guardado, las claves se reutilizan; un fallo de transporte no cancela una operación ya encolada en el planificador. El inicio presupone callback OnWorldInitialized ejecutado para la carga; falta validar ese ciclo en Noita. No se introducen punteros ni hooks.

Cada solicitud tiene operación de lista cerrada, aridad exacta y opciones serializadas; pack/unpack_wire permiten nil, booleanos, números finitos con 17 dígitos, strings hex de hasta 128 bytes y tablas planas con hasta 16 claves string. Máximo 2048 bytes de payload, 10 valores, 340 tokens, sin eval/loadstring, comillas ni delimitadores XML en los datos escritos. Identidad de slot se coteja antes de publicar resultado. El propietario reclama p antes de despachar a la API local; solo conserva tickets de trabajos aceptados, recoge estados terminales y escribe d. Hasta ocho slots examinados y dos admisiones por update; 32 tickets remotos máximo más la cola local existente, sin crecimiento de claves por solicitud. Los slots d no consumidos se recuperan después de 600 frames; q caduca a 600 frames sin admisión, p no se reclama por timeout de transporte para evitar duplicación. El consumidor libera d al leer y cachea su resultado local. expired_queued indica que no fue despachado; dispatch_unconfirmed, result_unconfirmed, result_expired_unconfirmed, world_reset_unconfirmed no garantizan ausencia de mutación; nunca repetir energía automáticamente. El orden remoto es de escaneo circular, no FIFO estricto entre productores; el planificador local conserva su arbitraje. Si se agotan slots, submit devuelve nil y motivo, no sobrescribe trabajo activo.

Reproducción y revisión: leer bridge.lua (codec, cliente, owner.start/update/stop), api.lua (selección de transporte), spellcraft/api/thermodynamics.lua (entrada pública) y tramo EXT-003 de init.lua. Contrastar aridades contra scheduler.api, orden reclamar→encolar→poll→resultado y lifecycle. Revisión estática de Lua y diff, sin ejecución del juego ni prueba automatizada. El proveedor V25 y ejecutable de referencia permanecen intactos (SHA-256 en docs/THERMODYNAMICS.md). Revertir conjuntamente bridge.lua, api.lua, entrada pública e init.lua a estado anterior con juego cerrado, conservar documentación de limitaciones. Queda pendiente verificar serialización real de callbacks, ciclo de guardado/carga y mediciones. Etapa 7 se cierra con alcance API local y transporte remoto implementados; etapa 8 comienza por gestión del ciclo de vida, presupuestos y persistencia de datos térmicos, sin retomar sólidos.

## Etapa 8.1 — Presupuesto en reposo y retiro de sesión

Desde esta revisión, el dueño del puente solo escanea slots cuando cambia la secuencia de publicación o resta trabajo de la cobertura circular iniciada; heartbeat cada 30 frames, validez 120. El retroceso de frame invalida la API anterior y reinicia también las tablas térmicas del proveedor, no solo tickets. Una excepción Lua de actualización retira la sesión sin reintentar. No se conserva calor por píxel al reiniciar sesión; persistencia real pendiente. Ver docs/THERMODYNAMICS_STABILITY.md.

### Suspensión de sesión ante conversión incierta (2026-11-30)

Si el proveedor devuelve converted_unconfirmed, o vence el plazo de una conversión ya admitida (incluido un par explícito con conversión global habilitada y al menos un perfil de fase), el planificador deja de admitir y ejecutar operaciones térmicas durante esa sesión. El ticket activo local conserva converted_unconfirmed o timeout_unconfirmed; los tickets locales que seguían en cola reciben session_suspended, sin haber sido enviados al proveedor. No se vuelve a programar el contacto recurrente. No se llama a reset desde esta ruta ni se intenta revertir materia/energía. La API local devuelve available=false; la rutina existente de actualización del puente deshabilita su transporte, por lo que clientes remotos pueden recibir world_reset_unconfirmed en lugar del resultado local exacto. Los cálculos puros siguen sin mutar el mundo. No se reactiva el controlador suspendido mediante start; un nuevo controlador se crea en el ciclo de inicio/reset de mundo ya existente. Los timeouts de lecturas, fuentes ordinarias, regiones y solicitudes sin conversión conservan su manejo anterior. Una suspensión no repara una estructura física dañada ni garantiza que una cancelación tardía evite mutaciones ya admitidas. No se han habilitado sólidos.

## Catálogo y declaración de materiales V29

El catálogo se resuelve al iniciar el mundo con materiales originales y registrados por otros mods. Los perfiles por clase son aproximaciones experimentales para calor sensible; los destinos de transición no pueden deducirse del nombre ni de la clase. No es necesario editar el motor. Para declarar propiedades propias desde otro mod, registrar su material en Noita de forma normal y, durante inicialización del mod, añadir:

```lua
ModLuaFileAppend(
    "mods/spellcraft/extensions/thermodynamics/material_definitions.lua",
    "mods/mi_mod/thermal_materials.lua")
```

Contenido declarativo de thermal_materials.lua (nombres deben corresponder a materiales ya registrados, valores de ejemplo):

```lua
SpellCraftRegisterThermalMaterial("mi_solido",{
    temperature=20, conductivity=2, heat_capacity=0.003,
    transitions={heating={to="mi_liquido",threshold=900,latent_heat=0.5}}
})
```

Campos: temperature °C, conductivity W/(m K), heat_capacity J/K por celda, reservoir booleano (fuente abierta unilateral), transitions.heating/cooling con to, threshold °C, latent_heat J/celda. Una regla por dirección. Los parámetros omitidos heredan la clase. Definir perfiles de destino cuando sus defaults no sirvan. Configuración local materials permite overrides; phase_transitions sigue admitido. Registro sólo durante inicio de mundo, callback temporal. Material de efectos puramente visuales o ID0 excluido. Catálogo por clase no significa que toda geometría o transición esté implementada: V29 permite 1→1, 1↔2, 2→2 y 3→1 estático 1x1 sujeto a guardas; solidificación, multicelda/dinámicos y plasma nativo pendientes. El calor sensible de un material sin regla se aplica mediante fuente/pareja; apply_energy requiere regla. No se inventan destinos.

### V39 — estado plasmático

El plasma tiene un ID de material propio, distinto de sus estados gaseoso, líquido, sólido y granular. Debe registrarse primero como material líquido simulado de Noita (no efecto visual ni fuego) y declarar `phase="plasma"`, `temperature`, `conductivity`, `heat_capacity` explícitos y, opcionalmente, `reservoir=false`. Su identidad termodinámica es plasma aunque su transporte sea el de CLiquidCell; el motor no adquiere una quinta vtable. Las propiedades de flujo, color y densidad corresponden a la definición del material. Las reglas heating/cooling usan el formato anterior: gas→plasma usa 2→1, plasma→sólido 1→3 cooling (cuerpo 1x1), sólido→plasma 3→1 heating; plasma↔líquido/polvo 1→1. Plasma↔gas u otras rutas admitidas solo si hay regla explícita; no se genera una inversa automáticamente. Los umbrales y latentes los define cada material. El fuego mantiene su condición de reservorio/combustión, no se trata como estado plasmático. No se crea material de ejemplo ni se añade simulación electromagnética.

Los resultados `ok` de temperatura agregan `state.phase`; `converted`, `transition_required`, `transition_revalidated` y `phase_charged` agregan `from_phase` y `to_phase` cuando el catálogo conoce ambas identidades. Las tablas siguen siendo planas y compatibles con el puente v1; las funciones puras también devuelven información de fase. Los campos existentes permanecen. Validación manual pendiente y restricciones nativas V37/V38 vigentes.

## Solidificación V30

Las reglas declarativas cooling desde clase nativa 1 a clase3 pueden solicitar creación de cuerpo de una celda. Agua y lava tienen inversas experimentales de las reglas de fusión anteriores. Lava posee capacidad finita. Se conserva el contrato de apply_energy/exchange_source y pares; una propuesta rechazada no equivale a conversión. Estado converted sólo tras comprobación terminal, converted_unconfirmed suspende la sesión, phase_charged significa calor ya transferido sin conversión. Sin soporte de agrupación multicelda ni garantía de recuperación de fallos internos de fábrica. Validación en Noita pendiente.

V31: `solidification_deferred` significa que una solicitud explícita pendiente clase1→3 venció antes de comenzar mutación; no confirma transformación ni consume energía de esa propuesta. `phase_charged` conserva la carga de un par cuyo reemplazo no se realizó. Los estados inciertos de ejecución conservan su contrato de suspensión. No se programa un reintento forzado.

V32: 3→1 también admite un cuerpo dinámico tipo2 de una sola celda, sin contactos/juntas/conexiones y con fixture compatible. Los pares térmicos pueden cargar latente de fusión y publicar su conversión en modo6; no se duplica el débito. `solid_transition_deferred` sustituye al resultado explícito `solidification_deferred` para ambos sentidos 1→3/3→1 aún no mutados; `phase_charged` conserva la carga de un par rechazado. No implica soporte multicelda, movimiento conservado o validación en juego.

V33: fusión parcial de cuerpos multicelda por la misma regla 3→1 y el mismo estado terminal de conversión. Sólo se admite una celda objetivo en cuerpos de 3..1024 celdas con supervivientes conectados, geometría y propiedad compatibles. Si la retirada separa el cuerpo o queda fuera del contrato, se rechaza sin eliminar supervivientes. No implica soporte general de fragmentación ni comprobación dinámica.

V34: la fusión 3→1 admite hasta cuatro cuerpos supervivientes con >=2 celdas cada uno; reasigna sus celdas mediante fragmentación nativa, no recrea materia ni registros térmicos. Restricciones de V33 de cardinalidad y geometría se mantienen, modo de sustitución nativa excluido para partición múltiple. Si hay un componente unitario se rechaza antes de mutación. La comprobación dinámica queda pendiente.
