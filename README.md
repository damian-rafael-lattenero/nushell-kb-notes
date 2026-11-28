# Nushell KB — curated notes (brain corpus)

Curated knowledge base for writing correct Nushell code on the first try.
Reference version: **0.117.0** — machine stable upgraded to 0.117.0 on 13/11
(brew formula `nushell`, NOT `nu`; `nu-nightly` at `~/.local/bin` is separate).
Mirror note: it had drifted behind upstream and was re-pulled on 17/11 (+154 files:
LSP, config_reference, dataframes split, matrices, std-rfc full split, terminal,
numbers/paths/binary/sqlite books, blogs 0.114→0.117) and the corpus reindexed.
Examples marked **[verified 0.116.1]** / **[verified 0.117.0]** ran and were confirmed
on this machine.

## Usage directive

1. Before writing any `.nu` code, consult the brain's `rag_query` with the topic
   (e.g.: "nushell job recv timeout", "nushell def flags syntax").
2. ALWAYS prefer reactive patterns (jobs + mailboxes + `watch`) over busy-wait.
   A long blind `sleep` (`sleep 150; check`) is a style error, not a solution.
3. `job recv --timeout` throws an ERROR when it expires (it does not return null): wrap it in `try/catch`.
4. Jobs are **threads**, not processes: they die when `nu -c` or a script exits.
   Nothing that must outlive the process goes in `job spawn` → LaunchAgent or a Ghostty tab.

## Mandatory FP-reactive best practices (since 05/11/2026)

Shell code applies the same principles as the rest of the stack (see the brain's
FP-KB: `~/Projects/fp-kb/notes`):

- **Purity**: functions and pipelines with no hidden effects; effects (colima, docker,
  network, filesystem) live at the edges of the script, easy to point at.
- **Errors as values**: `complete` for externals (never ignore exit codes),
  `try/catch` for what is recoverable, `error make` for our own failures. `complete`+
  an explicit decision replaces bash's blind sum of exit codes.
- **Precise types**: `def` with a typed signature (`duration`, `int`, `path`), records with
  exact keys, newtypes where the domain calls for it.
- **Zero busy-waiting, zero deadlocks**: mailboxes `job send/recv`; EVERY `job recv`
  in a script carries `--timeout` + try/catch (a recv without a timeout blocks forever
  if the job dies before sending the message).
- **Controlled retries**: loops with a bounded attempt counter or a short schedule with
  an exit condition; never `while true` with no way out.
- **Explicit maximum timeout on every wait**: the script must be able to abort on its own.
- **Structured concurrency**: each job has a clear owner; orphan tasks are forbidden.

The "bash of the past" (sleep + check + hope) is considered technical debt, not an idiom.

## Files

- [reactive-jobs.md](reactive-jobs.md) — jobs, mailboxes, wait patterns without sleep
- [job-tty-sigttin.md](job-tty-sigttin.md) — a job's external child keeps the session TTY on stdin: any read/probe = SIGTTIN = frozen "Stopped" leg; redirect `< /dev/null` too [verified 0.117]
- [watch-streams.md](watch-streams.md) — file events, live streams, correct periodic polling
- [functions.md](functions.md) — def, params, flags, closures, modules, scripts
- [syntax-gotchas.md](syntax-gotchas.md) — syntax edge cases, quoting, types
- [data-recipes.md](data-recipes.md) — recipes for lists/records/tables
- [version-diffs.md](version-diffs.md) — what changed per version (0.112 → 0.117)
- [nu-highlight-bat.md](nu-highlight-bat.md) — `nu-highlight` (stdin-only, palette-aware), bat for non-nu languages, `nu -l -c` order trap [verified 0.117]
- [ghostty-nushell-integration.md](ghostty-nushell-integration.md) — forcing `shell-integration = nushell` appends `--execute 'use ghostty *'` to every custom command [verified 2026-11-17]
- [fp-first-nushell.md](fp-first-nushell.md) — the gap-check order before writing any command/script (builtin → std-rfc → nushell-fp → minimal new code) + the laws that ride every .nu file
- [nu-vs-bash-daily.md](nu-vs-bash-daily.md) — four daily problems solved live on the fleet (commit census, http-get records + get-in, scanl running totals, partition one-pass split) with the composition order named per demo [verified 0.117]
- [bash-tool-laws.md](bash-tool-laws.md) — the ZCode Bash tool's two mechanics (a failing command ends the call; only the last value shows), the bash-habit translations measured against the parser, and the traps that fail silently — the ONE home; AGENTS.md points here [verified 0.117.0]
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

## Maintenance

Update mirror + reindex: `nu scripts/update-kb.nu` (or `--skip-index`).
New verified case → add it to the corresponding note with the `[verified <version>]` tag and reindex.

