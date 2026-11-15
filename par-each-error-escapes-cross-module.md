# par-each errors escape try/catch across module boundaries [verificado 0.117.0]

An `error make` raised INSIDE `par-each` rides the ListStream, and when the
`par-each` and the caller's `try/catch` live in DIFFERENT files (caller
`use`s the module that runs par-each), the catch NEVER sees the error — the
script dies with the raw error, exit 1.

Measured matrix (2026-11-15, error make inside the closure):

| shape | result |
|---|---|
| same-file def + `each` | caught, real msg |
| same-file def + `par-each` | caught, real msg |
| same-file `module` export + `par-each` | caught, msg becomes "External command failed" |
| cross-file `use` + `each` | caught, real msg |
| cross-file `use` + `par-each` | **NOT caught — script dies** |

Upstream: nushell#16083 — errors returned via ListStream only conditionally
caught by try.

## Fix pattern: catch per element, carry as value, re-raise after the stream

```nu
| enumerate
| par-each {|row|
    try { {i: $row.index, value: (do $row.item), error: null} }
    catch {|e| {i: $row.index, value: null, error: ($e.msg)} }
}
| sort-by i   # see companion note: par-each output order is NOT guaranteed
# then: where error != null -> error make naming EVERY failed element
```

Reference implementation: nushell-fp `mods/currying.nu` build-record-par.

Related trap: par-each output order is not stable either (arrival order
leaks through with errors/timing) — always index + sort-by if order matters.
Reference: `job-mailbox-stale-messages.md` for the sibling jobs trap.
