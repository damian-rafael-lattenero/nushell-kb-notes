# Nushell KB — curated notes (brain corpus)

Curated knowledge base for writing correct Nushell code on the first try.
Reference version: **0.118.0** — machine stable upgraded to 0.118.0 on 29/12
(brew formula `nushell`, NOT `nu`). Both interpreters on this machine run 0.118.0:
`/opt/homebrew/bin/nu` (Homebrew bottle) and `~/.local/bin/nu-nightly` (legacy
non-brew path used by `fleet`, `fleet tab` and LaunchAgents, now a symlink to the
official 0.118.0 tarball release at `~/.local/opt/nu-0.118.0/nu`).
Mirror note: `official/` (`nushell.github.io`, branch `main`, no version tags) was
pulled on 2026-12-29 to `30fa6d7550e21ef496a9a0cd426784c601561dd0` (includes the
0.118.0 blog and 0.118 book/lang-guide/command docs) and the brain reindexed.
Examples marked **[verified 0.118.0]** ran and were confirmed on this machine on
Nushell 0.118.0; older tags (`[verified 0.117.0]`, `[verified 0.116.1]`) record
the version they were measured on and stay historical unless re-verified.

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
- [version-diffs.md](version-diffs.md) — what changed per version (0.112 → 0.118)
- [nu-0118-new-features.md](nu-0118-new-features.md) — daily recipes for 0.118 features: destructuring patterns, zoned dates + `date diff`, streaming `$in`, `auto_pairs`, `frame-painter`, `input listen` and `unlet` [verified 0.118.0]
- [nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md) — complete 0.117→0.118 breaking-change before/after reference, open SQLite CVEs (CVE-2026-160827 / CVE-2026-160828) on 0.118.0, upgrade/rollback receipts and the mechanical `nu-law`/`nushell-law` guards [verified 0.118.0]
- [nu-highlight-bat.md](nu-highlight-bat.md) — `nu-highlight` (stdin-only, palette-aware), bat for non-nu languages, `nu -l -c` order trap [verified 0.117]
- [ghostty-nushell-integration.md](ghostty-nushell-integration.md) — forcing `shell-integration = nushell` appends `--execute 'use ghostty *'` to every custom command [verified 2026-11-17]
- [fp-first-nushell.md](fp-first-nushell.md) — the gap-check order before writing any command/script (builtin → std-rfc → nushell-fp → minimal new code) + the laws that ride every .nu file
- [nu-vs-bash-daily.md](nu-vs-bash-daily.md) — four daily problems solved live on the fleet (commit census, http-get records + get-in, scanl running totals, partition one-pass split) with the composition order named per demo [verified 0.117]
- [bash-tool-laws.md](bash-tool-laws.md) — the ZCode Bash tool's two mechanics (a failing command ends the call; only the last value shows), the bash-habit translations measured against the parser, and the traps that fail silently — the ONE home; AGENTS.md points here [verified 0.118.0]
- [launchd-nu-one-shot.md](launchd-nu-one-shot.md) — the scheduled one-shot: plist keys that matter (ProgramArguments via nu, StartCalendarInterval, WorkingDirectory for cwd-relative artifacts, minimal env), the launchctl bootstrap/print/kickstart trio ("not running" is correct), the script's reactive laws [verified 0.117.0 — the corpus doctor's plist drill 21/11]

## Per-release verification

`scripts/verify-0118.nu` — **64 live drills for 0.118.0** (destructuring patterns
in all positions, zoned dates + `date diff`, streaming `$in` and early producer
stop, ranges counting up / steps / `in`, CSV strings + `--infer` + typed `join`,
env case sensitivity + `ENV_CONVERSIONS` on assignment, prompt vars unseeded,
`transpose -d` `{}`, `nu-check` bool, `@structured`/argv, `--ide-check` contract,
login `config.nu` load). Verified **64/64 PASS (0 failures)** on 2026-12-29 on both
`/opt/homebrew/bin/nu` and `~/.local/bin/nu-nightly`. Usage:
`nu scripts/verify-0118.nu <path-to-nu-binary>`. It runs each case in its own
`nu -n -c` process, uses self-contained `mktemp --directory` fixtures cleaned in
`finally`, and **exits 1 if any case fails** (unlike `verify-0117.nu`, which only
printed counts). Its unit+e2e test is `scripts/tests/verify-0118.nu` (picked up
by `test.nu`'s machine leg and `test-laws`).

For each new release: download the official binary tarball (verify SHA-256
against GitHub release API `digest` and `SHA256SUMS`) into its own fresh `/tmp`
dir, write `scripts/verify-N.NNN.nu` with that release's cases and its companion
`scripts/tests/verify-*.nu` test (satisfying `test-laws`), run it on both the
downloaded binary and the installed binary, then tag notes with `[verified <version>]`
only for what actually passed on this machine. Historical `scripts/verify-0117.nu`
(21 cases from 0.117) is retained for reference and expects 0.117 behavior plus
`/tmp/nu-0117-*` fixture dirs, so it is not the current drill.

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

