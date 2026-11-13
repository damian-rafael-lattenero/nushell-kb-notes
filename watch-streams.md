# Watch, streams vivos y polling periódico correcto

## watch: eventos de archivos (0.116, doc oficial)

Sin closure, `watch` devuelve un **stream de eventos** tabla
`{operation: string, path: string|null, new_path: string|null}` — modo preferido.
El modo con closure (`{|| ...}` como último parámetro) está **deprecated**.

Flags: `--debounce/-d <duration>` (default 100ms), `--glob/-g <string>`,
`--recursive/-r <bool>` (default true, ignorado si path es archivo), `--quiet/-q`, `--verbose/-v`.

```nu
# reaccionar a cambios (stream en pipeline)
watch . --glob=**/*.rs | each { print }

# filtrar, limitar y guardar
watch /foo/bar
    | where operation == Create
    | first 5
    | each {|e| $"New file!: ($e.path)" }
    | to text
    | save --append cambios.log

# idiomático oficial: loop sobre el stream
for _ in (watch . --glob=**/*.rs) { cargo test }
```

Operations posibles: Create / Remove / Rename / Modify (capitalizadas).

## "cada N unidades de tiempo" (respuesta oficial)

Para repetición periódica el doc de watch dice explícitamente: loop + sleep.
Es el único sleep legítimo — tiene condición de salida y es corto:

```nu
loop { comando; sleep 1sec }
```

## Streams vivos (0.116)

Productores ilimitados (`tail -f`, `watch`) fluyen en vivo por el pipeline y entran a
`tui run`. `lines --skip-empty` funciona sobre streams de string/bytes. Los errores de
streams aparecen en `length`, `columns`, `is-empty`; `each while` ya no los traga.

```nu
tail -f /var/log/app.log | lines | find ERROR | each {|l| notify $l }
```

## idx: índice en memoria con eventos (0.113)

`idx` (subcomandos: init, status, find, search, watch, drop, dirs, files) mantiene un
índice in-memory; `idx watch` streamea eventos de cambio del índice directo al pipeline.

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

## Polling vs eventos: cuándo cada uno

- **Evento disponible** (job que termina, archivo que cambia, mensaje) → mailbox/watch.
  NUNCA `while { true } { check; sleep }`.
- **Polling justificado** (recurso externo sin evento, ej: puerto TCP): loop con sleep
  corto (≤1s) y timeout con `while` + contador de intentos, o `job spawn` que hace el
  check una sola vez tras un evento conocido (ej: colima start terminó → chequear puerto).
- `sleep` de espera ciega larga (`sleep 150`) → prohibido.
