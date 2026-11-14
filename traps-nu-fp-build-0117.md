# Traps found building nu-fp on 0.117.0

All verified in vivo while building `~/Projects/nu-fp` (2026-11-14). Tag: [verificado 0.117.0]

## std assert import form

`use std assert` (space) resolves `assert` to the bool-condition command and
`assert equal` FAILS to parse ("expected bool"). The working form is the
module import with subcommands intact:

```nu
use std/assert
assert equal (1) (1)   # ok
```

`use std/assert *` breaks subcommand dispatch the same way as the space form.

## `append` splices list arguments

`[1] | append [2 3]` → `[1, 2, 3]` — a list arg is concatenated, not added as
one element. To append a list AS a single element, wrap it: `append [$it]`
(scalars are unaffected: `append [x]` == `append x`). This silently corrupts
folds that accumulate heterogeneous items.

## String values do not glob-expand in `ls`

`ls ($root | path join mods '*.nu')` errors with `DoNotExpand` — a `*`
inside a computed string VALUE is treated as a literal path. Use the `glob`
command, which takes a string pattern and expands it:

```nu
glob ($root | path join mods '*.nu')
```

(A literal glob in source, `ls mods/*.nu`, still expands — the trap is only
for runtime-built strings.)

## Bare negative literals parse as flags

`assert equal (do $f 100) -90` → "unknown flag -9/-90". A bare negative
number at argument position is parsed as a flag. Parenthesize it: `(-90)`.

## Known law re-hit: annotated closures vs builtins

`each {|x: string| ...}` is still a parse error ("parameter needs to be
'any'") — the annotation law only ever applies to `do {|x: string| ...}`
literals and custom-command closure params, never to builtin call sites.
