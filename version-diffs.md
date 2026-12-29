# Version deltas: what changed and what breaks (0.112 → 0.118)

Reference: official blogs (nushell.github.io/blog, in the `official/blog/` corpus)
and official 0.118 book / lang-guide / command docs in `official/`.
On this machine (as of 2026-12-29): stable `nu` = **0.118.0** (brew formula
`nushell`, upgraded 29/12 — `brew upgrade nu` FAILS with "nu not installed"; the
formula name is `nushell`, and `brew update` is needed first in API mode when the
Homebrew API cache is stale). `nu-nightly` at `~/.local/bin/nu-nightly` ALSO points
to **0.118.0** (official GitHub tarball release at `~/.local/opt/nu-0.118.0/nu`;
the legacy name is kept as the non-brew interpreter path pinned by `fleet`,
`fleet tab` and LaunchAgents). Per-release verification for 0.118:
`nu scripts/verify-0118.nu <bin>` (64 live cases, self-contained temp fixtures,
exit 1 on any failure — 64/64 on BOTH 0.118.0 binaries on 2026-12-29). Historical
0.117 drill script `scripts/verify-0117.nu` kept for reference.

Full guides:
- [nu-0118-new-features.md](nu-0118-new-features.md) — daily recipes for new features
- [nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md) — every breaking
  change with before/after, security CVEs, upgrade/rollback receipts

## 0.118.0 (Dec 2026) — [verified 0.118.0] 64/64 live cases passed on 29/12 on both binaries

Release post: `blog/2026-12-19-nushell_v0_118_0.md` (published 2026-12-19).

### Additions (verified)
- **Destructuring patterns** in `let`, `mut`, `const`, `for`, closure params and
  assignment: `{$a, $b}`, `{name: $n}`, `?` optional → null, `= default` (parse-time
  const default covering missing AND explicit null), `..$rest`/`..` rest, `_` skip,
  nested, list patterns `[$a, ..$rest]` and one-row table `[{$x, $y}]`. Type
  annotation goes AFTER whole pattern (`let {$x}: Pt = ...` with named alias);
  **`def` params do NOT take patterns**; assignment patterns swap atomically;
  `| let {$a, $b}` pipeline form passes input on. Mismatch error code
  `nu::shell::pattern_mismatch`.
- **Zoned dates (IANA zone names)** via `2025-03-29T12:33[America/New_York]`,
  `date now` / `date to-timezone` (`UTC`/offsets stay fixed offset). `1day` is
  exact 24h, offset recomputed for the instant (across DST, `+1day` gives next-day
  same wall-clock, which can be 23h or 25h elapsed). Format `%Z` = abbreviation,
  `%:Q` = IANA zone, `%:z` = numeric offset. `to nuon` keeps zone (0.117 can't
  read it!); JSON drops zone; `into record` adds `offset` column for zoned dates.
- **`date diff`** calendar units (`--largest`, `--smallest`, `--time-zone`;
  `week` only when one flag is `week`; result = input minus `other`, negative
  when `other` is later; named-zone days are calendar days even across DST, fixed
  offset days are 24h). `-` subtraction still gives exact duration. `std/dt
  datetime-diff` uses `date diff`.
- **`$in` streams** when a block pipes it once (even after setup statements):
  early consumers like `$in | first N` stop the producer early and use far less
  memory; `$in` used twice, `let x = $in`, `match $in`, `$in.0` still collect.
  `save` joins small stream chunks for speed.
- **`auto_pairs` opt-in line-editor setting**: `$env.config.auto_pairs.enable =
  true` (enabled in our `config.nu`), `pairs` and `also` (`in_string`,
  `in_comment`, `after_word`, `before_text`) configurable.

### Breaking changes (verified on 0.118.0)
- **Ranges count UP only:** `5..1` → `[]` (`5..4..1` errors; use `1..5 | reverse`).
  Negative end from-back ONLY in slice commands (`1..-1` outside slice is empty);
  slices honor step; ranges work as lists in many spots (`(1..3) == [1 2 3]` true)
  and spread, but `list<int>` params still reject raw ranges; `in`/`match` test
  interval bounds and reject non-default steps; `to nuon` omits default step so
  old `1..0..-1` NUON fails `from nuon` (verified); `random` on empty range errors
  cleanly instead of panicking.
