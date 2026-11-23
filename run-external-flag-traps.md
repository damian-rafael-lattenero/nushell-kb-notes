# run-external + interpolation parse traps [verificado 0.117.0 · 2026-11-18]

Two traps hit back-to-back while writing a launchd training script; both die
at PARSE time (a launchd run of the script surfaced the first one, `nu-check`
caught the second — run `nu-check` and PRINT its verdict before bootstrap).

## 1. `run-external` with literal `--flags` at the call site

`run-external` is a BUILTIN: dash-flags written literally at the call site
parse as ITS flags, and unknown ones die:

```nu
run-external $"($venv)/mlx_lm.lora" --train --model $m   # ✗ parse: unknown flag `train`
```

The fix is the build.nu probe pattern: the dash-flags ride as LIST VALUES via
spread, so the parser never sees them as flags — and the dash items must be
QUOTED strings (`--train` bare inside a list literal still breaks the parse;
`"--train"` is a value):

```nu
let cmd: list<string> = [
    $"($venv)/mlx_lm.lora"
    "--train"
    "--model" $model_path
    "--batch-size" "1"
]
run-external $cmd.0 ...($cmd | skip 1) | complete
```

(`^$"..."` with an interpolated path also fails to parse — same medicine.)

## 2. A value followed by a bare word inside interpolation parens

`$"...($x iters)..."` is a subexpression `($x iters)` — a value followed by a
bare word needs an OPERATOR:

```nu
print $"nightly ($iters iters) done"     # ✗ parse: expected operator
print $"nightly ($iters) iters done"     # ✓ the word lives outside the parens
```

The general law stands: literal parentheses inside `$"..."` are
subexpressions; a subexpression is either ONE pipeline or nothing.

## Related

- `nu-check <file>` RETURNS a bool — print it (`print (nu-check path)`), and
  prefer `nu-check --debug` (via complete) to see the actual parse error.
- A launchd job that runs a nu script parses it AT RUN TIME: `nu-check` +
  a smoke invocation (`--help`-style) before `launchctl bootstrap` — the
  parse error in the log is the only symptom otherwise.

## 3. The spawner's PATH — absolute entry, but friends resolve by PATH [verificado 0.117.0 · 2026-11-22]

A narrow-PATH caller (launchd daemon, launchd one-shot) that spawns a nu
script by ABSOLUTE interpreter path still breaks on the script's EXTERNALS:

- Homebrew entry points (`ollama`, `colima`, `docker`) are not in launchd's
  `/usr/bin:/bin:/usr/sbin:/sbin` — bare/caret calls die with
  "Command not found" (measured: the bot's ram-clean drill died AFTER the
  island kills; absolute-path consts + `run-external` fixed it).
- Quoting flags still applies (#1): `run-external $DOCKER ps "--format" "…"`
  — a literal `--format` dies at parse even through a variable command.
- Absolute entries are NOT enough when the tool shells out to FRIENDS:
  `colima list` runs `limactl`, resolved via PATH — the colima leg failed
  under the narrow PATH even with the absolute entry (measured 23:42). The
  general fix is at the SPAWNER: pass a launchd-safe PATH env
  (`/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin`) on the
  ProcessBuilder — measured green 11 ok · 0 warn · 0 fail right after.
- System binaries (`ps`, `sysctl`, `lsof`, `launchctl`, `plutil`, `id`,
  `memory_pressure`, `tail`) all live inside the narrow PATH — never a risk.
