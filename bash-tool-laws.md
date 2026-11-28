# The Bash tool's laws: two mechanics, the bash-habit translations, the silent traps

What the ZCode Bash tool does with a command, measured live on nushell 0.117.0
(27/11/2026) while rewriting the owner's AGENTS.md. Each item cost at least one
dead call that day. This note is the ONE home of these facts — AGENTS.md points
here and does not repeat them (the owner's rule: one source of truth).
**Enforced since 27/11:** `nushell-law.nu` (PreToolUse Bash) denies every
section-2 habit and the silent traps at the moment of the command, its message
naming the nu form; proven by `tests/scripts/denial-ledger.nu`.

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
| `sleep 2s` | `parse_mismatch` | `sleep 2sec` (ns, us, ms, sec, min, hr, day, wk) |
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

## Sources

- Measured live, 27/11/2026, nushell 0.117.0, ZCode Bash tool (`nu -l -c`).
- The proof as a fleet verb: `fleet agents-check` (`~/Scripts/scripts/agents-check.nu`).
- Related notes: [paren-let-law.md](paren-let-law.md) (the `(let …)` parse error),
  [syntax-gotchas.md](syntax-gotchas.md), [nu-vs-bash-daily.md](nu-vs-bash-daily.md).
