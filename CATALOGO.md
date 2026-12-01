# Catálogo de SpellCraft

Guía de los hechizos y perks propios del mod. Las fichas se actualizarán a medida que se incorporen nuevos contenidos.

## Hechizos

### Pluma angelical (Angelic Feather)

![Icono de Pluma angelical](spellcraft/extensions/hestiagores/angelic_feather/icon.png)

Coloca una pluma que libera un hechizo al entrar en contacto con una criatura.

| Propiedad | Valor |
| --- | --- |
| Categoría | Hestiagores |
| Coste de maná | 0 |
| Usos | Ilimitados |
| Precio base | 140 |
| Activación | Contacto con una criatura en movimiento |
| Duración de la pluma | Indefinida, hasta activarse o ser reemplazada |
| Límite | 3 plumas por lanzador |
| Bonificación de movimiento | +40 % durante 5 segundos |
| Acumulación de velocidad | No; renueva la duración |
| Obtención | Generación natural, niveles 1–5 |

**Cómo usarla:** coloca Pluma angelical antes de un hechizo de proyectil compatible en una varita sin mezcla. Apunta al lugar donde quieras colocarla y dispara. Cuando tú o una criatura compatible paséis por encima, liberará el hechizo en la dirección del movimiento de quien la active.

**Ten en cuenta:** puedes utilizarla para preparar trampas o aumentar tu velocidad. Los enemigos también pueden activarla y beneficiarse de la velocidad si su movimiento es compatible. Al colocar una cuarta pluma, desaparece la más antigua sin liberar su hechizo. El proyectil conserva sus propios efectos y consume su maná habitual.

## Perks

### Apoteosis (Apotheosis)

![Icono de Apoteosis](spellcraft/perks/apotheosis/perk_ui.png)

*una transformación sacra que otorga un momento de seguridad. rézale a tu dios*

| Propiedad | Valor |
| --- | --- |
| Tipo | Perk de activación automática |
| Requisito | 30 % de salud o menos |
| Duración activa | 20 segundos |
| Reutilización | 60 segundos después de finalizar el efecto |
| Acumulable | No |
| Obtención | Catálogo natural de perks |

**Efectos durante Apoteosis:**

- Inmunidad al daño; no permite atravesar paredes ni terreno.
- −70 % de consumo de maná.
- −66,67 % de tiempo de lanzamiento y recarga de varitas.
- Reinicio de los tiempos de espera de las varitas al activarse.
- +10 % de daño sagrado y curaciones de hechizos compatibles.
- Transformación etérea con alas animadas, halo y partículas luminosas.

**Cómo usarlo:** recoge el perk. Se activará automáticamente al alcanzar el umbral de salud. Aprovecha los 20 segundos para combatir, curarte o escapar. Después de la transformación deberás sobrevivir 60 segundos antes de que vuelva a estar disponible. Si sigues por debajo del umbral, podrá activarse nuevamente.

**Ten en cuenta:** no revive al jugador ni evita necesariamente un golpe letal anterior a la activación. La bonificación de curación no afecta a la regeneración por estados ni a las curaciones directas por scripts; los proyectiles lanzados durante el efecto conservan su bonificación.

### Arcángel (Archangel)

![Icono de Arcángel](spellcraft/perks/archangel/perk_ui.png)

Perk pasivo no acumulable: el primer impacto de daño sagrado efectivo atribuido al jugador carga un aura dorada; el siguiente consume la carga y cura el 16 % del daño sagrado efectivo de ese impacto, hasta la vida máxima. Sin reutilización ni expiración. No revive. No altera la carga un daño ajeno, no sagrado o completamente bloqueado.

**Obtención:** catálogo natural de perks, cuando EXT-002 se instala correctamente en la compilación compatible. Sin entrega inicial. Implementación experimental, con funcionamiento general confirmado por el autor jugando en Noita el 2026-11-28.

---

*Estado de desarrollo: Pluma angelical, Apoteosis y Arcángel están registrados en sus catálogos naturales (Arcángel condicionado al proveedor nativo). La aparición aleatoria efectiva no se ha documentado por separado; los valores de balance de Pluma angelical son provisionales.*

## Materiales — Azerita (prototipo, revisión 010)

Cinco formas registradas: Azerita sólida, líquida, gaseosa, plasmática y Pólvora de Azerita. Identidad común; texturas azules y doradas originales, luminiscencia, dureza elevada del sólido, flujos diferenciados y conductividad plasmática. Parámetros nativos provisionales: colisiones del cristal, polvo móvil no compactable a Box2D y plasma con mayor viscosidad y cohesión. Disponibles en el modo creativo nativo cuando esté habilitado; sin distribución natural aún. La pólvora cargada reacciona con fuego mediante deflagración primordial nativa y deja polvo agotado; saturación incrementa el efecto. El polvo agotado no reacciona. Con EXT-003 disponible, seis reglas térmicas experimentales declaradas, incluido retorno plasmático; fragmentación granular nativa modo 4 activada para componentes secundarios separados; sin garantía de conservación íntegra en rotura ordinaria. Sublimación seleccionable por presión de referencia al iniciar mundo; presión local no simulada; ionización no térmica reservada para el acoplamiento energético. Integración térmica con EXT-003 mediante perfiles específicos de las cinco formas. Variantes internas de carga agotada y saturada conservan su identidad en las conversiones; API de reservas gestionadas disponible para futuros consumidores. Interacción biológica de prototipo mediante eventos de ingestión/inhalación y API de contacto de reservas gestionadas: potenciación física, regeneración, corrupción irreversible y dependencia vital. Sin débito exacto de píxeles libres ni contacto cutáneo universal. Modificador Canalización primordial: reserva de varita procedente de recipiente de Azerita, sustitución de maná y potencia de proyectil mediante débito energético, o uso de reserva biológica existente. Ionización arcana disponible sólo para lotes gestionados mediante API. Revisión integral estática realizada; validación manual pendiente del autor. Ver docs/AZERITE.md.
