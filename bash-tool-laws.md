# The Bash tool's laws: two mechanics, the bash-habit translations, the silent traps

What the ZCode Bash tool does with a command, measured live on nushell 0.117.0
(27/11/2026) while rewriting the owner's AGENTS.md. Each item cost at least one
dead call that day. This note is the ONE home of these facts — AGENTS.md points
here and does not repeat them (the owner's rule: one source of truth).
**Enforced since 27/11:** `nushell-law.nu` (PreToolUse Bash) denies every
section-2 habit and the silent traps at the moment of the command, its message
naming the nu form; proven by `tests/scripts/denial-ledger.nu`.
**Execution law, owner 2026-12-09:** background is ALWAYS the default. The hook
rewrites an omitted `run_in_background` to `true`; only a command with evidence
that it finishes under two minutes may explicitly select `false`, and ZCode then
holds the turn for at most 10 seconds before the Bash lifecycle commits the live
process to the background. A background command frees the turn immediately:
continue other work or end the turn, and its `<task-notification>` carries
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

## 1. Two mechanics of the tool [verified 0.117.0]

1. **A command that exits non-zero ends the whole call.** Nothing written after
   it runs. Measured three ways: `git` in a non-repository, with its stderr
   shown and with it discarded (`e>|`), and `rg` with no match (exit 1). Guard
   the fallible command, or put it last:

   ```nu
   try { git -C /tmp status --short }; print 'runs either way'
   let r = (gradle test | complete); print $r.exit_code
   ```

   Plain `nu -c` does NOT behave this way (`nu -c 'false; print "after"'` prints
   `after`): the abort belongs to the tool's own invocation. The reason was not
   measured.

2. **Only the last value of a call is shown.** A value produced mid-command
   vanishes: it is neither an error nor an output. `print` it, save it to a
   file, or make it the last statement. (This one is plain `nu -c` semantics —
   the script answers with its last pipeline's value.)

## 2. Bash habits that are parse errors here, and their nu forms [verified 0.117.0]

Every row was run through `nu -c` and failed with the parser's own error.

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

## 3. The ones that fail silently [verified 0.117.0]

Worse than a parse error: the command runs and answers the wrong thing.

- **`cmd 2>/dev/null` is read as a file name.** `^ls /nonexistent 2>/dev/null`
  reported two missing paths: the redirect never happened and stderr was NOT
  discarded. The nu form is `cmd e>|`.
- **A plain string keeps `$` literal.** `let a = 5; print "v=$a"` prints `v=$a`,
  and `"$HOME/x"` prints `$HOME/x`. Interpolation is its own syntax:
  `$"v=($a)"` and `$"($env.HOME)/x"`.
- **Prose inside an interpolated string is code.** In `$'…'` and `$"…"` every
  `(…)` is evaluated: `$'… cop(ies)'` answered `Command ies not found` — three
  times in one session. Name the value in a `let` first, or write the prose
  without parentheses. The `nushell-typing.nu` hook warns on this shape.
- **`open` parses for you.** `open file.json` is already a record, so a
  following `| from json` is an error (`only_supports_this_input_type`). And
  `open` answers a TABLE of elements for a `.md`, a byte stream for a `.txt` or
  an extension-less file: prose needs `open --raw`.
- **`parse --regex` reads ONE match per line.** A line with three code spans
  yields one row, with no error. There is no `--all` in 0.117 (`unknown_flag`):
  split on the delimiter and take the odd parts, or fold. A throwaway checker
  built on `parse --regex` counted 26 citations on a file that holds 44.

## 4. The static oracle: `nu -n --ide-check <N> file.nu` [verified 0.117.0]

One pass returns EVERY diagnostic as JSON Lines — a plain `nu file.nu` run reports only the first parse error before exiting. Measured 28/11: 12 ms per check, 36 ms for the full write-time round trip on the fleet's biggest file (31 KB); parse-only (a file whose execution would leave a marker file left none — it never runs the code); exit 0 even with errors, so the JSON is the verdict, never the exit code; the count caps the diagnostics (cap 2 → 2 exactly). The bare form `--ide-check <path>` fails loud (`Invalid value for --ide-check`) — a forgotten count never checks nothing silently.

What it sees statically: undefined variables (top level and inside defs), extra positional arguments, operator type mismatches ("Types 'string' and 'int' are not compatible for the '+' operator"), unknown flags on builtins, missing modules, unclosed delimiters, incomplete expressions. What it cannot see: parse-legal unknown externals, pipeline input-type mismatches, runtime errors (missing files, failed externals).

The cousin's trap: `nu-check --debug file` RAISES the parse error into the caller — it killed a test call mid-battery; bare `nu-check` is boolean-only, first-error semantics (the shared gate's engine).

**Enforced since 28/11:** `oracle-compile.nu` runs it on every `.nu` write (the `nu` leg, no cooldown — at 12 ms every write is judged, and a cooldown would skip the re-check after a fix-edit); the located-errors parser lives once in `~/Scripts/lib/run-nu.nu` (`locate-diags`, `ide-errors`); `scripts/run-nu.nu` lists every parse error on gate failure. Proven by `tests/lib/run-nu.nu` and `tests/scripts/oracle-compile.nu`.

## Sources

- Measured live, 27/11/2026, nushell 0.117.0, ZCode Bash tool (`nu -l -c`).
- Measured live, 28/11/2026 (the ide-check probes): three probes, a 153-script fleet audit with zero findings, and the leg prototype on real payloads.
- The proof as a fleet verb: `fleet agents-check` (`~/Scripts/scripts/agents-check.nu`).
- Related notes: [paren-let-law.md](paren-let-law.md) (the `(let …)` parse error),
  [syntax-gotchas.md](syntax-gotchas.md), [nu-vs-bash-daily.md](nu-vs-bash-daily.md).
