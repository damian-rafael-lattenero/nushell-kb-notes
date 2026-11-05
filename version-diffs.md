# Versiones: qué cambió y qué rompe (0.112 → 0.116)

Referencia: blogs oficiales (nushell.github.io/blog, en el corpus `official/blog/`).
En esta máquina: estable `nu` = 0.116.1; `nu-nightly` = 0.116.2-nightly (LaunchAgent
del brain corre con nu-nightly).

## 0.116.0 / 0.116.1 (sep/oct 2026)

- Familia **`tui`** (nu-tui): `tui label/menu/textbox/table/select/button/progress/log/
  tree/search/preview/split/box/tab/bind/run/debug` — TUIs desde pipelines; `tui run`
  corre el event loop en alternate screen y devuelve record `{action, focused, selected,
  page, values, rows, live}`; hooks (`--on-select`, `tui bind`) reciben el state record.
- **Debugging con DAP**: `nu --dap` (VS Code, Zed, Neovim): breakpoints condicionales,
  step, watch, e incluso step-back por timeline grabada.
- **Rework de custom completions** (BREAKING): completers con inputs nombrados
  `token/place/buffer`; external completers ven alias expandidos en `$place.command`.
- `lines --skip-empty` sobre streams; streams ilimitados (`tail -f`) vivos en pipeline;
  errores de streams surfaced en length/columns/is-empty; `each while` no traga errores.
- par-each encadenado ya no se deadlockea (pools por etapa).
- Parseo ~1.4-1.5x más rápido; `hash sha512`; `mkdir --fail-if-exists`;
  `update cells --recursive`; polars date-ranges.

## 0.115.x (ago 2026)

- Rework grande de **YAML** (from/to yaml).
- Variable REPL **`$ans`** (última respuesta).
- Edición estilo Helix en el REPL.

## 0.114.x (jul 2026)

- Comando **`run`** nuevo; parseo POSIX-style de `--` en externals.
- Type checking más estricto (puede romper código laxo de versiones previas).

## 0.113.x (may 2026)

- **`idx`**: índice in-memory (init/status/find/search/watch/drop/dirs/files);
  `idx watch` streamea eventos de cambio.
- **`peek`**: inspeccionar un stream sin consumirlo.

## 0.112.x (abr 2026) — renames del sistema de jobs

- `job tag` → **`job describe`**; `--tag` de `job spawn` → **`--description`**;
  columna `tag` → `description` en `job list`.
- (0.112.1 fix release)

## Semántica estable desde 0.103 (mar 2025)

- `job spawn/list/kill` + (Unix) Ctrl+Z → frozen jobs. `job send/recv/flush` con
  mailboxes por tag. Jobs = threads; mueren al salir del proceso; sin `job wait`
  (issue #15198), sin `job dispatch` (#15201, planificado).

## Regla de oro para agents

Antes de usar un comando dudoso, verificar con `rag_query` (corpus = docs 0.116.0
generados oficialmente) o `nu -c '<comando> --help'`. Los docs del corpus llevan
`version: 0.116.0` en el frontmatter.
