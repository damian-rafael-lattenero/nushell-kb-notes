# Nushell KB — notas curadas (corpus del brain)

Base de conocimiento curada para escribir código Nushell correcto a la primera.
Reference version: **0.117.0** — machine stable upgraded to 0.117.0 on 13/11
(brew formula `nushell`, NOT `nu`; `nu-nightly` at `~/.local/bin` is separate).
Mirror note: it had drifted behind upstream and was re-pulled on 17/11 (+154 files:
LSP, config_reference, dataframes split, matrices, std-rfc full split, terminal,
numbers/paths/binary/sqlite books, blogs 0.114→0.117) and the corpus reindexed.
Examples marked **[verified 0.116.1]** / **[verified 0.117.0]** ran and were confirmed
on this machine.

## Directiva de uso

1. Antes de escribir cualquier código `.nu`, consultar `rag_query` del brain con el tema
   (ej: "nushell job recv timeout", "nushell def flags sintaxis").
2. Preferir SIEMPRE patrones reactivos (jobs + mailboxes + `watch`) sobre busy-wait.
   Un `sleep` ciego largo (`sleep 150; check`) es un error de estilo, no una solución.
3. `job recv --timeout` lanza un ERROR al expirar (no devuelve null): envolver en `try/catch`.
4. Los jobs son **threads**, no procesos: mueren al salir de `nu -c` o de un script.
   Nada que deba sobrevivir al proceso va en `job spawn` → LaunchAgent o pestaña Ghostty.

## Buenas prácticas FP-reactivas obligatorias (desde 05/11/2026)

El código shell aplica los mismos principios que el resto del stack (ver la FP-KB del
brain: `~/Projects/fp-kb/notes`):

- **Pureza**: funciones y pipelines sin efectos ocultos; los efectos (colima, docker,
  red, filesystem) viven en los bordes del script, señalables.
- **Errores como valores**: `complete` para externals (nunca ignorar exit codes),
  `try/catch` para lo recuperable, `error make` para fallas propias. `complete`+
  decisión explícita reemplaza a la suma ciega de exit codes del bash.
- **Tipos precisos**: `def` con firma tipada (`duration`, `int`, `path`), records con
  claves exactas, newtypes donde el dominio lo pide.
- **Cero busy-waiting, cero deadlocks**: mailboxes `job send/recv`; TODO `job recv`
  en un script lleva `--timeout` + try/catch (un recv sin timeout bloquea para siempre
  si el job muere antes de mandar el mensaje).
- **Retries controlados**: loops con contador de intentos acotado o schedule corto con
  condición de salida; jamás `while true` sin salida.
- **Timeout máximo explícito en toda espera**: el script debe poder abortar solo.
- **Concurrencia estructurada**: cada job tiene dueño claro; tareas huérfanas prohibidas.

El "bash del pasado" (sleep + check + hope) se considera deuda técnica, no idiomatismo.

## Archivos

- [reactive-jobs.md](reactive-jobs.md) — jobs, mailboxes, patterns de espera sin sleep
- [job-tty-sigttin.md](job-tty-sigttin.md) — a job's external child keeps the session TTY on stdin: any read/probe = SIGTTIN = frozen "Stopped" leg; redirect `< /dev/null` too [verificado 0.117]
- [watch-streams.md](watch-streams.md) — eventos de archivos, streams vivos, polling periódico correcto
- [functions.md](functions.md) — def, params, flags, closures, módulos, scripts
- [syntax-gotchas.md](syntax-gotchas.md) — casos borde de sintaxis, quoting, tipos
- [data-recipes.md](data-recipes.md) — recetas de listas/records/tables
- [version-diffs.md](version-diffs.md) — qué cambió por versión (0.112 → 0.117)
- [nu-highlight-bat.md](nu-highlight-bat.md) — `nu-highlight` (stdin-only, palette-aware), bat for non-nu languages, `nu -l -c` order trap [verificado 0.117]
- [ghostty-nushell-integration.md](ghostty-nushell-integration.md) — forcing `shell-integration = nushell` appends `--execute 'use ghostty *'` to every custom command [verified 2026-11-17]
- [fp-first-nushell.md](fp-first-nushell.md) — the gap-check order before writing any command/script (builtin → std-rfc → nushell-fp → minimal new code) + the laws that ride every .nu file
- [nu-vs-bash-daily.md](nu-vs-bash-daily.md) — four daily problems solved live on the fleet (commit census, http-get records + get-in, scanl running totals, partition one-pass split) with the composition order named per demo [verified 0.117]
- [launchd-nu-one-shot.md](launchd-nu-one-shot.md) — the scheduled one-shot: plist keys that matter (ProgramArguments via nu, StartCalendarInterval, WorkingDirectory for cwd-relative artifacts, minimal env), the launchctl bootstrap/print/kickstart trio ("not running" is correct), the script's reactive laws [verified 0.117.0 — the corpus doctor's plist drill 21/11]

## Per-release verification

`scripts/verify-0117.nu` — 21 live drills for 0.117.0 (type aliases, `@structured`,
`job --auto-kill`, dotenv, breaking changes). For each new release: download the
official binary into its own /tmp dir, extend/clone the drill script with that
release's cases and run `nu scripts/verify-N.nu <bin>`. Every PASS → note with the
`[verified <version>]` tag.

## Testing the law hooks (verified 13/11)

The PreToolUse law hooks scan EVERYTHING the tool call carries — including
fixture strings inside a test script. A literal banned sequence in a test
(`sleep 11sec`, a signature-less `def`) gets DENIED by the real hook before
the test ever runs. Build banned fixtures by CONCATENATION
(`'sle' + 'ep 11' + 'sec'`) so the test file itself never contains the
literal. Same law caught the paren-prosa recurrence: prose in parens inside
test `print $"..."` strings runs as a command — keep prose out of parens in
fixtures too.

## Mantenimiento

Actualizar mirror + reindexar: `nu scripts/update-kb.nu` (o `--skip-index`).
Caso nuevo verificado → agregar a la nota correspondiente con etiqueta `[verificado <versión>]` y reindexar.

