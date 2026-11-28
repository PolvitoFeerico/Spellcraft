# Hestiagores — contrato público v4

EXT-001 · SpellCraft · Noita

## Propósito y alcance

Hestiagores (ACTION_TYPE_HESTIAGORES = 8) modifica la manifestación de un hechizo: no sustituye su identidad, sus costes, daño, usos o efectos intrínsecos. La API reemplaza rutas de emisión XML o encapsula una acción en un portador de activación diferida durante el lanzamiento, no redefine el motor físico ni interpreta las intenciones de un hechizo. El autor de cada adaptador debe comprobar que la transformación respeta ese contrato. La extensión nativa está validada para la compilación Windows x86 documentada en ENGINE_EXTENSIONS.md; no habilita por sí sola categorías adicionales arbitrarias.

## Contextos y orden de carga

- En la inicialización del mod se configura la instancia de auto_generator.lua en generation_rules.lua. OnModPostInit genera el manifiesto virtual; no genera XML durante un lanzamiento.
- En el contexto de gun_actions.lua, cargar una sola vez con dofile_once("mods/spellcraft/api/hestiagores.lua"); Hestiagores.version == 4. Registrar modalidades, adaptadores y cartas antes del consumo del manifiesto. Usar identificadores propios, con prefijo de espacio de nombres.
- install_gun.lua consume el manifiesto después de cargar el catálogo y aplica los hooks del arma. No instalar hooks duplicados ni sobrescribirlos desde una modalidad.
- Para un mod externo: declarar dependencia y ordenar SpellCraft antes del mod consumidor, cargar la API mediante dofile_once dentro del contexto de armas y registrar las cartas mediante un append de gun_actions.lua. La interacción real de carga con terceros requiere ensayos; la API no expone todavía un hook público para registrar reglas automáticas desde otro contexto de inicialización. Un tercero puede proporcionar variantes XML propias y registrar adaptadores específicos. El manifiesto independiente se puede consumir explícitamente cuando el catálogo y sus modalidades ya estén cargados.

## Referencia de funciones

Las funciones de registro devuelven true o nil, motivo; no sobrescriben registros duplicados. Los IDs deben comenzar con carácter alfanumérico o guion bajo y contener únicamente letras, números, _, . o -. Los valores numéricos deben ser finitos.

| Función | Contrato |
| --- | --- |
| register_mode(id, priority) | Registra una modalidad XML única con prioridad numérica. |
| register_deferred_mode(id, priority, carrier, accepts?) | Registra una modalidad de activación diferida con un portador XML y un predicado opcional. |
| register_adapter(mode, action_id, variants, accepts?) | Asocia rutas XML originales a variantes específicas. El predicado opcional recibe una copia de propiedades y debe devolver true explícito. |
| register_auto_adapter(mode, action_id, variants) | Registra una variante automática sin predicado. |
| register_auto_manifest(manifest, catalog) | Registra cobertura completa de las rutas declaradas de cartas PROJECTILE; devuelve registered y rejected (intentos de registro, no cobertura universal). |
| adapter_source(mode, action_id) | specific, automatic, deferred o none; nil y motivo para modo desconocido. |
| declare_card(def, mode) | Añade una carta Hestiagores que solicita la modalidad y dibuja la siguiente acción. |
| declare_compatibility(mode, action_id, status, reason) | Declara compatible, partial o incompatible con motivo no vacío. |
| compatibility(mode, action_id) | Devuelve copia del estado semántico y técnico de la pareja. |
| diagnostics() | Copia de los errores de predicados registrados por pareja. |
| install_gun() | Instala los hooks una vez; reservado al integrador. |

Las variantes deben usar rutas bajo data/ o mods/, terminar en .xml, no contener .. y tener un Base directo al XML original. El reconocedor de registro espera Entity seguido de Base con file entre comillas dobles. No es un validador XML general ni certifica el efecto físico. Un adaptador específico puede mapear solo parte de las emisiones; las demás se emiten sin reemplazo. El predicado de aceptación recibe id, type, mana, state (copia de valores escalares), permanent y uses_remaining. No debe mutar el estado del arma ni producir efectos secundarios.

declare_card requiere id, name, description, sprite, spawn_level, spawn_probability y price; mana es opcional, max_uses opcional debe ser entero positivo. No proporcionar action propia; type debe omitirse o ser ACTION_TYPE_HESTIAGORES. El catálogo usa las reglas de Noita para aparición y consumo.

## Ejemplo ilustrativo, no incluido en el juego

```lua
dofile_once("mods/spellcraft/api/hestiagores.lua")
local api = Hestiagores
assert(api.version >= 3)
assert(api.register_mode("mymod.suspend", 10))
assert(api.register_adapter("mymod.suspend", "LIGHT_BULLET", {
    ["data/entities/projectiles/deck/light_bullet.xml"] =
        "mods/mymod/projectiles/suspend_spark.xml"
}))
assert(api.declare_card({
    id="MYMOD_SUSPEND", name="Suspensión", description="Modalidad de ejemplo",
    sprite="mods/mymod/ui/suspend.png",
    spawn_level="0", spawn_probability="0", price=0, mana=0
}, "mymod.suspend"))
```

El recurso de ejemplo, que el autor debe crear y probar, heredaría del original:

