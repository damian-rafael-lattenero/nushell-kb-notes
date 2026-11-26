# Jobs and mailboxes: reactive patterns without sleep

Nushell 0.116.x has native message-passing: `job spawn` / `job send` / `job recv`.
The replacement for `sleep 150; check; check` is: spawn the work, and have it notify the mailbox
of the main thread when it finishes. The main thread blocks in `job recv` — zero polling.

## THE WAITING LAW [updated 9/11 — the superior pattern is the DEFAULT]

1. **DEFAULT — the job blocks in the child + mailbox + `--timeout` as a safety net.** The external
   work (even a launchd one) runs INSIDE `job spawn`: the thread blocks in the
   child process — that is NOT busy-wait — and when it finishes it wakes the main with `job send 0`.
   The main sleeps in `job recv --timeout X`; **the timeout is the failure signal** (it throws
   an error → `job kill` + `error make`). Demonstrated live on 9/11 with the brain's indexer:

   ```nu
   let id = job spawn --description 'index' {
     ~/Projects/agent-brain/core/build/install/agent-brain/bin/agent-brain index | complete | ignore
     'index-done' | job send 0
   }
   let msg = try { job recv --timeout 3min } catch {
     job kill $id
     error make {msg: '3 min without finishing is the failure signal'}
   }
   ```

2. **FALLBACK — a measured round of ≤9 s.** ONLY when the event is unreachable: the
   condition lives in an outside system with no events (a DB over HTTP of another process, the
   effect of a job whose signal can only be read in another service). Never as a shortcut for (1).

3. **`watch`** for filesystem events (a file changing IS the event).

## Hard rules

- **Jobs are threads, not processes** (see book/background_jobs.md): they die when the
  nu process exits. With `nu -c` or a script, pending jobs are killed when it ends.
  If something must outlive the process → LaunchAgent or a Ghostty tab, never `job spawn`.
- **The main thread has job id 0**: `'msg' | job send 0` sends to the current process.
- **`job wait` does not exist** (issue nushell#15198); `job dispatch` (jobs as independent
  processes) is planned (issue #15201).
- `Ctrl+C` in the REPL only interrupts the foreground; the jobs continue. `exit` warns if there are jobs.
- `Ctrl+Z` freezes an external process in a "frozen" job; `job unfreeze [id]` brings it back.

## Full API (0.116 → 0.117, official docs + live-verified)

- `job spawn {closure} [--description/-d <string>] [--auto-kill/-k]` → `int` (job id).
  `--auto-kill` [verified 0.117.0]: marks the job so `exit` may kill it without the
  warning; `job list` gains the `auto_kill` column (bool).
- `job list` → table `id, type, pids, description` (+ `auto_kill` since 0.117)
  (type: thread | frozen). **Trap verified 0.117.0**: a FINISHED job leaves `job list` —
  to query it while alive, keep it blocked (e.g. on `job recv`) during the check;
  indexing a list without its row = "Cannot access empty content".
- **0.117 robustness**: Ctrl+C in the REPL no longer kills background jobs (they stay
  in `job list`); killing a job while it spawns an external no longer orphans the
  process; `job spawn` errors reach the caller's try/catch. The exit of `nu -c`/a
  script STILL terminates jobs (the law is intact).
- `job send <id> [--tag <int>]` (input via pipeline: `'msg' | job send $id`)
- `job recv [--tag <int>] [--timeout <duration>]` → blocks until a message arrives;
  FIFO; without a tag it accepts any; **`--timeout 0sec` = only if a message is already there**
- `job flush [--tag <int>]` — discards messages without reading them
- `job describe <id> <text>` — changes the description
- `job kill <id>` — interrupts the thread and kills the child processes

## Pattern 1: waiting for a job to finish (replacement for the blind sleep)

The job sends its result to mailbox 0; the main blocks in `job recv` until it arrives.

```nu
job spawn {
    sleep 1sec
    'Hello from a background job' | job send 0
}
job recv
# => Hello from a background job
```

## Pattern 2: timeout — [verified 0.116.1] `job recv --timeout` THROWS AN ERROR when it expires

It does not return null: the error is `nu::shell::job::recv_timeout`
("No message was received in the requested time interval"). ALWAYS wrap it in try/catch:

```nu
let msg = try { job recv --timeout 3min } catch { |err| {error: $err.msg} }
```

## Pattern 3: real case — colima + Postgres without blind sleep

Replaces `sleep 150; colima status; nc -z localhost 5432`:

```nu
def wait-stack []: nothing -> record {
    let id = job spawn --description "colima up + pg probe" {
        let col = (colima start | complete)
        let pg = (nc -z localhost 5432 | complete | get exit_code == 0)
        {colima_ok: ($col.exit_code == 0), pg: $pg, err: ($col.stderr | str trim)} | job send 0
    }
    try { job recv --timeout 3min } catch { {colima_ok: false, pg: false, err: "timeout"} }
}

let st = wait-stack
if $st.pg { print "5432 open ✓" } else { error make {msg: $"stack down: ($st.err)"} }
```

`complete` turns an external into a record `{exit_code, stdout, stderr}` — it is the
correct way to check the exit codes of externals (externals do NOT interrupt the pipeline
on exit code != 0 unless `complete` + an explicit decision is used).

## Pattern 4: messages with priority (tags)

```nu
'low priority' | job send 0 --tag 2
'urgent' | job send 0 --tag 1
job recv --tag 1     # => urgent (it leaves the rest in the mailbox)
job recv --timeout 0sec  # => low priority (FIFO)
```

## Pattern 5: producer → consumer (bidirectional)

```nu
let jobId = job spawn {
    job recv | save sent.txt
}
'hello from the main thread' | job send $jobId
```

## Caveat par-each

Only one thread at a time can use `job recv`; other threads are left waiting in an
undetermined order, regardless of the requested timeout (official job_recv doc).