- **`from csv`/`from tsv`/`open *.csv`/`open *.tsv`/CSV `http get` keep all fields
  as strings** (`--infer` opt-in flag; `--no-infer` deprecated warning). Numeric
  columns need `into int`/`into float` before math/sort. `join` compares keys by
  strict value and type (`nu::shell::type_mismatch` on string-vs-int keys).
- **Environment names case-sensitive on macOS/Linux** (exceptions: `PATH`,
  `NO_COLOR`, `FORCE_COLOR`, `CLICOLOR`); `env_change` uses `PWD` not `pwd`;
  `ENV_CONVERSIONS` `from_string` fires on direct string assignment; inherited
  `config`/`ENV_CONVERSIONS` env vars ignored at startup (verified). Legacy
  `PROMPT_*` vars no longer seeded (`$env.config.prompt.*` replaces reads).
- **`cell-path-types` default `true`** (`let x: string = $r.a` fails parse-time);
  stricter `if`/`match` typing (caveat verified: `if` branch unions can still let
  `"x"` through a `nothing -> int` `def` — test branches); multiple defaults or
  type-after-default in signatures are parse errors; bare `if` return checks.
- **Streaming / error propagation:** statements before first `$in` get NO input;
  external's trailing newline kept on streamed `$in`; same-file `save -f` without
  `collect` can truncate (`^cat` especially); errors in discarded stream items now
  raise (`last`, `skip`, `take while` predicates, etc.); `exit` in closures always
  ends script (`do -i` cannot swallow `exit`); `$env.LAST_EXIT_CODE` sticks after
  bare `try` (`1` after handled error).
- **Dates `chrono` → `jiff`:** year range `-9999..9999`; unquoted `2025-03-29[UTC]`
  and `2001-02-03T04:05Z` parse as dates (quote strings!); stricter `--format`
  (`%B` vs `%b`, `%Z` rules, invalid days error); `format date` `%Z` prints zone
  abbreviation on zoned dates; wall-clock offsets computed for the date itself.
- **Modules/overlays:** `use <name>` reloads changed files and drops removed defs
  (and surfaces module parse errors even in `cd` hooks); `hide` works after `use
  *`; `overlay hide`/`use`/`new` no longer change `PWD`; all `export-env` blocks run
  in order.
- **Others verified locally:** `transpose -d` on empty returns `{}`; `rename
  --column` errors on missing source; `from nuon` rejects empty docs and raw NUL;
  alias ending in value flag consumes next word and errors bare (verified `hex`
  and `to json -i`); `@structured` decodes direct output unless `--pipe-only`
  (verified `EXAMPLE` vs `example`); extern `--help` forwarded to external (use
  `help <name>` for Nu help); script/`-c` args after `--` passed as data, never
  executed as source (verified); `tui` `action` reserved, `tui` config errors on
  unknown keys, `tui bind` prefix rules; `http` proxy credentials percent-decoded
  and `http --pool` honors `no_proxy`; plaintext `history` numbers from 1; `idx`
  globs without slash match file names anywhere.
- **New additions also in 0.118 (verified):** `date diff`, `from xml --namespaces`,
  `to yaml --non-roundtrip 'lossy'`, `first --strict`/`last --strict` (both reject
  empty), `unlet`, `into datetime` accepts durations and `--unit` on ints,
  `date from-human` GNU syntax, native `clip copy`/`clip paste` (`native-clip`
  default on), `commandline set-prompt` component flags, `frame-painter` new
  default painter (opt-out via `NU_EXPERIMENTAL_OPTIONS=frame-painter=false`).
- **Signature change NOT in blog's breaking list (found by our sweep):**
  `input listen` static output narrowed to `record<type: string>` and `--raw`
  returns `raw_modifiers` + `raw_code` — typed `let ev: KeyEvent = (input listen
  --types [key])` fails parse; fix with `| into record` (`deploy-n.nu` commit
  `943359a`).
- **New subcommand caveat (verified locally):** `nu-check examples` executes
  `export-env` on import and exits `0` even on failing examples (must filter
  `status != pass`); bare path named `examples` must be written `./examples`.
- **`--stdin` entry point:** bare `nu --stdin` (no path) is a REPL and refuses
  non-TTY stdin; `nu --stdin <path.nu>` reads source from stdin with file identity
  (used by all 15 hooks — verified on 0.118).
