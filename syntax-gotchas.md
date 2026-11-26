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

## try/catch NO atrapa errores de parseo ni compilación [verificado 0.116.1]

`try { 1..3 | str join "," } catch {...}` NO atrapa nada: `input_type_mismatch` es
error de PARSE y mata el script/`nu -c` entero antes de ejecutar. Idem errores de
compilación (`nu::compile::not_in_a_loop`). try/catch solo cubre errores RUNTIME.

## continue/break solo en loops [verificado 0.116.1]

Dentro de la closure de `each`/`par-each`, `continue` da error de compilación
(`nu::compile::not_in_a_loop`). Skip condicional idiomático:
`each {|x| if $c { null } else { valor } } | compact`.

## save: contenido por pipeline, path como argumento [verificado 0.116.1]

`'contenido' | save out.txt` ✓. Invertir el orden (`out.txt | save 'contenido'`) crea
SILENCIOSAMENTE un archivo cuyo nombre es el contenido. Verificar el orden al escribir.

## Errores y edge cases verificados

- `job send` a id inexistente → error "Job 999 not found" [verificado].
- `str join` requiere lista de strings; sobre un range falla en PARSE time.
  Idioma correcto: `1..3 | each {|i| $i | into string } | str join ','` [verificado].
- Claves de record con espacios: `{"mi clave": 7}` y acceso `$r."mi clave"` [verificado].
- `group-by` devuelve record cuyas claves son STRINGS de los valores [verificado].
- `split column` genera columnas `column0, column1...` (renombrar luego si hace falta) [verificado].
- Duraciones se suman: `5sec + 1sec` → `6sec` [verificado].
- Spread en listas: `[1 2 ...$resto]` [verificado].
- `reduce -f <inicial>` para fold con acumulador [verificado].
- `uniq-by` conserva la primera aparición por clave [verificado].

## run-external and external flags [verified 0.116.1]

