# EXT-003 — Termodinámica nativa

Estado: etapa 1, identificación y reconocimiento estático completados el 2026-11-28. EXT-003 es identificador provisional; todavía no hay implementación de termodinámica.

## Alcance y decisiones

El autor aprueba extender directamente Falling Everything mediante ingeniería inversa y código nativo. Todo queda integrado en la carpeta instalable `spellcraft/` y en main. No se crea otro mod. Aprovechar la infraestructura nativa existente cuando sea compatible; evitar una segunda infraestructura innecesaria. No introducir sondas, tests ni diagnósticos no solicitados, conforme a AGENTS.md. No modificar ni redistribuir el ejecutable original. Los mecanismos de inyección y la representación térmica se decidirán a partir de las estructuras reconstruidas; no se adopta todavía una ABI, DLL, offset de hook o dependencia.

## Plan aprobado

1. Identificar y analizar el ejecutable, arquitectura y anclajes internos.
2. Reconstruir estructuras de píxeles/celdas y materiales, ciclo de vida y acceso.
3. Identificar e interceptar el ciclo de simulación física, con límites de concurrencia y ABI verificados.
4. Implementar almacenamiento de temperatura por píxel, preservando identidad/movimiento y vida de la celda.
5. Implementar transferencia térmica.
6. Implementar transiciones de estado numéricas.
7. Exponer las propiedades nuevas mediante API propia.
8. Comprobar rendimiento, estabilidad y persistencia, con pruebas manuales del autor según AGENTS.md.

La azerita de cuatro estados es el primer consumidor previsto. No se fijan temperaturas, constantes ni parámetros de balance antes de recibir su ficha.

## Compilación de referencia

Se recuperó noita.exe previamente aportado por el autor; análisis estático de sus bytes mediante sha256sum, file, objdump -h/-p/-d (Intel) y búsqueda de cadenas y referencias absolutas de 32 bits. No se ejecutó ni alteró el archivo.

- SHA-256: 808D2A0AB51EA0B46E9AD2AEB3327A4B0CE3FEAE04F32BA26326BF585B5779BD (coincide con ENGINE_EXTENSIONS.md, EXT-001/002).
- Versión histórica registrada: 9dbd52ced019a643169a2db02f46c77f8766c6e5; rama master. No se volvieron a leer estos dos archivos de la instalación local.
- Tamaño: 15.460.864 bytes. PE32, Intel i386, GUI Windows, base preferida 0x00400000. Marca temporal PE: 2025-01-25 13:59:24 UTC (no equivale necesariamente a fecha de lanzamiento).
- Secciones: .text, .rdata, .data, .detourd, .detourc, .tls, .rsrc, .reloc. .text VA 0x00401000, tamaño 0xB05E1E; .rdata VA 0x00F07000, tamaño 0x24AC12. No se presupone dirección real de carga.
- Importaciones DLL: KERNEL32, USER32, lua51, SDL2, SHELL32, COMDLG32, ole32, MSVCP120, MSVCR120, WS2_32, fmod, fmodstudio, steam_api, WININET, SHLWAPI y WINMM.

## Evidencia estática

Los nombres RTTI y las cadenas del ejecutable muestran `GridWorld`, `GridWorldThreaded`, `IGridWorld`, `CellData` y referencias a rutas originales grid/cells/cellfactory.cpp, grid/cells/csolidcell.cpp, grid/gridworld.cpp y grid/gridworld_threaded.cpp. Son anclajes, no una reconstrucción de clases.

Las direcciones siguientes son VA preferidas del binario exacto, no puntos de hook aprobados. Los desplazamientos son observados respecto de ESI en la rutina de lectura; falta demostrar su identidad y layout completo antes de tratarlos como offsets de CellData.

| Propiedad | VA de cadena | Instrucción verificada que referencia la cadena | Evidencia |
|---|---|---|---|
| cold_freezes_to_material | 0x01013170 | 0x006FCA7B (push) | LEA [esi+0x114] en 0x006FCA6C y 0x006FCB21 (ECX en la segunda). |
| warmth_melts_to_material | 0x0101318C | 0x006FCB5B (push) | LEA [esi+0x12C] en 0x006FCB4C y 0x006FCC01 (ECX en la segunda). |
| autoignition_temperature | 0x01012EA8 | 0x006FB292 (push) | LEA [esi+0x94] en 0x006FB283 y escritura DWORD en 0x006FB33A. |
| temperature_of_fire | 0x01012EC4 | 0x006FB360 (push) | LEA [esi+0x9C] en 0x006FB351 y escritura DWORD en 0x006FB408. |

Los dos últimos campos se leen en una ruta de propiedades de 32 bits; falta identificar el tipo exacto, unidades, valores efectivos y consumidores. Los dos primeros campos identifican rutas de carga de propiedades de conversión, no temperaturas de fusión. La cadena `temperature_reaction_temp` en 0x010157BC tiene 16 candidatos a referencia absoluta en .text; aún no se desensamblaron ni se atribuyeron. También existen `reaction_freeze_chance` y `reaction_unfreeze_chance`.

En 0x0072A110 se encuentra una rutina que hace referencia en 0x0072A11C a la cadena «Error ERROR ERROR! ReleaseCell hasn't been implemented for GridWorldThreaded». No se la utilizará como punto de liberación de celdas: su cuerpo observado no demuestra una implementación de esa operación. La presencia de GridWorldThreaded obliga a estudiar quién posee las celdas y cuándo se permite mutarlas.

## Límites y próximo paso

No se ha reconstruido el layout de celdas, su tamaño, el ciclo de vida ni la simulación de temperatura. No se ha demostrado un campo térmico persistente por píxel, un punto de fusión numérico, un API de conversión nativa apto para concurrencia ni compatibilidad con el guardado. Tampoco se ha inspeccionado el proceso del juego en ejecución. No se agregaron parches, hooks, DLLs, scripts ni cambios a init.lua.

Etapa 2: localizar el inicio y llamadores de la rutina que contiene las cuatro lecturas, confirmar identidad de su objeto, tipos de campos y lectores de simulación; reconstruir RTTI/vtables de GridWorld y GridWorldThreaded, localizar representación de celdas, asignación, intercambio, movimiento y destrucción. Distinguir rutas de grid y Box2D. Solo tras identificar el ciclo de vida decidir entre almacenamiento nativo ampliado o almacenamiento lateral nativo por celda/chunk. Documentar evidencia reproducible, no offsets supuestos. No implementar cambios de estado hasta disponer de una vía de mutación compatible con el ciclo de simulación.
