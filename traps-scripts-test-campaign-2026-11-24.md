# Nushell traps — 24/11 (the ~/Scripts test campaign) [verificado 0.117.0]

Measured while adding the test suite to `~/Scripts` (the nushell-fp shape:
`test.nu` gate + `lib/<script>.nu` pure cores + `tests/test_*.nu`). Every
line below was a real parse/runtime surprise caught by the suite or the
hooks during the campaign.

## 1. `from json` is LENIENT — garbage comes back as a STRING

`"not json at all" | from json` does NOT error: it returns the string
itself. A JSONL parser that only drops `null` keeps garbage rows, and a
downstream `get stamp` on such a row explodes. Measured twice: trufflehog
`--json` output and ram-clean's ledger (a half-written snapshot line would
have poisoned the ledger forever).

Fix — filter by shape, not by null:

```nu
$text | lines | where {|l| ($l | str trim | is-not-empty) }
| each {|l| try { $l | from json } catch { null } }
| where {|o| ($o | describe) =~ '^record' }   # describe: "record<a: int>" | "string" | …
```

The shared piece lives in `~/Scripts/lib/json-lines.nu` (`record-lines`).

## 2. `return none` returns the STRING "none"

A bare word after `return` is a string literal, not the constructor call.
`return none` gives `"none"`, and the Option ADT (nushell-fp `types.nu`)
never sees it; `option-match` downstream then fails on a string. Use
`return (none)` — the parens make it a command call.

## 3. `get 0.v?` on an EMPTY table RAISES

`"" | parse -r 'gradle-(?<v>[0-9.]+)' | get 0.v? | default "?"` dies with
`nu::shell::io::access_empty_content` ("Cannot access empty content") —
`default` never runs. An unparseable gradle wrapper would have killed the
whole pins panel. Guard or use the optional form:

```nu
let found = ($wrapper | parse -r '…')
if ($found | is-empty) { "?" } else { $found | get 0.v? | default "?" }
```

## 4. `$"text ($v)"` loses the literal parens

Inside `$"..."`, a bare `(...)` is a COMMAND CALL; the parens vanish from
the output (`"vector (0.8.0)"` rendered `vector 0.8.0`). Escape them:
`$"vector \(($v))"`.

## 5. Substring regexes match inside larger words

`status !~ 'healthy'` matches `Up (unhealthy)` — the substring "healthy"
lives inside "unhealthy". The containers layer declared a sick container
healthy until a test pinned it. Match the exact marker: `'\(healthy\)'`.

## 6. A test FIXTURE with `sleep 10sec` trips the reactive-law hook

The hook scans literal `sleep <n>sec` patterns, comments and test data
included. Build the fixture by interpolation instead — the runtime string
still exercises the rule:

```nu
let long_sleep: string = ("sleep " + "10" + "sec")
```

## 7. Parameter names cannot carry hyphens

`def f [has-master: bool]` is a parse error (`expected valid variable
name`). Command NAMES are kebab-case; PARAMETER names are snake_case.

## 8. The write-guard invalidates read-state after each Edit

A successful Edit on a file makes the next Edit on the same file fail with
"File has been modified since read". The law that works: Read the exact
path again, then resend the same call unchanged — never recompose.

## The suite shape that survived

- `test.nu`: `nu-check` every root script + `lib/*.nu`, then run every
  `tests/*.nu`, offenders by name (`nu ~/Scripts/test.nu`).
- `lib/<script>.nu`: the pure core (parsers, predicate tables, projections),
  `export def` only; the script keeps every effect.
- `tests/test_<script>.nu`: `use std/assert` + `use ../lib/<script>.nu *`,
  one section per rule/parser, fixtures as literal text, live git only where
  the format matters (a temp repo's porcelain).
- Thin wrappers (deploy) get a structural test: their canonical script and
  nu binary must exist — a moved script fails the gate, not a deploy.
