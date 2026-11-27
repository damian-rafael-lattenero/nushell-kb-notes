# canon-map — the Canon's concepts in Nushell (the Mapping piece, plan §2)

One section per Canon concept, added rung by rung (`plan-denotational-engine`
U11–U25, the measured violation order). Each row carries: the Nushell
equivalent, an example that runs, the DIFFERENCE from Haskell, and the TRAP or
«gap». Everything cites the owner's `nushell-fp` (~/Projects/nushell-fp), which
is the executable reference for this map.

## `sum-product-types` — B06 (U11)

**Equivalent.** Nushell has no sum types, so the classic encoding: a **tagged
record** — a record with a literal `tag` field plus a uniform field shape, with
a type alias per shape. This is `nushell-fp/mods/types.nu`'s whole design
(`Opt` = `{tag: "some", value: a} | {tag: "none", value: null}`; `Res` similar
with ok/err), type-aliased at the top of that module and pinned by law tests.

```nu
# A closed taxonomy: three constructors, uniform shape, the tag decides.
def url [host: string]: nothing -> Res {
    {tag: 'ok', value: $host, error: null}
}
def refused [why: string]: nothing -> Res {
    {tag: 'err', value: null, error: $why}
}
def speak [r: Res]: Res -> string {
    match $r.tag {
        'ok' => $"live: ($r.value)",
        'err' => $"refused: ($r.error)",
    }
}
```

**Difference.** Haskell's ADT is a compiler-checked closed set with
exhaustiveness; nushell's tagged record is a DISCIPLINE — the compiler sees a
plain record, so the laws (uniform shape, tag decides, every constructor fills
every field) are enforced by convention plus `nushell-fp`'s tests, not by the
parser. Dispatch is `match` on the tag string, and the compiler cannot prove
the arms cover everything.

**Trap.** The un-tagged record: a plain record and a tagged one are the same
TYPE to nushell, so a payload that skips the constructor lands in `match` with
no arm and the dispatch returns nothing. The law that prevents it: parse ONCE
at the boundary into the tagged shape — a value that cannot be parsed becomes
an `err` constructor, never a raw record.

**Gap.** No exhaustiveness proof: adding a new tag without a `match` arm
compiles and returns nothing. The mitigation is the fleet's census tests
(dispatch helpers in `nushell-fp` are tested against every constructor).

Sources: `~/Projects/nushell-fp/mods/types.nu` (the Opt/Res tagged records,
laws test-pinned, verified live on 0.117.0 per its own header).

## `total-functions` — B21 (U12)

**Equivalent.** Totality in nushell is discipline over three named shapes:
total READERS (`get -o` + `default` — never a bare `get` on a column that may
be missing), total DISPATCH (a `match` whose arms cover every tag — the
compiler cannot prove it, the census tests do), and total EDGES (`complete`
for every external, `try/catch` for what is recoverable — an exit code is
never ignored). A partial read is the nushell `!!`.

```nu
# The total reader: any answer lands somewhere (the fleet's stoppedCountOf shape).
# `from json` on garbage returns the STRING itself (it does not error), and
# `describe` answers with the DETAILED shape, so the check is a prefix match.
def read-count [answer: string]: nothing -> int {
    let parsed: any = (try { $answer | from json } catch { null })
    if not (($parsed | describe) | str starts-with 'record') { return 0 }
    $parsed | get -o stopped | default [] | length
}
```

**Difference.** Haskell's compiler flags partial patterns; nushell has no
static phase at all — a missing match arm returns nothing SILENTLY (the
silence is the bug), and only the tests prove the dispatch covers every tag.

**Trap.** `math sum` on empty input RAISES, it does not return null (measured
27/11, KB traps #20): a pipeline that assumes non-empty is the nushell force
unwrap. Guard with `is-empty` before any fold — and remember `from json` on
garbage does NOT error either (it returns the string; the traps note has it).

**Gap.** No exhaustiveness proof exists at any phase; the mitigation is the
fleet's census tests over every constructor.

Sources: `nushell-kb/notes/traps-scripts-test-campaign-2026-11-24.md` (from
json on garbage, the silent-return trap), traps #20 (`math sum` raises on
empty, verified 0.117.0), `nushell-fp` census tests.
