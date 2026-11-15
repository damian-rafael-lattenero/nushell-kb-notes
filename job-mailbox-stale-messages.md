# job kill races the dying catch-send: stale mailbox messages [verificado 0.117.0]

`job kill` interrupts the job's current operation; the interrupt RAISES
inside the job, and the job's own `try/catch` can still package it and
`job send 0` BEFORE the thread dies. The message lands in the main process
mailbox AFTER the killer already moved on — a later untagged `job recv` in
the same process hands that stale message to a COMPLETELY DIFFERENT call
(mailbox is FIFO and process-wide).

Measured live (2026-11-15): traverse-jobs timed out at 150ms, killed its
sleeping job; the job's catch sent `{i: 0, error: "Operation interrupted"}`;
the NEXT traverse-jobs call in the same script read that message first and
failed with "element 0: Operation interrupted" — a failure that belongs to
a dead call.

The race is real: sometimes the kill wins (no message), sometimes the
catch-send wins (stale message). Tag isolation makes both outcomes safe.

## Fix pattern: one random tag per call, filtered recv

```nu
let callTag: int = (random int 1..1000000000)
# each spawned job:  $outcome | job send 0 --tag $callTag
# collector, N times: job recv --tag $callTag --timeout $timeout
```

`job recv --tag` never consumes messages with a different tag. Bonus law:
wrap the kill loop in `try` — killing an already-exited job errors, and
that error would REPLACE your honest timeout error.

Notes:
- stale messages (wrong tag) stay in the mailbox forever; harmless unless
  code does a BARE `job recv` in the same process (drain with
  `job recv --timeout 0sec` if needed)
- per-ELEMENT tags are not enough: elements of the SAME call share the
  call's fate; only a per-CALL random tag isolates calls from each other

Reference implementation: nushell-fp `mods/async.nu` traverse-jobs.

## Related trap: job threads see no child stdout (measured 0.117.0)

Inside a `job spawn` thread, parent-level capture of an external child
(`run-external ... | complete` or `^cmd | complete`) returns EMPTY
stdout/stderr — the job thread's stdout handle is swapped, so the capture
sees nothing (exit codes DO propagate correctly). Both forms capture fine
in the main thread; only the job context breaks them.

Fix: the child redirects ITS OWN fds at exec — `sh -c "nu leg.nu > log 2>&1"`
(fd plumbing, not shell logic) — the log file IS the capture, and only the
exit code rides the record. Pattern proven in `~/Scripts/zcode-deploy-all.nu`
(the parallel deploy wave: 4 legs as jobs, per-leg logs, 4s wall vs 11s+
sequential).
