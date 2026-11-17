# The wait-deadline recipe: tagged mailbox + job recv --timeout + job kill

Distilled 17/11 from the fleet-audit wave 1 — measured in production three
times the same day (rag-guard hook, run-nu.nu gate, the verify scripts). The
companion law to [reactive-jobs.md](reactive-jobs.md): every wait carries a
HARD DEADLINE, and every deadline kill is tag-isolated.

## The recipe (verified 0.117.0)

```nu
const QUERY_BUDGET: duration = 5sec

def query-brain [q: string]: nothing -> record<exit_code: int, stdout: string, stderr: string> {
  let tag: int = (random int 1..100000)
  let id: int = (job spawn --description 'what this wait is for' {
    ^some-cli query $q | complete | job send 0 --tag $tag
  })
  try { job recv --tag $tag --timeout $QUERY_BUDGET } catch {
    job kill $id
    { exit_code: 124, stdout: '', stderr: 'deadline exceeded' }
  }
}
```

## Why each piece

- **The child blocks on the external** (not busy-wait) and mails the `complete`
  record back — the reactive default per reactive-jobs.md's LA LEY DE ESPERA.
- **`--tag` isolates the mailbox**: after a `job kill`, the dying child's own
  try/catch can still package a message and send it ([job-mailbox-stale-messages.md](
  job-mailbox-stale-messages.md)) — an untagged `job recv` in the same process
  would hand that stale message to an UNRELATED call. The per-call random tag
  makes that impossible.
- **The catch arm builds the synthetic failure record** (`exit_code: 124`) so
  the caller keeps ONE code path (`if $res.exit_code != 0`).
- **Budgets measured in production**: hot PreToolUse hooks 5 s; a shared gate's
  bonus query 4 s; a 24/7 watcher's HTTP ping `-m 5sec`. Hot-path waits stay
  under any human-perceptible stall.

## Where it applies

Every brain/CLI/HTTP wait in scripts and hooks — the audit's P1 class was
exactly "wait without deadline in a hot path" (rag-guard stalled every edit on
a wedged brain; the shared gate stalled every script run). If a wait has no
deadline, the wedged dependency owns your script.