- **Security still open on 0.118.0 (CVEs published 2026-12-28):**
  `CVE-2026-160827` (`into sqlite` backtick column keys) and `CVE-2026-160828`
  (`stor update` record keys) affect `<= 0.118.0` — fix PR #20113 is post-0.118;
  hooks now HARD-DENY both writers on 0.118.0 until a patched release ships.
  Details in [nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md).
- **Mechanical 0.118 lockdown (owner order 2026-12-29, harden to the max):**
  `nu-law` (`.nu` Edit/Write, `verdict-0118` 14-row table) and `nushell-law`
  (Bash, same 14 rule names/messages) **hard-DENY every 0.118 trap**: countdown
  literal ranges outside slices, `env_change.pwd` lowercase key, wrong-case
  `$env` spellings, unseeded `PROMPT_*` reads, CSV/TSV reads without `--infer`
  or on-line numeric conversion (checked per line), deprecated `--no-infer`
  flag, `into sqlite` / `stor update` CVE writers, `%Z` in `format date`,
  integer literal `into datetime` without `--unit`, bare-word `nu-check examples`,
  stepped ranges after `in`, `cell-path-types=false`, non-const variable pattern
  defaults, and patterns in `def` params — plus Bash `stream-self-truncate`.

## 0.117.0 (Nov 2026) — [verified 0.117.0] all 21 cases ran live on 13/11 (historical)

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

## 0.116.0 / 0.116.1 (Sep/Oct 2026)

- The **`tui`** family (nu-tui): `tui label/menu/textbox/table/select/button/progress/log/
  tree/search/preview/split/box/tab/bind/run/debug` — TUIs from pipelines; `tui run`
  runs the event loop in an alternate screen and returns the record `{action, focused, selected,
  page, values, rows, live}`; hooks (`--on-select`, `tui bind`) receive the state record.
- **Debugging with DAP**: `nu --dap` (VS Code, Zed, Neovim): conditional breakpoints,
  step, watch, and even step-back through a recorded timeline.
- **Rework of custom completions** (BREAKING): completers with named inputs
  `token/place/buffer`; external completers see aliases expanded in `$place.command`.
- `lines --skip-empty` over streams; unlimited streams (`tail -f`) live in the pipeline;
  stream errors surfaced in length/columns/is-empty; `each while` does not swallow errors.
- Chained par-each no longer deadlocks (pools per stage).
- Parsing ~1.4-1.5x faster; `hash sha512`; `mkdir --fail-if-exists`;
  `update cells --recursive`; polars date-ranges.

## 0.115.x (Aug 2026)

- Major rework of **YAML** (from/to yaml).
- REPL variable **`$ans`** (last answer).
- Helix-style editing in the REPL.

## 0.114.x (Jul 2026)

- New **`run`** command; POSIX-style parsing of `--` in externals.
- Stricter type checking (may break lax code from previous versions).

## 0.113.x (May 2026)

- **`idx`**: in-memory index (init/status/find/search/watch/drop/dirs/files);
  `idx watch` streams change events.
- **`peek`**: inspect a stream without consuming it.

## 0.112.x (Apr 2026) — job system renames

- `job tag` → **`job describe`**; `--tag` of `job spawn` → **`--description`**;
  column `tag` → `description` in `job list`.
- (0.112.1 fix release)

## Stable semantics since 0.103 (Mar 2025)

- `job spawn/list/kill` + (Unix) Ctrl+Z → frozen jobs. `job send/recv/flush` with
  per-tag mailboxes. Jobs = threads; they die when the process exits; no `job wait`
  (issue #15198), no `job dispatch` (#15201, planned).

## Golden rule for agents

Before using a doubtful command, verify with `rag_query` (corpus = official docs
mirror re-pulled to upstream `main` on 2026-12-29 at commit `30fa6d75` — includes
the 0.118.0 blog and 0.118 book, lang-guide and command docs such as
`lang-guide/chapters/declarations.md` destructuring and `commands/docs/date_diff.md`),
`nu -n -c '<command> --help'`, or the live drill `nu scripts/verify-0118.nu <bin>`.
Note `official/` has no version tags (rolling `main`), so pin/record commit SHA
when citing docs alongside a specific binary version.
