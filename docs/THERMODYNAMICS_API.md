# EXT-003 — API termodinámica propia v1

Estado: primera interfaz pública de la etapa 7. Implementación Lua sobre proveedor nativo V25, sin nuevo hook ni modificación de su bloque de 0x5000 bytes. Revisión estática del código; ejecución en Noita pendiente. No presupone acceso compartido entre diferentes estados Lua del juego.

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

El acceso devuelve nil y motivo cuando no está disponible. La tabla publicada SpellCraftThermodynamics existe solo después de instalar y configurar correctamente el proveedor; version=1, available() indica que el controlador sigue activo. No utilizar dofile(native.lua).attach() para acceder paralelamente al buzón: el planificador es su único propietario. Los scripts ejecutados en estados Lua independientes todavía requieren un puente de comunicación específico; no se afirma que la API sea accesible directamente desde todos los proyectiles o entidades. El puente inter-VM queda como alcance pendiente de la etapa 7.

## Operaciones

Las coordenadas son enteros mundiales de 32 bits. Los nombres de material se resuelven por proveedor y las operaciones físicas que necesitan perfil usan únicamente perfiles configurados al inicio. Unidades: °C, J por celda, J/K por celda, W/K y segundos. Las siguientes funciones son asíncronas y devuelven ticket o nil,motivo:

| Función | Argumentos | Contrato |
| --- | --- | --- |
| get_temperature | x,y,options | Lectura en visita nativa. |
| set_temperature | x,y,celsius,options | Fija temperatura de celda presente en la visita; no representa energía conservada ni preservación de meseta. |
| clear_temperature | x,y,options | Elimina override de celda; no borra materia. |
| apply_energy | x,y,material,heat_j,options | Energía firmada no nula; requiere perfil con regla de fase. |
| retry_charged_phase | x,y,material,options | Q=0; propuesta solo si fase de líquido/gas completamente cargada. |
| exchange_source | x,y,material,target,G,seconds,options | Contacto con reservorio fijo; usa C registrada en perfil y ruta de fase cuando corresponda. |
| exchange_pair | x,y,axis,material_a,material_b,area,distance,seconds,options | Conducción entre dos celdas filtradas; axis horizontal/vertical; no atraviesa chunks. G calculada con conductividades configuradas. |

options puede omitirse. timeout_frames es entero 1..3600 (por defecto 30) desde la admisión al buzón, no desde la cola. convert=true solicita, para apply_energy/retry_charged_phase/exchange_source de fase, que el controlador prepare y ejecute la conversión si las opciones globales lo autorizan; por defecto devuelve propuesta sin commit. convert=true no habilita clases nuevas; se rechaza si no hay opción global. En exchange_pair no se admite convert: la conversión forma parte de la transacción nativa bajo la configuración global del mundo. En lectura/escritura directa y fuente sin fase, convert no cambia la operación. No se permite autorizar una propuesta antigua desde un ticket de consumidor: se conserva una única ventana de revalidación propiedad del controlador. Fusión/solidificación y plasma no se habilitan.

Funciones puras disponibles: propose_phase(state,heat_j) y prepare_conversion(proposal), contratos de phase.lua. Calculan estados/propuestas sin tocar el mundo. No equivalen a una operación nativa ni registran perfiles. El registro de perfiles, constantes y reglas continúa en configuration.lua durante el inicio de mundo; no se permite reconfigurar a mitad de una transacción.

## Resultados y propiedad

ticket.poll() devuelve status y hasta tres valores, sin consumir el resultado. queued: esperando cola. pending: admitido en el buzón; puede estar en fase de conversión. ok: valores según proveedor; para temperatura, celsius, ID de material, {latent_j,direction}; para pares, tabla left/right o top/bottom. transition_required: propuesta, no sustitución; converted: tabla from/to/temperature/latent_j; phase_charged: tabla from/to/conversion_status, carga ya aplicada, no repetir el débito; converted_unconfirmed: sustitución incierta, no repetir automáticamente. unset, unsupported, capacity, numeric, stale_transition, invalid e idle se transmiten tal cual. rejected devuelve motivo de rechazo de la admisión nativa. timeout_unconfirmed indica cancelación tras espera vencida; no garantiza ausencia de mutaciones. world_reset cancela solicitudes todavía en cola; world_reset_unconfirmed indica una operación previamente admitida, sin garantía de reversión. Los tickets terminados siguen siendo resultados históricos; no son identidad persistente de celda.

Cola FIFO de hasta 64 solicitudes en espera más un único trabajo activo; se alterna con contactos recurrentes cuando ambos tienen trabajo. Una admisión como máximo por frame; un contacto regional activo puede retrasar la cola hasta finalizar. Sin acumulación de resultados terminados en el controlador: el consumidor mantiene su ticket; su clausura retiene únicamente el estado y resultado. El controlador invalida solicitudes al reiniciar mundo o detectar retroceso de frame; el controlador antiguo queda inactivo al cambiar de mundo. No se exponen punteros ni métodos reset/cancel/poll del buzón. Las escrituras por coordenadas afectan a la celda que esté presente cuando se atienda la solicitud, no una instantánea de la que existía al encolar.

## Integración y reutilización

1. Mantener configuration.lua con perfiles y reglas declarados; por defecto está vacío.
2. Obtener API con api.lua en estado propietario; comprobar disponibilidad.
3. Encolar operación, conservar ticket y consultar su estado en actualizaciones posteriores.
4. Tratar converted_unconfirmed, phase_charged y timeout_unconfirmed de forma explícita; nunca reenviar energía automáticamente.
5. Al iniciar otro mundo, obtener nueva API; las solicitudes antiguas no se transfieren.

La implementación está en scheduler.lua (cola, validación, arbitraje, resultados), api.lua (acceso) e init.lua (ciclo de vida). El proveedor V25 se conserva íntegro: native.S, native.lua y code.lua sin cambios. No se añaden pruebas, sondas ni consumidores de ejemplo ejecutables. Para revertir, restaurar conjuntamente scheduler.lua e init.lua, retirar api.lua y actualizar registros; cerrar Noita antes de actualizar. Pendiente: puente inter-VM con contratos verificados, API de registro/consumidores y revisión de errores/vida útil para la etapa 8. No se habilitan operaciones de sólidos aplazadas.
