# Jobs + the TTY: the SIGTTIN freeze (background leg frozen "Stopped")

[verificado 0.117 — 15/11/2026, measured live on the deploy wave]

## The trap

A `job spawn`'d pipeline that runs an external child hands that child a
**background process group still attached to the session TTY**. Redirecting
only stdout/stderr (`> log 2>&1`) does NOT detach the TTY: **stdin is still
the terminal**. The first time anything in the child's tree READS stdin — or
probes the terminal (gradle/Jansi `ioctl`s, ssh passphrase prompt, any
interactive tool) — the kernel sends **SIGTTIN** and the whole background
process group freezes: `ps` shows every member in state `T` (`Stopped`).

The freeze is SILENT: no error, no log line. The parent's `complete` waits
forever for the direct child (which waits for its stopped grandchild), and a
`traverse-jobs --timeout 40min` did **not** collect it either — a suspended
process group is not a finished job, the timeout returned nothing usable and
the wave hung past the deadline. The terminal never comes back.

## Measured case (15/11/2026)

`zcode-deploy-all.nu` ran 4 deploy legs as nu jobs. Each leg:
`/bin/sh -c "nu-nightly leg.nu > /tmp/deploy-all/leg.log 2>&1"`.
Three legs exited; the whatsapp leg's gradle wrapper
(`:modules:daemon:installDist detekt :modules:daemon:test`) probed the TTY
during the build → SIGTTIN → the entire chain
(`bash` → `nu-nightly deploy-daemon.nu` → `java` gradlew) went
`Stopped`, the log froze at the first line (`[deploy] 1/5 build`), the wave
held the terminal 40+ minutes, and the 40-min job timeout never freed it.
Killing the stopped trio by hand made the wave complete instantly with an
honest `❌ whatsapp` verdict.

## The law

Any child spawned from inside a nu job gets **all three fds redirected**:

```nu
let cmd: string = $"($NU) ($script) ($args | str join ' ') > ($log) 2>&1 < /dev/null"
let r = (do { ^/bin/sh -c $cmd } | complete)
```

- `> log 2>&1` — the log IS the capture (a job thread's stdout handle is
  swapped; parent-level capture sees nothing inside jobs — measured, see
  `reactive-jobs.md`).
- `< /dev/null` — every stdin read gets EOF instead of a TTY stop. This one
  token is the difference between a deploy wave and a frozen terminal.
- If a grandchild opens `/dev/tty` directly (bypassing stdin), the stop can
  still happen — the honest fallback is `setsid`/detachment, but
  `< /dev/null` covers the common cases (gradle, ssh, git credential helpers
  honor stdin redirection first).

## Recovery of an already-frozen wave

1. Find the chain: `ps -l` — the leg members show `status: Stopped` under
   the orchestrator's process tree.
2. If the owning nu process is still interactive (REPL), `job unfreeze <id>`
   resumes a frozen job — but a SIGTTIN freeze returns the moment the child
   touches the TTY again, so unfreezing without fixing the fds just refreezes.
3. When the owner is a BLOCKED script (our case), unfreeze is unreachable —
   kill the whole trio (`bash` wrapper, `nu` leg, and its children) from
   another terminal: the parent's `complete` then returns a nonzero verdict,
   the wave aggregates the failure and the script exits — the prompt comes
   back on its own.
4. Nu's builtin `kill` rejects `-9` (parsed as negative-pid shorthand):
   use `kill -s 9 <pid> <pid> ...`.

## Related

- `reactive-jobs.md` — jobs are threads inside the nu process; the fd
  plumbing of their external children is the caller's job.
- `job-mailbox-stale-messages.md` — the other measured job trap.
