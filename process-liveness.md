# Process liveness: pid presence proves NOTHING — measure CPU

[verified 0.117.0, 17/11] Three traps hit the same evening while monitoring a
long Gradle build; this note is the checklist.

## 1. `ps` builtin: the pid filter can silently return an EMPTY table

```
ps | where pid == 92616          # => empty table, NO error — the process was alive
run-external /bin/ps ...["-p", "92616"]   # => the truth
```

The builtin's `pid` column does not reliably compare against an int literal in
`where` (measured 17/11: an alive, 346%-CPU java process read as "gone"). For
liveness checks use `run-external /bin/ps -p <pid>` and trust the exit code
(nonzero = not found).

## 2. `complete` buffers EVERYTHING — an empty log is not death

A backgrounded `let out = (cmd | complete)` writes nothing until the command
ENDS. A 0-byte log after 30 min means "still running" (or "never started") —
never "crashed". The liveness signal is elsewhere: CPU.

## 3. The liveness proof that works

```
run-external /bin/ps ...["-o", "pid,etime,pcpu,command=", "-p", "<pid>"]
```

- `%CPU` near 0 with hours of ELAPSED = stuck (a hung `nu` pipeline, a daemon
  waiting on a lock) — kill it if it is yours.
- `%CPU` in the hundreds = actively working (a Gradle build is multi-threaded:
  346% = 3.5 cores busy).
- Take TWO samples separated by seconds; a moving cpu_time is progress.

## 4. Gradle journal lock

`Timeout waiting to lock journal cache (~/.gradle/caches/journal-1)` = another
Gradle daemon (any repo!) is mid-build. Find the real holder with
`^lsof ~/.gradle/caches/journal-1/journal-1.lock` and check its %CPU: the
active build owns it; 0%-CPU daemons are idle waiters. Serialize your own
builds per machine, or wait for the notification.
