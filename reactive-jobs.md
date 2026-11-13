# Jobs y mailboxes: patrones reactivos sin sleep

Nushell 0.116.x tiene message-passing nativo: `job spawn` / `job send` / `job recv`.
El reemplazo de `sleep 150; check; check` es: spawnear el trabajo, y que avise al mailbox
del main thread al terminar. El main thread bloquea en `job recv` — cero polling.

## LA LEY DE ESPERA [actualizada 9/11 — el patrón superior es el DEFAULT]

1. **DEFAULT — el job bloquea en el hijo + mailbox + `--timeout` de seguro.** El trabajo
   externo (hasta uno de launchd) corre DENTRO de `job spawn`: el thread bloquea en el
   proceso hijo — eso NO es busy-wait — y al terminar despierta al main con `job send 0`.
   El main duerme en `job recv --timeout X`; **el timeout es la señal de fallo** (lanza
   error → `job kill` + `error make`). Demostrado en vivo 9/11 con el indexador del brain:

   ```nu
   let id = job spawn --description 'index' {
     ~/Projects/agent-brain/core/build/install/agent-brain/bin/agent-brain index | complete | ignore
     'index-done' | job send 0
   }
   let msg = try { job recv --timeout 3min } catch {
     job kill $id
     error make {msg: '3 min sin terminar es señal de fallo'}
   }
   ```

2. **FALLBACK — tanda medida de ≤9 s.** SOLO cuando el evento es inalcanzable: la
   condición vive en un sistema ajeno sin eventos (una DB vía HTTP de otro proceso, el
   efecto de un job cuya señal solo se lee en otro servicio). Nunca como atajo del (1).

3. **`watch`** para eventos de filesystem (un archivo que cambia ES el evento).

## Reglas duras

- **Jobs son threads, no procesos** (ver book/background_jobs.md): mueren cuando el
  proceso de nu sale. Con `nu -c` o un script, los jobs pendientes se matan al terminar.
  Si algo debe sobrevivir al proceso → LaunchAgent o pestaña Ghostty, nunca `job spawn`.
- **El main thread tiene job id 0**: `'msg' | job send 0` le manda al proceso actual.
- **No existe `job wait`** (issue nushell#15198); `job dispatch` (jobs como procesos
  independientes) está planificado (issue #15201).
- `Ctrl+C` en el REPL solo interrumpe el foreground; los jobs siguen. `exit` avisa si hay jobs.
- `Ctrl+Z` congela un proceso externo en un job "frozen"; `job unfreeze [id]` lo trae de vuelta.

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
- `job send <id> [--tag <int>]` (input por pipeline: `'msg' | job send $id`)
- `job recv [--tag <int>] [--timeout <duration>]` → bloquea hasta llegar un mensaje;
  FIFO; sin tag acepta cualquiera; **`--timeout 0sec` = solo si ya hay mensaje**
- `job flush [--tag <int>]` — descarta mensajes sin leerlos
- `job describe <id> <texto>` — cambia la descripción
- `job kill <id>` — interrumpe el thread y mata los procesos hijos

## Pattern 1: esperar finalización de un job (reemplazo del sleep ciego)

El job manda su resultado al mailbox 0; el main bloquea en `job recv` hasta que llegue.

```nu
job spawn {
    sleep 1sec
    'Hello from a background job' | job send 0
}
job recv
# => Hello from a background job
```

## Pattern 2: timeout — [verificado 0.116.1] `job recv --timeout` LANZA ERROR al expirar

No devuelve null: el error es `nu::shell::job::recv_timeout`
("No message was received in the requested time interval"). Envolver SIEMPRE en try/catch:

```nu
let msg = try { job recv --timeout 3min } catch { |err| {error: $err.msg} }
```

## Pattern 3: caso real — colima + Postgres sin sleep ciego

Reemplaza `sleep 150; colima status; nc -z localhost 5432`:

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
if $st.pg { print "5432 abierto ✓" } else { error make {msg: $"stack caído: ($st.err)"} }
```

`complete` convierte un external en record `{exit_code, stdout, stderr}` — es la forma
correcta de chequear exit codes de externals (los externals NO interrumpen el pipeline
por exit code != 0 a menos que se use `complete` + decisión explícita).

## Pattern 4: mensajes con prioridad (tags)

```nu
'low priority' | job send 0 --tag 2
'urgent' | job send 0 --tag 1
job recv --tag 1     # => urgent (deja el resto en el mailbox)
job recv --timeout 0sec  # => low priority (FIFO)
```

## Pattern 5: productor → consumidor (bidireccional)

```nu
let jobId = job spawn {
    job recv | save sent.txt
}
'hello from the main thread' | job send $jobId
```

## Caveat par-each

Solo un thread a la vez puede usar `job recv`; otros threads quedan esperando en orden
indeterminado, sin importar el timeout pedido (doc oficial job_recv).
