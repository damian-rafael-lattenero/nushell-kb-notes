# Version deltas: what changed and what breaks (0.112 → 0.117)

Reference: official blogs (nushell.github.io/blog, in the `official/blog/` corpus).
On this machine: stable `nu` = **0.117.0** (brew formula `nushell`, upgraded 13/11 —
`brew upgrade nu` FAILS with "nu not installed"; the formula name is `nushell`);
`nu-nightly` = 0.116.2-nightly at `~/.local/bin/nu-nightly` (the brain LaunchAgent
runs nu-nightly — separate install, untouched by brew). Per-release verification:
`nu scripts/verify-0117.nu <bin>` (0.117 verified twice on 13/11: official binary in
/tmp, then the installed brew binary — 21/21 both times).

## 0.117.0 (Nov 2026) — [verified 0.117.0] all 21 cases ran live on 13/11

### Additions (all verified)

- **`type` keyword — reusable type aliases**: `type Pt = record<x: int, y: int>`,
  composable (`type Polygon = list<Point>`), valid in params, flags, I/O signatures and
  `let`/`mut`/`const`; `export type` from modules (a bare `use mod` does NOT import
  aliases). Define before use; no self-references. Positional-param trap → typing-law.md.
- **`@structured [args] { decode }`**: an extern keeps its own display when run
  alone; when piped into an internal command, Nu adds `[args]` and decodes.
  **The args list is REQUIRED** — `@structured { ... }` alone is a parse error.
  Verified: `@structured [] { parse --regex "up (?<days>[0-9]+) day" }` +
  `extern "uptime" []` → `uptime | get 0.days` = `1`.
- **`job spawn --auto-kill` (-k)**: job that `exit` may kill without the warning;
  `job list` gains the `auto_kill` column. Verified: the job must still be ALIVE to
  appear in `job list` (keep it blocked on `job recv` while checking) — a finished job
  leaves the list → "Cannot access empty content" when indexing.
- `from/to dotenv` + `open .env | load-env`: applies `$env.ENV_CONVERSIONS`
  automatically (string `PATH` → `list<string>`, live-verified).
- `older-than` / `newer-than`: strict age operators; datetime-vs-datetime too
  (`2024-01-01 older-than 2026-01-01` = true, verified).
- `get ...$paths` spread → one value per path; `match` with rest patterns anywhere
  (`[$f, ..$m, $l]`); `join --anti`; math reducers aggregate table columns
  (`ls | math sum size` → record); `where not a and not b` (bare columns after
  and/or); `record where/each/walk/apply`; `generate completions`; `extern --strict`;
  plugin custom types in signatures; parsing 1.33x faster.
- **`open` parses markdown into structured data** [verified 0.117.0 live 17/11]:
  `open file.md` returns a `table<element: string, content: string,
  content_span: record<...>>`; for raw text use `open --raw` (or `read`).
  Note/README files are no longer plain strings under `open`.

### Breaking changes (all live-verified)

- **`not $a == $b` now means `not ($a == $b)`**: `not "abc" == "abc"` → `false`
  (0.116: type error on string). With booleans both parse trees coincide; the break
  shows with non-bool left sides.
- **`-$x` / `-(expr)` negate**: `let x: int = 5; -$x` → `-5` (0.116: the string `"-$x"`).
- **`alias` of a pipeline is a parse error** `nu::parser::cant_alias_expression`
  ("Only command calls can be aliased").
- **Duplicate record field is a parse error** `nu::parser::column_defined_twice`
  (with precise spans).
- **`type` is a reserved keyword**: `def type []` → `nu::parser::name_is_keyword`
  ("Parser keywords cannot be shadowed, including via module exports and `use *`").
  The external: `^type`.
- **`get -i` (--ignore-errors) removed** → unknown_flag; use `--optional/-o`.
- **`filter` removed** → falls through to EXTERNAL lookup: "Command `filter` not found…
  Did you mean `where`?" (a removed builtin falls through to external, not "not found").
- **`range` removed → `slice`** [verified 0.117.0 live 17/11]: `lines | range 0..90`
  fails with "Command `range` not found… Did you mean `slice`?" — same
  fall-through class as `filter`; use `slice 0..90` or `first N`.
- `ps` rework with new columns + nulls (`compact` before filtering); `group-by --to-table`
  keeps original key types; `$env.config.keybindings/menus = [...]` REPLACES the
  list (use `++=` or `config default`); deprecations ≤0.112 removed;
  `run script.nu args` validates against `main`.
- Jobs/externals: Ctrl+C in the REPL no longer kills background jobs; the exit of `nu -c`/
  a script still terminates jobs (the law is intact); the job-kill-vs-external-spawn
  race is fixed; `job spawn` errors reach the caller's try/catch; stderr fixes in
  `try { ^ext } catch`.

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

## Golden rule for agents

Before using a doubtful command, verify with `rag_query` (corpus = official docs
mirror re-pulled to upstream main on 17/11 — current to the 0.117.0 blog, +154
files: LSP, config_reference, dataframes split, matrices, std-rfc full split,
terminal, numbers/paths/binary/sqlite books) or `nu -c '<comando> --help'`.
