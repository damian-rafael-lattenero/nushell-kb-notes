# Sintaxis y casos borde (gotchas)

Los marcados **[verificado 0.116.1]** se confirmaron ejecutando en esta máquina.

## Quoting y capas de shells

Al invocar `nu -c '...'` desde zsh, el quoting de zsh se aplica primero: un `'` dentro
del script de nu cierra la cadena de zsh. Para scripts no triviales: escribir a un
archivo `.nu` y correr `nu file.nu`.

- `'...'` — literal, sin escapes.
- `"..."` — soporta escapes `\n`, `\t`, `\"`, `\$`.
- **Raw strings**: `r#'...'#` — comillas simples y dobles sin escapar [verificado].
  Con `#` dentro: `r##'...'##`, etc.
- Backtick `` ` ``: strings con espacios como término de comando.

## Interpolación de strings

```nu
$"val: (1 + 2)"        # => val: 3  [verificado 0.116.1]
$"campo: ($rec.attr)"  # subexpresiones con ( )
$"($x | into int)"     # pipelines dentro
```

## División: `/` es float, `//` es floor [verificado 0.116.1]

```nu
1 / 2    # => 0.5 (float)
7 // 2   # => 3 (int)
```

## null / nothing y cell paths opcionales

```nu
{x: {y: 1}} | get x.y       # => 1
let r = {a: {b: 1}}
$r.a.c?                      # => null (nothing), sin error  [verificado 0.116.1]
$r | get a.c?                # idem con get
$null | is-null              # true — chequear con is-null, no con == null
```

Acceder a un campo inexistente SIN `?` es un error en runtime (no devuelve null).

## Closures capturan por valor al crearse [verificado 0.116.1]

Ver functions.md. Consecuencia: los callbacks de `each`/`where` no ven rebinding
posterior de variables. Para estado compartido entre iteraciones usar `reduce`,
`mut` externo con cuidado, o reestructurar el pipeline.

## Semicolon vs pipeline

- `a; b` — ejecuta a, **descarta su output**, corre b.
- `a | b` — pasa el output de a a b.
- Nueva línea = nuevo pipeline. Un pipeline devuelve el output del último comando.

## Externals vs builtins

- `^cmd` — fuerza el external aunque exista un builtin/alias con ese nombre.
- `run-external cmd args...` — construcción dinámica del comando.
- Un external que sale con código != 0 NO rompe el pipeline por sí solo: usar
  `complete` (`cmd | complete` → `{exit_code, stdout, stderr}`) y decidir.
- `do { cmd } | complete` captura TODO el output sin ensuciar stdout.

## Errores

```nu
try { comando } catch { |err| $err.msg }        # err es record con msg/render
error make {msg: "algo explotó"}                 # lanza error propio
error make {msg: "...", label: {text: "...", span: ...}}  # con span para parseo
```

## Literales tipados

- Durations: `1sec 2min 500ms 1hr 1day 1wk`. Filesize: `10kb 5mb 2gb` (kb = 1000, kib = 1024).
- Fechas: `2026-01-15`, `now`, `1day ago`; binarios: `0x[1f 2a]`.
- Ranges: `1..5` (incluye 5), `1..<5` (excluye), `1..` (infinito), `..5`.
- Spread: `[ ...$lista ]` en literales de lista y `...$args` en llamadas.
- Lists: `[1 2 3]` (espacio) o `[1, 2, 3]`; records `{a: 1, b: 2}`; tables
  `[[a b]; [1 2] [3 4]]` (columnas; filas).
- Claves de record con espacios o símbolos: `{ "mi clave": 1 }`, acceso `$r."mi clave"`.

## PATH y env

En macOS `$env.PATH` es una LIST:

```nu
$env.PATH = ($env.PATH | prepend '/usr/local/bin')
$env.FOO = 'bar'          # set
hide-env FOO              # unset
load-env {A: 1, B: 2}     # set múltiple
```

## Parse-time vs runtime

- `def`, `export`, `use`, `source`, `const`, `alias` se resuelven en PARSE time:
  no pueden depender de variables de runtime (`source $path` con `let` falla —
  usar `const path = ...` o el flag `--dependencies` de view source para inspeccionar).
- `mut` + `for` puede mutar en el mismo scope; las closures no ven `mut` externo.

## Exports de scripts con shebang

Un script `.nu` con `def main` ejecuta main con los argv; sin main, ejecuta el archivo
top-to-bottom. `nu --stdin`, `nu -c`, `nu script.nu` son las tres entradas.
