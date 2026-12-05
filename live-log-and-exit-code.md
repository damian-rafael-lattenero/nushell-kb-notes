# Live output + a log + the exit code: one pipeline, four traps [verified 2026-12-05, nu-nightly 0.116/0.117]

**The shape:** an external's merged streams go into `tee`, which shows them in the terminal while copying them into a file on another thread; the child's code is read from `$env.LAST_EXIT_CODE` after the pipeline — but only if the pipeline's error is caught.

```nu
try { ^cmd o+e>| tee { save --raw --force $log } } catch { }
let code: int = ($env.LAST_EXIT_CODE? | default (-1))
```

Measured in `fleet tab`: the log grows while the command runs (a six-line/six-second run read after four seconds had four lines), and an `exit 7` child lands as `7` in the status file.

## The four traps

1. **`tee` copies to its closure on another thread** (`help tee`: "Copy a stream to another command in parallel"); `-e/--stderr` exists for a stderr-only copy. The closure's `save` receives the byte stream; `save --raw --force` writes it verbatim.
2. **A non-zero external RAISES inside a redirected pipeline** — without a `try`, the script aborts before anything after the pipeline runs (measured: the status file was never written for `exit 7`). `try { … } catch { }` keeps the runner alive and `LAST_EXIT_CODE` still holds the child's code.
3. **`str replace --regex` replaces only the FIRST match** unless `--all`/`-a` is passed (measured: two ANSI sequences, only one stripped).
4. **Literal parentheses inside `$"…"` are parsed as a command call**: `$"running (pid ($x))"` fails with `Command 'pid' not found` — write `running, pid ($x)`, or escape. Same class: `"tab(s)"`, and `default -1` (needs `default (-1)`).
5. **A successful external does not overwrite `LAST_EXIT_CODE`** — a failure caught earlier leaves its code behind, and a pipeline ending in the builtin `tee` does not refresh it either (measured: a successful `print` reported 1 after a caught `load-env` error). Reset it before the pipeline: `$env.LAST_EXIT_CODE = 0`; a non-zero child still lands its own code.

## Two smaller ones

- `char` has no `esc`/`eseq` name; use `char --unicode '1b'` (a STRING hex, not an int).
- `def --wrapped main [...]` is the only form that tolerates unknown flags; but a Ghostty tab configured with `initial input` never injects `--execute`, so the wrapper is unnecessary there.

## Sources

- `~/Scripts/scripts/tab-run.nu` (the recipe), `lib/tab.nu` (`strip-control`), `tests/lib/tab.nu` (the pure assertions).
- `deploy-all.nu`'s header: a nushell `job` runs with its stdout handle swapped, so job output is invisible until it returns; `complete` buffers the whole stream.
- Ghostty AppleScript docs (`initial input`, `new tab`), `~/.config/ghostty/config` (the `--execute` injection).
