# jq → nushell lens dictionary

Source: jq 1.8 manual (jqlang.org/manual) — ten years of mature JSON-lens
idioms, mapped 2026-11-14 to nushell builtins + nushell-fp (mods/json.nu).
Use it to translate jq habits (yours or from the web) into idiomatic nu.

| jq idiom | what it does | nushell equivalent |
|---|---|---|
| `.a.b.c` | nested access | `.a.b.c` (cell path) |
| `.a?` | soft access, null on miss | `get -o a` |
| `getpath(["a","b"])` | RUNTIME path access | `get-in [a b] default` (nushell-fp) |
| `setpath(["a","b"]; v)` | write at path, creating levels | `set-in [a b] v` (nushell-fp) |
| `.a = v` / `.a \|= f` | assign / update-in-place | `upsert a v` / `update-in [a] f` (nushell-fp for runtime paths) |
| `to_entries` | object → [{key, value}] | `transpose` or `items` |
| `from_entries` | [{key, value}] → object | `transpose -r -d` (from a key/value table) |
| `paths` | all paths to leaves | `recurse` (std-rfc/iter; gives path + item) |
| `del(.a)` | remove a key | `reject a` |
| `select(cond)` | keep matching | `where` |
| `map(f)` | transform each | `each f` |
| `reduce` | fold with accumulator | `reduce --fold` (it, acc order!) |
| `foreach` | fold that EMITS each step | `scanl` (nushell-fp — inclusive prefix) |
| `*` (object multiply) | DEEP merge, right-wins leaves | `merge deep` (0.117 builtin) |
| `//` | alternative/default operator | `default` / `get-in` with default |
| `.. \| select(t)` | deep search | `recurse \| where` |
| `tostream/getstream` | leaf streams | flatten-keys (nushell-fp, dotted strings) |
| `limit(n; .)` | first n | `first n` |
| `until(cond; update)` | iterate to fixpoint | `unfold` (nushell-fp — the anamorphism) |
| `env.X` / `$ARGS` | env/args | `$env.X` / `def main [...args]` |

## The two jq lessons worth stealing

1. **Path expressions are first-class values** (getpath/setpath/paths).
   nushell's cell paths are literal-only — that gap is exactly why
   nushell-fp's json.nu exists (runtime `list` paths). When jq solutions
   feel natural as path algebra, map them onto get-in/set-in/update-in.
2. **`reduce` vs `foreach`** is the fold vs scan distinction — jq needed a
   separate construct because reduce only yields the final value; scanl is
   the same fix (running totals as you fold).
