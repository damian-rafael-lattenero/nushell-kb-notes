# std-rfc inventory — the candidate stdlib (gap law, level 2)

Source: nushell.sh/book/standard_library.html + live use — verified 2026-11-14
on 0.117.0 (`use std-rfc/iter recurse` works locally).

## Why this note exists

The nushell-fp gap law ("never wrap builtins") checked BUILTINS only.
std-rfc is the second shelf: candidate standard modules, shipped with
nushell, importable as `use std-rfc/<mod> ...`. Before building ANY
iterator/path/kv/date utility, check this list first — building what std-rfc
already has is the same law violation as wrapping `each`.

## The modules (0.117)

- `std-rfc/iter` — iterator toolkit: `iter map`, `iter filter`, `iter find`,
  `recurse` (jq's `..` — every descendant with its cell path), `iter window`,
  `iter zip-with` variants... THE closest relative to nushell-fp's list.nu.
- `std-rfc/conversions` — extra conversion helpers.
- `std-rfc/date` — date helpers beyond the builtins.
- `std-rfc/kv` — key-value store utilities (kv set with closures etc).
- `std-rfc/path` — extra path operations.
- `std-rfc/pb` — progress bars (OSC 9;4) for long terminal work.
- `std-rfc/random` — extra random generators (relevant to prop.nu's
  generators — check before hand-rolling dice logic).
- `std-rfc/clip` — clipboard (in discussion, 14976).

## The law extension

Gap check order before writing any .nu utility:
1. builtin? (`scope commands`, the each/where/reduce/zip family)
2. std-rfc module? (this list — `use std-rfc/iter` etc.)
3. nushell-fp? (~/Projects/nushell-fp README index)
4. THEN minimal new code → nushell-fp mods/ with tests + README row.

Caveat: std-rfc is candidate-quality — API may shift between versions;
for anything load-bearing prefer a thin nushell-fp wrapper that owns its
own semantics (and pin the behavior with tests), rather than reaching
deep into std-rfc internals from production scripts.