`run-external $BIN query X --k 1` does NOT compile: Nu parses `--k` as a flag OF
`run-external` (parse error `unknown_flag`). External flags go via spread:
`run-external $BIN ...["query", X, "--k", "1"]`. Same law [verified 0.116.1,
13/11]: `run-external $nu0117 "--version"` — flag-like args ALWAYS quoted
(variable or quoted string; the bare form parses as the builtin's own flag).

## A parenthesized pipeline as command head takes no arguments [verified 0.116.1, 13/11]

`($bin | path join nu) --version` is a parse error ("expected operator"): an `(...)`
as the head cannot take arguments. For a computed binary path:
`run-external $nu "--version"` (with the flag quoted, see the previous section).

## `nu` is a builtin variable [verified 0.116.1, 13/11]

`let nu = ...` = parse error `name_is_builtin_var` (`$nu` exists). Name it
`nu0117`, `nu_bin`, etc.

## `get` rest args swallow comparisons [verified 0.117.0, 13/11]

`get 0.auto_kill == true` → "column '==' is missing": `get` (rest args) claims
`==` and `true` as cell paths. Wrap in parens BEFORE comparing:
`(job list | where id == $j | get 0.auto_kill) == true`.

## `save --append` writes the string AS-IS — no trailing newline [verified 0.117.0, 13/11]

Successive `"line" | save --append f` calls GLUE into one line unless each
string carries its own `"\n"` (measured: a gitignore pattern ended up
commented out — appended straight onto the comment's line). Append with
`$"($line)\n"` or build the whole block and save once.

## `path type` returns null, and `null != ""` is TRUE [verified 0.117.0, 13/11]

`'/nonexistent' | path type` is null — NOT "". An existence check written as
`($p | path type) != ""` is TRUE for every MISSING path (a false-positive
machine: the old polling `wait-for-path` returned true instantly, always —
latent, no callers). Correct checks: `== null` for "anything exists",
`== "file"` / `== "dir"` for a specific type (the deploy's arming wait was
already immune by using `== "file"`).

## A bare word in expression position is a COMMAND CALL [verified 0.116.1, 13/11]

`let e: string = /bin/echo` does NOT bind the path string — it RUNS `/bin/echo`
with no arguments and binds the captured stdout. echo prints one newline and
captured external output has the trailing newline trimmed, so `$e == ""`
(looked like a "magic empty string"; it was a real execution). A bare path to a
real tool EXECUTES it: `let rg: string = /Applications/.../rg` ran rg with NO
arguments → rg exit 2 → the script died AT THE LET LINE, before any other
statement (a script that "fails before printing anything" may be executing a
bare binding). Probes: `/bin/echo hi` bare as a statement prints `hi`;
`let x = (/bin/echo hi)` → x = "hi" (len 2, newline trimmed). Elements INSIDE
list literals are VALUES, not calls: `let d: list<string> = [/some/dir]` keeps
the path strings intact. LAW: quote every path bound in `let`/`const`/`mut`;
bare words are for command calls only.

## Exports de scripts con shebang

Un script `.nu` con `def main` ejecuta main con los argv; sin main, ejecuta el archivo
top-to-bottom. `nu --stdin`, `nu -c`, `nu script.nu` son las tres entradas.

## complete vs command-not-found; spread de strings; firmas tipadas con dientes [verificado 0.116.1]

Tres casos borde confirmados en vivo el 12/11/2026 construyendo un build script tipado
(`~/Projects/cv/build.nu`):

- `do { ^cmd } | complete` NO captura command-not-found: levanta
  `nu::shell::external_command`. Para sondear si un binario existe sin morir:
  `try { run-external 'cmd' '--version' | complete } catch {|err| {exit_code: 127, stdout: '', stderr: $err.msg} }`.
- **Spread de un string = "Not a list"**: `run-external $c.0 ...$c.1` explota cuando
  `$c.1` es un elemento string (el spread exige una lista real). Idioma correcto:
  `run-external $c.0 ...($c | skip 1)`.
- **Las firmas tipadas tienen dientes en la cola**: una def `nothing -> int` cuyo
  último statement es un helper `fail` tipado `nothing -> nothing` no compila
  (`expected int, but command outputs nothing`), y `error make` TAMPOCO unifica
  (probe: `def f []: nothing -> int { error make {...} }` = parse error
  `output_type_mismatch`). Estructurar la def para que todo camino produzca el valor
  prometido (sentinel + validación en el caller) en vez de confiar en un exit temprano.

## A script in the current directory is not a command [verified 0.117.0, 17/11]

`deploy-daemon.nu` typed bare fails with `Command not found ... refers to a file
that is not executable`, even when the file is `-rwxr-xr-x` and its shebang
resolves: Nushell does not search the current directory (`.` is not in PATH) and
the hint is misleading. Measured on /tmp with an executable `t.nu`: bare `t.nu`
→ exit 1; `./t.nu` → prints `hi`; `nu t.nu` → prints `hi`.

```nu
./script.nu       # requires +x and a valid shebang
nu script.nu      # explicit interpreter, no +x needed
source script.nu  # runs in the current scope (defs/env leak) — not for deploys
```


## Bare expressions print NOTHING through a `-c` driver — use `print` [verified 0.117.0, 17/11]

ZCode's Bash tool now runs Nu directly (no `nu -c` wrapper). A bare final
expression produces no captured output there: `"hello"` and
`(ls dir | length)` print nothing at all, while `print "hello"` arrives.
The same holds for `nu -c '<bare expression>'` in a script — the value is
produced but not rendered. Diagnostics from an EXTERNAL binary do arrive
(`^rg` prints its matches on stdout), so the trap only bites nu-native
expressions. Law: anything you need to SEE goes through `print` (or
`| to text | print`), and for a command whose stderr matters use
`do { ... } | complete` and print the record's fields.

```nu
"hello"                 # no output through the tool
(ls /tmp | length)       # no output either
print (ls /tmp | length) # prints the number
```

## No `str repeat`; `string * n` is unsupported [verified 0.117.0, 18/11]

`"  " | str repeat 3` fails at parse time with `nu::parser::extra_positional`
(the hint says `str` — there is no repeat subcommand), and `"  " * 3` fails with
`operator_unsupported_type` (`*` does not work on strings). A recursive renderer
threads the PAD string down the recursion instead of converting a depth into
padding:

```nu
const PAD: string = "  "
def render-node [value: any, pad: string] {
    # children receive $pad + $PAD; no repetition operator needed
}
```


## Literal parentheses inside a `$"..."` interpolation are COMMANDS [verified 0.117.0, 18/11]

A double-quoted interpolated string treats every `(` as a SUBEXPRESSION. Prose
parentheses therefore become command calls and the parse dies (or the string
silently loses its parens). Measured three times in one night:
`$"chunk skip=($skip): ($n) hallazgo(s)"` → `Command 's' not found`;
`$"sin secretos (tree): ($dir)"` → `Command 'tree' not found`;
`$"select count(*) from ($table)"` → `Command '*' not found`.

Law: inside `$"..."` write NO literal parens — spell the word (`working tree`,
`hallazgos`) or concatenate (`"select count(*) from " + $table`). A plain
non-interpolated `"..."` is fine; only `$"` parses subexpressions.

## `glob` does NOT expand `~`; the home constant is `$nu.home-dir` [verified 0.116.1, 19/11]

`glob "~/Downloads/**/*.dmg"` returns an EMPTY list silently — no error, just no
matches (tilde is treated as a literal directory name). `$nu.home-path` does not
exist either (`column 'home-path' is missing`); the constant is `$nu.home-dir`.
Working forms: `glob $"($env.HOME)/Downloads/**/*.dmg"` or
`glob ($nu.home-dir | path join "Downloads" "**" "*.dmg")`.

Same session, app-launch recipe: the builtin `open` READS files, so launching a
macOS app needs the external `^open "/Volumes/X volume/X.app"`; multi-step
"mount if needed + open" logic does not fit an `alias` (single command call on
the right side) — it needs a `def` in config.nu.
