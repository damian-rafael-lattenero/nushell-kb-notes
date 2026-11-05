# Funciones (custom commands), closures y módulos

## def básico con tipos, defaults y flags

```nu
def greet [
    name: string = "mundo"      # parámetro posicional con default
    --loud (-l)                 # flag booleana con short
    --delay: duration = 0sec    # flag con valor tipado
    --times: int = 1            # flag con valor
    ...rest: string             # resto variádico
] {
    let msg = $"Hola ($name)"
    if $loud { print ($msg | str upcase) } else { print $msg }
}
greet nushell --loud --times 2
```

- Los params van entre `[ ]`, el body entre `{ }`. Sin comas entre params.
- El último posicional puede recibir el input del pipeline si se declara su tipo de
  entrada: `def doble []: int -> int { $in * 2 }` — `$in` es el input del pipeline.

## def --env: comando que modifica el entorno del caller

```nu
def --env cdp [target: string] { cd $target; $env.OLD_PWD = $env.PWD }
```

Sin `--env`, un comando no puede cambiar `$env`/cwd del llamador (su entorno es una copia).

## def --wrapped y extern: envolver externals sin parseo de flags

Para wrappers de comandos externos (los flags pasan intactos, sin interpretarlos como
flags del wrapper):

```nu
def --wrapped ll [...rest] { ls -la ...$rest }
extern "git commit" []
```

## alias vs def

`alias ll = ls -la` (no acepta params extra; para eso, `def`). Los alias se expanden
en parse time; los `def` son commands con firma tipada (mejores completions y errors).

## Closures: captura por valor al CREARSE [verificado 0.116.1]

```nu
let n = 5
let c = {|v| $n + $v }
let n = 10
do $c 1   # => 6 (capturó n=5; el rebind posterior NO afecta)
```

Sintaxis de closure: `{ |x, y| ... }`. Sin params: `{|| ...}`.
`do $c arg` ejecuta; `do { ... } | complete` captura exit_code/stdout/stderr.

Una `def` NO captura variables externas (cierra sobre nada); para comportamientos con
estado del entorno usar params, `--env`, o closures.

## Módulos

```nu
# módulo mod.nu
export def main [] { 'default' }
export def helper [] { 'h' }
export-env { $env.MY_MOD = true }
```

```nu
use mod.nu            # namespace: mod main, mod helper
use mod.nu helper     # importar solo helper
source mod.nu         # inyectar todo al top-level (como si estuviera en el archivo)
overlay use mod.nu    # overlay activable/desactivable
```

`export def main` define el "comando por defecto" del módulo.

## Scripts y entrypoint

```nu
#!/usr/bin/env nu
def main [file: string = "out.txt", --verbose] {
    if $verbose { print $"escribiendo ($file)" }
    'contenido' | save $file
}
```

- `nu script.nu datos.txt --verbose` llama `main` con esos args.
- `nu -c 'comando'` ejecuta un snippet (los jobs pendientes mueren al salir).
- `const` se evalúa en parse time (usable en `source`, paths de config); `let` en runtime;
  `mut` mutable (evitar: preferir pipeline puro).

## if / match son EXPRESIONES

```nu
let x = if $cond { 1 } else { 2 }
let y = match $v { 1 => 'uno', 2 => 'dos', _ => 'otro' }  # [verificado 0.116.1]
```
