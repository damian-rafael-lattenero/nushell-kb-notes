# Functions (custom commands), closures and modules

## basic def with types, defaults and flags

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

- Params go between `[ ]`, the body between `{ }`. No commas between params.
- The last positional can receive the pipeline input if its input type is
  declared: `def doble []: int -> int { $in * 2 }` — `$in` is the pipeline input.

## def --env: a command that modifies the caller's environment

```nu
def --env cdp [target: string] { cd $target; $env.OLD_PWD = $env.PWD }
```

Without `--env`, a command cannot change the caller's `$env`/cwd (its environment is a copy).

## def --wrapped and extern: wrapping externals without flag parsing

For wrappers of external commands (flags pass through intact, without being interpreted as
flags of the wrapper):

```nu
def --wrapped ll [...rest] { ls -la ...$rest }
extern "git commit" []
```

## alias vs def

`alias ll = ls -la` (does not accept extra params; for that, `def`). Aliases are expanded
at parse time; `def`s are commands with a typed signature (better completions and errors).

## Closures: capture by value upon CREATION [verified 0.116.1]

```nu
let n = 5
let c = {|v| $n + $v }
let n = 10
do $c 1   # => 6 (capturó n=5; el rebind posterior NO afecta)
```

Closure syntax: `{ |x, y| ... }`. Without params: `{|| ...}`.
`do $c arg` executes it; `do { ... } | complete` captures exit_code/stdout/stderr.

A `def` does NOT capture external variables (it closes over nothing); for behaviors with
state from the environment, use params, `--env`, or closures.

## Modules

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

`export def main` defines the module's "default command".

## Scripts and entrypoint

```nu
#!/usr/bin/env nu
def main [file: string = "out.txt", --verbose] {
    if $verbose { print $"escribiendo ($file)" }
    'contenido' | save $file
}
```

- `nu script.nu datos.txt --verbose` calls `main` with those args.
- `nu -c 'comando'` runs a snippet (pending jobs die on exit).
- `const` is evaluated at parse time (usable in `source`, config paths); `let` at runtime;
  `mut` is mutable (avoid it: prefer a pure pipeline).

## if / match are EXPRESSIONS

```nu
let x = if $cond { 1 } else { 2 }
let y = match $v { 1 => 'uno', 2 => 'dos', _ => 'otro' }  # [verificado 0.116.1]
```
