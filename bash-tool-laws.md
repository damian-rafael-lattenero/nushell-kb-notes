# The Bash tool's laws: two mechanics, the bash-habit translations, the silent traps

What the ZCode Bash tool does with a command, measured live on nushell 0.118.0
on 2026-12-29 (all four sections re-drilled on the 0.118.0 brew binary and in
ZCode's own Bash tool after the 0.117.0 → 0.118.0 migration; first measured
27/11/2026 on 0.117.0). This note is the ONE home of these facts — AGENTS.md
points here and does not repeat them (the owner's rule: one source of truth).
**Enforced since 27/11:** `nushell-law.nu` (PreToolUse Bash) denies every
section-2 habit and the silent traps at the moment of the command, its message
naming the nu form; proven by `tests/scripts/denial-ledger.nu`.
**Execution law, owner 2026-12-09:** the default path starts the command in the
foreground, holds the turn for at most 10 seconds, then the Bash lifecycle commits
the live process to the background. `nushell-law.nu` sets that handoff budget;
explicit `run_in_background=true` detaches immediately. Background work frees the
turn: continue other work or end the turn, and its `<task-notification>` carries
completion. Never poll or make a blocking `TaskOutput` call. A run over two
minutes, or without a shorter bound, still leaves ZCode for Ghostty:
`fp-kb/notes/long-runs-outlive-zcode.md`.
**Habit law, owner 2026-12-08:** `sleep` and `while`/`loop` are FORBIDDEN in
every language, no exception and no race gap. The same laws live in `nu-law.nu`
(`.nu` content and the foreign-language map: kt, py, ts/js, go, rs, hs) and
`kotlin-law.nu` (Thread.sleep, while). The wait primitives are `cmd | complete`,
`job spawn` + `job recv --timeout`, `watch` + `first`, `await-created`, and
`fleet tab await <label> [--timeout 30sec] [--max 10min]` — exponential budgets,
the run's own exit code.

## 1. Two mechanics of the tool [verified 0.118.0]

1. **A command that exits non-zero ends the whole call.** Nothing written after
   it runs. Re-measured on 0.118.0 in ZCode's Bash tool: `^git -C
   /nonexistent-dir-for-nu-0118 status` exited `128` and `print
   'after-nonzero-print'` after it never ran; also holds for `rg` with no match
   (exit 1, observed repeatedly on 0.118). Guard the fallible command, or put
   it last:

   ```nu
   try { git -C /tmp status --short }; print 'runs either way'
   let r = (gradle test | complete); print $r.exit_code
   ```

   Plain `nu -c` does NOT behave this way (`nu -c 'false; print "after"'` prints
   `after` with exit 0, re-measured on 0.118.0): the abort belongs to the tool's
   own invocation. The reason was not measured.

2. **Only the last value of a call is shown.** A bare value produced
   mid-command vanishes: `'dropped-mid-value'` between two `print`s printed
   nothing on 0.118.0 (`first` and `shown-last` only). A bare LAST value IS
   shown (`'bare-final-value-check-0118'` returned as output on 0.118.0).
   `print` intermediate values you need to see, save them to a file, or make
   one the last statement.

## 2. Bash habits that are parse errors here, and their nu forms [verified 0.118.0]

Every row was run through `nu -n -c` and failed with the parser's own error
(re-verified 2026-12-29 on 0.118.0). Short codes below omit their module
prefix: all are `nu::parser::*` except `caret-builtin` which is
`nu::shell::external_command`.

| Bash habit | The error it raises | In nushell |
|---|---|---|
| `a && b` | `shell_andand` | `a; b` (or `and`, between values) |
| `a \|\| b` | `shell_oror` | `try { a } catch { b }`, or `a \| complete` and branch on `exit_code` |
| `cmd 2>&1` | `shell_outerr` | `cmd out+err> file`, or `cmd \| complete` for both streams as values |
| `export F=1` | `unexpected_keyword` | `$env.F = 1` |
| `$?` | `error` | `$env.LAST_EXIT_CODE` |
| `mkdir -p a b` | `unknown_flag` | `mkdir a b` — parents are made, several dirs at once |
| `sort -u` | `unknown_flag` | `sort \| uniq` |
| `for x in …; do …; done` | `keyword_missing_arg` | `for x in […] { … }` |
| `if [ -f x ]; then …; fi` | `missing_positional` | `if ('x' \| path exists) { … }` |
| `sleep 2s` | `parse_mismatch` | forbidden since 2026-12-08 — no sleep in any language: wait on the event (`cmd \| complete`, `job recv --timeout`, `watch`, `fleet tab await`) |
| `while …; do …; done` | `keyword_missing_arg` | forbidden since 2026-12-08 — compose over values (`each`, `reduce`, `any`), or `watch … \| first` inside `job spawn` |
| `a % b` | `unknown_operator` | `a mod b` |
| `^str trim` — a caret on a builtin | `external_command` | the caret is for external binaries only: `str trim` |

## 3. The ones that fail silently [verified 0.118.0]

Worse than a parse error: the command runs and answers the wrong thing.

- **`cmd 2>/dev/null` is read as a file name.** Re-measured on 0.118.0:
  `^ls /nonexistent-dir-0118 2>/dev/null` produced stderr lines for BOTH
  `/nonexistent-dir-0118` and `2>/dev/null` ("No such file or directory"):
  the redirect never happened and stderr was NOT discarded. The nu form is `cmd e>|`.
- **A plain string keeps `$` literal — and `$"..."` only interpolates `(...)`**
  **subexpressions.** `"$HOME/x"` prints `$HOME/x` literally, and even inside
  `$"..."` a bare `$name` is NOT interpolated (`print $"[$out1]"` printed
  literally `[$out1]` on 0.118.0!). Interpolation is `$"v=($a)"` and
  `$"($env.HOME)/x"`.
- **Parens inside an interpolated string are code.** In `$'…'` and `$"…"` every
  `(…)` is evaluated as a pipeline: `print $"regex foo(x)"` failed on 0.118.0
  with `Command 'x' not found`, and `` (`let n: Row`) `` inside a `$"..."` tried to
  execute a command named `let n: Row` (`external_command`). Name values in
  `let` first, keep prose out of parens inside `$"..."` / `$'...'` (use plain
  single-quoted strings for literal text with parens), and never put backticked
  commands inside `(...)` in a string. The `nu-law.nu` hook warns on prose
  parens in `$"..."`.
- **`open` parses for you.** `open file.json` is already a record, so a
  following `| from json` is an error (`only_supports_this_input_type`). And
  `open` still answers a TABLE of elements for a `.md` on 0.118.0
  (`table<element: string, content: string, content_span: ...>` — verified),
  a byte stream for a `.txt` or an extension-less file: prose needs `open --raw`.
- **0.118 streaming change — external input into `save -f` of the same file**
  **can empty the file.** `$in` and `drop` stream now: `^cat f | do { $in | save -f f }`
  or `^cat f | lines | drop 1 | save -f f` can truncate before reading finishes
  (blog-verified data loss; `open` input usually refuses same-file `save`).
  Put `collect` before `save` after checking external status via `complete`, or
  write a temp file and `mv`. `nushell-law.nu` denies uncollected `^cat` into
  `save -f` of the same token on Bash lines (`stream-self-truncate`).
- **0.118 trap lockdown on Bash too (owner order 2026-12-29):** `nushell-law.nu`
  DENYs all 14 `nu-law` 0.118 trap rows by the same rule names — countdown ranges
  at command/`in` position (`1..5 | reverse` instead), `env_change.pwd`, unseeded
  `$env.PROMPT_*` reads, `into sqlite` / `stor update` (open CVEs), raw `from csv` /
  `from tsv` / `open *.csv` without `--infer` or on-line conversion (plus
  deprecated `--no-infer`), wrong-case `$env` names (`$env.pwd`, `$env.home`, ...),
  `%Z` in `format date` (use `%:z` or `%:Q`), integer literal into datetime
  without `--unit`, bare-word `nu-check examples` (write `./examples`), stepped
  range after `in` (spread `[...(1..6..2)]` instead), `cell-path-types=false`,
  variable pattern defaults (`?` + `default` instead), and `def` param patterns.
  Prose mentions like `git commit -m` text without range command position stay
  legal for `bash-descending`.
- **`parse -r` returns one row per non-overlapping MATCH, not per line —**
  **greedy `.*` is what collapses rows into one.** Re-measured on both 0.116
  and 0.118 (behavior unchanged; corrects the older "one match per line" lore
  here): on `` `a` `b` `c` ``, bounded `(?<c>\`[^`]*\`)` gives 3 rows
  (`a`, `b`, `c`) while greedy `(?<c>\`.*\`)` gives 1 row swallowing all three
  spans — that greedy match is what made a throwaway checker count 26 citations
  on a file holding 44. There is still no `--all` flag in 0.118 (`--all` raises
  `unknown_flag` — verified). Prefer bounded character classes (`[^`]+`,
  `[^)]*`) or non-greedy `.*?`, or `split row` on the delimiter.
- **Error stderr is ANSI-colored even with `NO_COLOR=1`.** Real stderr lines
  look like `  \u{1b}[31m×\u{1b}[0m ...`, so matching `'× '` after only `str trim`
  misses the glyph. Pipe stderr through `ansi strip` first (or check both `x `
  and `× ` after stripping) — `headline` in `lib/run-nu.nu` now does this and
  returns clean `The ...` messages instead of ANSI-laden `Error:` lines.

## 4. The static oracle: `nu -n --ide-check <N> file.nu` [verified 0.118.0]

One pass returns EVERY diagnostic as JSON Lines (re-verified on 0.118.0):
- Average latency **13.91 ms** per `--ide-check 100` run measured over 10 runs on
  `~/Scripts/lib/run-nu.nu` on 0.118.0 (0.117 measured 12 ms / 36 ms round trip —
  still fast enough that `oracle-compile` judges EVERY `.nu` write).
- **Parse-only** (never executes top-level code), **exit code 0 even when the
  file has errors**, so the JSON Lines are the verdict, never the exit code.
- JSONL record shapes unchanged on 0.118: error rows have
  `{"type":"diagnostic","severity":"Error","message":"...","span":{"start":...,"end":...}}`;
  0.118 also emits `{"type":"hint","typename":...,"position":...}` lines on
  clean or broken files — `locate-diags` in `lib/run-nu.nu` already drops them
  via `type == 'diagnostic' and severity == 'Error'` (verified).
- **`--ide-check` also reports diagnostics in IMPORTED modules** when a checked
  script `use`s them — a diagnostic's `span` belongs to the module it came from,
  so map line/col against the owning file, not blindly against the entry file
  (measured on 0.118.0 with an `use ../verify-0118.nu` test whose imported main
  file had a parse error).
- The count is required: bare `--ide-check <path>` (missing count) fails with
  exit `1` and `Error: nu::shell::error` on 0.118.0 (re-measured) — a forgotten
  count never checks nothing silently.
- 0.118 typechecker strictness shows up in `--ide-check` (`cell-path-types`
  errors like `let x: string = $r.a` are reported as `diagnostic` `Error` —
  verified through `ide-errors`).

What it sees statically: undefined variables, extra positionals, operator type
mismatches, unknown flags on builtins, missing modules, unclosed delimiters,
incomplete expressions, cell-path type mismatches (`cell-path-types` default on).
What it cannot see: parse-legal unknown externals, some runtime errors and the
`if` branch-union hole noted in `typing-law.md` (`f false` returning a string
under `-> int`).

The cousin's trap (re-verified on 0.118.0): `nu-check --debug file` RAISES the
parse error (non-zero exit — measured exit 1 in probes) — bare `nu-check`
returns boolean-only (`true`/`false`) and exits `0` even on `false` (verified).

**Enforced since 28/11:** `oracle-compile.nu` runs it on every `.nu` write (the
`nu` leg, no cooldown — every write is judged, and a cooldown would skip the
re-check after a fix-edit); the located-errors parser lives once in
`~/Scripts/lib/run-nu.nu` (`locate-diags`, `ide-errors`); `scripts/run-nu.nu`
lists every parse error on gate failure. Proven on 0.118.0 by
`tests/lib/run-nu.nu` and `tests/scripts/oracle-compile.nu` (both green).

## Sources

- Measured live, 2026-12-29, nushell 0.118.0 (`/opt/homebrew/bin/nu`, brew bottle)
  in ZCode Bash tool (`nu -l -c`) and via `run-external`/`complete` probes; 64-case
  drill `nushell-kb/notes/scripts/verify-0118.nu` (64/64 PASS on both 0.118 binaries).
- Original measurements 27/11/2026 (0.117.0) and 28/11/2026 (`ide-check` probes);
  `parse -r` and Bash-tool mechanics re-drilled on 0.118.0 above (two 0.117-era
  bullets corrected with measured mechanisms: `parse -r` match greediness and
  `$"..."` subexpression-only interpolation / bare final value visibility).
- The proof as a fleet verb: `fleet agents-check` (`~/Scripts/scripts/agents-check.nu`).
- Related notes: [paren-let-law.md](paren-let-law.md) (the `(let …)` parse error),
  [syntax-gotchas.md](syntax-gotchas.md), [nu-vs-bash-daily.md](nu-vs-bash-daily.md),
  [nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md).
