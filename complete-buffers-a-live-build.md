# `| complete` buffers a long child — a live build looks frozen

[verified 0.117.0 — measured 2026-12-01 while diagnosing the ZCode fork deploy]

`^cmd | complete` collects the child's WHOLE stdout and hands it back only when the
child exits. In a tee/awk relay (the fleet's deploy-all) the terminal shows nothing
for the entire phase, then the log grows thousands of lines in one burst — the exact
shape of "it froze for ten minutes" on a healthy 6-minute electron-builder build
(measured: 3,644 log lines, the heartbeats at line 3,593).

The streaming form that still answers the exit code:

```nu
try {
    ^$MISE exec -- node scripts/mise-run.mjs pnpm bundle:desktop
} catch {
    print $"failed code=($env.LAST_EXIT_CODE)"
}
```

- On 0.117.0 the `catch` fires for a non-zero EXTERNAL exit (re-measured 29/11 and
  again here); `$env.LAST_EXIT_CODE` carries the code into the catch; the child's
  stdout/stderr were inherited all along, so they streamed live.
- A RAISED nu error (command not found) also fires the catch, with a possibly stale
  `LAST_EXIT_CODE`; map a 0 there to a failure so a missing binary never reads as
  success. `fork-ops run-live` is the typed wrapper (`nothing -> record<code: int>`).
- Off a TTY, pnpm's default reporter prints almost nothing: add
  `--reporter=append-only` for live resolution lines.
- `complete` stays right for SHORT probes read as values (a version string, a
  keychain listing) — it is the long build's stream it must not eat.
