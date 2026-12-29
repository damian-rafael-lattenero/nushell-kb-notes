# nushell-craft checklist — best practices, security, review (distilled)

Source: hustcer/nushell-pro (aka nushell-craft), MIT — distilled 2026-11-14
from its README/SKILL map, updated 2026-12-29 for 0.118. The full skill has
anti-patterns with fixes, per-release migration guides (0.114→0.118 — upstream
now ships `references/nu-0.118-migration.md` and `tests/nu-0.118-smoke.nu`,
verified on GitHub HEAD 2026-12) and reference files; this note keeps what our
ecosystem applies daily. Deep dives:
references/security.md, anti-patterns.md, script-review.md,
advanced-patterns.md, modules-and-scripts.md, string-formats.md.
Our local 0.118 guides (live-verified on this machine's 0.118.0 binaries):
[nu-0118-new-features.md](nu-0118-new-features.md) and
[nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md).

## Core principles (the ones we don't already have as law)

1. Think in pipelines; immutability first (`let` default, `mut` only when
   necessary) — already our law.
2. **Prefer `match` over long if/else-if chains** when dispatching on one
   value — complements our result-match/option-match cata style.
3. Parallel-ready: immutable code turns into `par-each` for free.
4. Scoped environment: `def --env` ONLY when caller-side env changes are
   intended — a plain `def` cannot leak env.
5. Static parsing: `source`/`use` need parse-time constants (why runtime
   paths can't be `use`d — build the path into a const instead).

## Security threat model (worth internalizing)

| Level | Threats | Our standing defense |
|---|---|---|
| Critical | code injection via `nu -c`/`^sh -c` with interpolated data; plugin injection | never interpolate untrusted data into `nu -c` strings — pass as argv |
| High | path traversal (untrusted path fragments), credential leaks (argv/env visible in `ps`), PATH hijacking, glob injection | token through curl config on stdin (bot-healer/sentinel law); absolute bin paths under launchd |
| Medium | TOCTOU races, temp-file races, unhandled errors, config tampering | try/catch at recoverable edges; `error make` with honest messages |

## Validation facts (directly relevant to our gates)

- `nu-check --debug` for scripts/modules (`--as-module` for module content);
  **plain `nu-check` can print `false` while exiting 0** — always USE the
  boolean output, never the exit code (our test.nu gate does it right).
- `nu --ide-check` gives JSONL diagnostics with spans — catches errors even
  when the process exits successfully.
- Neither checker proves runtime behavior; `source` EXECUTES code.

## Script review — the 5-category checklist

1. Security (critical): injection, paths, credentials, destructive ops
2. Correctness: types, errors, null safety, logic
3. Style: naming, strings, formatting, docs
4. Performance: parallelism, streaming, caching
5. Robustness: input validation, file safety, process management
   (tracked jobs/PIDs, guaranteed cleanup — the daemon/e2e discipline the
   sentinel and bot-healer already follow)

## 0.117-specific facts (from their migration guide)

- Type aliases, typed grouping, validated dynamic calls, structured externs
- flatten collision now ERRORS (was silent data loss pre-0.117)
- dotenv conversions, config list replacement semantics

## 0.118-specific guardrails [verified 0.118.0 on 2026-12-29]

- **CSV/TSV default to strings**; convert with `into int` before math/sort/join.
  `join` keys require matching types (`type_mismatch` on string vs int keys).
- **Ranges count up only:** `5..1` is empty, use `1..5 | reverse`; `in`/`match`
  test interval bounds; negative range end counts from back only in slices.
- **Destructuring everywhere but `def` params:** `let {$a, $b? , $port = 80} = ...`,
  `each {|{$a, $b}| ... }`, `reduce --fold ... {|{$x}, acc| ... }`; annotation
  after whole pattern with a `type` alias.
- **Streaming `$in`:** setup before first `$in` gets no input; `collect` before
  `save -f` of a file you're reading (and check external `complete.exit_code`
  first); errors/`exit` in discarded stream items now propagate; `$env.LAST_EXIT_CODE`
  persists after bare `try`.
- **Env case sensitivity on macOS:** `env_change.PWD` (not `pwd`), exact `$env`
  names (`PATH`/`NO_COLOR`/`FORCE_COLOR`/`CLICOLOR` excepted); `ENV_CONVERSIONS`
  runs on string assignment.
- **`input listen` signature is `record<type: string>` now:** widen with
  `| into record` before binding to a typed key-event record alias.
- **Security on 0.118.0:** `CVE-2026-160827` (`into sqlite` backtick column keys)
  and `CVE-2026-160828` (`stor update` record keys) are unfixed in stable 0.118.0 —
  allowlist column keys on untrusted data. Also `nu-check examples` runs module
  `export-env` on import and exits `0` on failing examples — check `status`.
