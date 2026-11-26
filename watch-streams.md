# Watch, live streams and correct periodic polling

## watch: file events (0.116, official doc)

Without a closure, `watch` returns a table **event stream**
`{operation: string, path: string|null, new_path: string|null}` — the preferred mode.
The closure mode (`{|| ...}` as the last parameter) is **deprecated**.

Flags: `--debounce/-d <duration>` (default 100ms), `--glob/-g <string>`,
`--recursive/-r <bool>` (default true, ignored if the path is a file), `--quiet/-q`, `--verbose/-v`.

```nu
# react to changes (stream in a pipeline)
watch . --glob=**/*.rs | each { print }

# filter, limit and save
watch /foo/bar
    | where operation == Create
    | first 5
    | each {|e| $"New file!: ($e.path)" }
    | to text
    | save --append cambios.log

# official idiom: loop over the stream
for _ in (watch . --glob=**/*.rs) { cargo test }
```

Possible operations: Create / Remove / Rename / Modify (capitalized).

## "every N units of time" (official answer)

For periodic repetition the watch doc says explicitly: loop + sleep.
It is the only legitimate sleep — it has an exit condition and it is short:

```nu
loop { command; sleep 1sec }
```

## Live streams (0.116)

Unlimited producers (`tail -f`, `watch`) stream live through the pipeline and enter
`tui run`. `lines --skip-empty` works over string/bytes streams. Stream errors
show up in `length`, `columns`, `is-empty`; `each while` no longer swallows them.

```nu
tail -f /var/log/app.log | lines | find ERROR | each {|l| notify $l }
```

## idx: in-memory index with events (0.113)

`idx` (subcommands: init, status, find, search, watch, drop, dirs, files) keeps an
in-memory index; `idx watch` streams the index's change events straight into the pipeline.

## THE reactive wait recipe [verified 0.117.0 + nightly .28, 13/11]

Wait for a file/condition without polling (production shape of the deploy's
arming wait and lib's `wait-for-path`; live-proven 7/7 in fixtures: instant
true, event at 600ms, deadline-exact false, sibling filtered, mtime/zconn
conditions, zero orphan jobs):

```nu
let watcher = (job spawn {
    watch $dir
    | each {|ev|
        if ($ev.path | path basename) == $base {
            if <the-condition> { 'found' | job send 0 }
        }
    }
    | ignore
})
let seen: bool = (try { job recv --timeout $deadline; true } catch { false })
try { job kill $watcher } catch { }
```

- **`--glob` matches the RESOLVED absolute path** — on macOS `/tmp` is a
  symlink and events report `/private/tmp/...`, so a basename glob like
  `--glob 'hb-*'` filters EVERY event out (measured: zero delivery). Filter
  by `path basename` inside the `each` instead.
- The first event may be the watched directory's own Create — the basename
  filter discards it naturally.
- `job kill` on an already-finished job raises `job::not_found` — wrap in
  try/catch.
- The post-timeout re-check (`$seen or <condition>`) covers the pre-watch
  race and a condition that lands just past the deadline.

## Polling vs events: when to use each

- **Event available** (a job that finishes, a file that changes, a message) → mailbox/watch.
  NEVER `while { true } { check; sleep }`.
- **Justified polling** (an external resource with no event, e.g.: TCP port): loop with a short
  sleep (≤1s) and a timeout with `while` + an attempt counter, or a `job spawn` that does the
  check only once after a known event (e.g.: colima start finished → check the port).
- `sleep` for a long blind wait (`sleep 150`) → forbidden.
