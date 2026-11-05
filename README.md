# Nushell KB — notas curadas (corpus del brain)

Base de conocimiento curada para escribir código Nushell correcto a la primera.
Versión de referencia: **0.116.x** (estable 0.116.1, nightly 0.116.2-nightly). Los ejemplos
marcados **[verificado 0.116.1]** se ejecutaron y confirmaron en esta máquina.

## Directiva de uso

1. Antes de escribir cualquier código `.nu`, consultar `rag_query` del brain con el tema
   (ej: "nushell job recv timeout", "nushell def flags sintaxis").
2. Preferir SIEMPRE patrones reactivos (jobs + mailboxes + `watch`) sobre busy-wait.
   Un `sleep` ciego largo (`sleep 150; check`) es un error de estilo, no una solución.
3. `job recv --timeout` lanza un ERROR al expirar (no devuelve null): envolver en `try/catch`.
4. Los jobs son **threads**, no procesos: mueren al salir de `nu -c` o de un script.
   Nada que deba sobrevivir al proceso va en `job spawn` → LaunchAgent o pestaña Ghostty.

## Archivos

- [reactive-jobs.md](reactive-jobs.md) — jobs, mailboxes, patterns de espera sin sleep
- [watch-streams.md](watch-streams.md) — eventos de archivos, streams vivos, polling periódico correcto
- [functions.md](functions.md) — def, params, flags, closures, módulos, scripts
- [syntax-gotchas.md](syntax-gotchas.md) — casos borde de sintaxis, quoting, tipos
- [data-recipes.md](data-recipes.md) — recetas de listas/records/tables
- [version-diffs.md](version-diffs.md) — qué cambió por versión (0.112 → 0.116)

## Mantenimiento

Actualizar mirror + reindexar: `nu scripts/update-kb.nu` (o `--skip-index`).
Caso nuevo verificado → agregar a la nota correspondiente con etiqueta `[verificado <versión>]` y reindexar.