```xml
<Entity>
    <Base file="data/entities/projectiles/deck/light_bullet.xml">
        <VelocityComponent gravity_y="0" />
        <ProjectileComponent speed_min="0" speed_max="0" die_on_low_velocity="0" />
    </Base>
</Entity>
```

No declarar compatibilidad semántica hasta comprobar el comportamiento. Este ejemplo no crea recursos reales ni añade cartas en SpellCraft.

## Selección y compatibilidad

La prioridad mayor prevalece; en empate se usa el ID lexicográficamente menor. Dentro de una modalidad, el adaptador específico precede al automático; el rechazo de su predicado no reintenta el automático de esa modalidad. Se puede elegir otra modalidad aceptada de prioridad inferior. Sin candidato se conserva el lanzamiento original. La selección se consume al llegar a una acción de proyectil, estática o material; no se aplica a todo el resto de la varita. La reflexión y las emisiones anidadas tienen ámbitos separados. La API no garantiza que todos los tipos de emisión de otros mods estén interceptados.

- compatible: requiere adaptador registrado o modalidad diferida aplicable a la carta del catálogo.
- partial: requiere adaptador específico y permite emisiones originales no mapeadas.
- incompatible: veto explícito de la modalidad.
- unknown: no hay declaración; puede existir adaptación técnica.

compatibility devuelve status, reason, source, automatic_status, conditional y can_attempt. Los estados automáticos incluyen registered, declared_incompatible, not_ordinary_projectile, no_declared_paths, invalid_declared_path, missing_variant, invalid_variant y not_evaluated y deferred_mode. La ausencia de una variante no acredita incompatibilidad semántica. can_attempt no garantiza que un predicado acepte ni que el motor produzca el resultado esperado.

## Generación automática (integración en inicialización)

La instancia del generador admite register_rule(id, overrides, options), build_variant(id, path) y generate(). El ID debe coincidir con la modalidad que se registra en el contexto del arma. Campos numéricos permitidos actualmente: VelocityComponent.gravity_y; ProjectileComponent.speed_min, speed_max, die_on_low_velocity (0/1). options.accepts(path) permite restringir rutas; options.reuse mapea variantes previamente revisadas. La generación mantiene filtros estructurales comunes conservadores sobre herencia, componentes de movimiento complejo, entidades hijas y XML ambiguo. Un predicado no puede ampliar esos filtros. Una variante reutilizada puede exceptuar el filtro estructural, bajo responsabilidad del autor.

El manifiesto tiene forma [ruta XML original] = { [ID completo de modalidad] = ruta XML variante }. Cada pareja se genera independientemente. El resumen contiene generated, skipped, reused y paths[original][mode], con READY, REUSED o motivo de rechazo. Son conteos de rutas, no de cartas. La generación estática solo descubre rutas literales de related_projectiles en gun_actions.lua y appends accesibles; el consumidor exige cobertura completa de las rutas declaradas. No hay reglas registradas en la instalación actual hasta que se añada contenido de producción.

## Pruebas y límites

Desde la raíz del repositorio:

```sh
texlua tests/auto_adapter_mock.lua spellcraft
texlua tests/random_wand_mock.lua spellcraft
texlua tests/vanilla_gun_integration.lua spellcraft /ruta/a/scripts/gun
```

La última prueba requiere gun.lua, gun_actions.lua, gun_enums.lua y tres *_generated.lua originales del usuario, no distribuidos en este repositorio. Simula las llamadas nativas. Los fixtures históricos se montan solo en pruebas, fuera de spellcraft/. No copiar fixtures a la instalación. La validación física es obligatoria para nuevas modalidades y adaptadores. No se garantiza compatibilidad universal con mods o hechizos. Para el historial de validación, consultar ENGINE_EXTENSIONS.md.

## Modalidades diferidas (v4)

Una modalidad diferida se registra mediante register_deferred_mode(id, priority, carrier, accepts). El portador debe existir en una ruta XML válida y contener Entity y ProjectileComponent; esta comprobación textual mínima no certifica su semántica. No se registran adaptadores XML ni reglas de generación para el mismo modo. Las cartas PROJECTILE del catálogo son candidatas por defecto, sujetas a predicado y veto explícito; elegibilidad no equivale a compatibilidad física. STATIC_PROJECTILE y MATERIAL no son candidatos a esta modalidad. El mismo declare_card registra su carta. El árbitro compara modalidades diferidas y XML con la regla de prioridad existente y deduplica solicitudes del mismo modo. El objetivo ya extraído se ejecuta una vez mediante el play_action original dentro de BeginProjectile/BeginTriggerDeath y su configuración de disparo hija, sin volver a consumir maná o usos. Se copia el estado actual del lanzamiento y se restaura el contexto exterior. Los disparos anidados mantienen ámbitos separados. El portador implementa su propia colocación, contacto y cancelación; la API no los garantiza. El efecto real de modificadores que también afectan al portador y los tiempos de disparo requieren validación física. Pluma angelical usa spellcraft.angelic_feather con prioridad provisional 30, coste de maná provisional; aparición natural declarada en niveles 1–5, sin entrega inicial (pendiente comprobar selección nativa). Las modalidades históricas de prueba no se reintroducen en producción. La API XML v3 conserva sus funciones y reglas; versión 4 añade la modalidad diferida.
