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
