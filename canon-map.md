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

## `immutable-data` — B02 (U13)

**Equivalent.** Nushell's rebindable slot is `mut` — and the language itself
pushes you off it: a closure captures the VALUE, not your binding, so the
classic accumulator dies (`mut total = 0; [1 2 3] | each {|x| $total += $x}`
does not accumulate). The pipeline IS the immutability: `reduce` carries the
intermediate values, `math sum` folds the numbers, and every update produces
a new record via `merge`/`update` while the old one stays valid.

```nu
# The accumulator WITHOUT a slot: reduce carries the intermediates.
def totalize [rows: table<n: int>]: nothing -> int {
    $rows | reduce --fold 0 {|row, acc| $acc + $row.n }
}

# The update WITHOUT a slot: the old record stays valid.
let cfg = {host: 'a', port: 1}
let opened = ($cfg | update port 2)
# $cfg is still {host: 'a', port: 1} — nothing mutated.
```

**Difference.** Haskell has no rebinding; nushell has `mut` but the closures
refuse to share it, so the practical immutability is pipeline-shaped: the
data flows, nothing in the middle writes back. Where a real slot is needed
(launchd loops, watchdogs), the house law sends it to the EDGES — a script's
top level, never inside a pipeline or a mod's core.

**Trap.** The closure trap above: three lines of `mut` + `each` that silently
produce nothing — the beginner's bug and the reason `reduce` exists. And the
edge trap: `mut` at a script's top level that survives into helper calls is
the nushell version of the Kotlin var-in-main.

**Gap.** No deep immutability: `update` on a nested structure rebuilds the
path you touch; the cost result (immutability is cheap for everyday shapes)
holds here too per the Okasaki note.

Sources: verified live on 0.117.0 for this row (reduce --fold, update
non-mutation); `fp-kb/notes/okasaki-persistence-in-one-paragraph.md`; the
nushell-fp mods themselves, which carry no `mut` in their cores.

## `maybe-either` — B07 (U14)

**Equivalent.** Nushell's absence IS `null` — the Option exists at the value
level, and the optional reads (`get -o`, `default`, `?` cell paths) are the
binds. The violation is the EMPTY STRING standing where `null` belongs: `''`
is a VALUE (a title that is empty), `null` is the ABSENCE (no title at all),
and `is-empty` conflates them — `'' | is-empty` and `null | is-empty` both
answer true, so a sentinel of `''` erases the question the type could ask.

```nu
# The law: absence stays null; '' means an empty VALUE, on purpose.
def pick [row: record]: nothing -> any {
    $row | get -o title | default null   # stays null when missing — never ''
}
def speak [title: any]: nothing -> string {
    match ($title | describe) {
        'nothing' => 'untitled',            # the absence, asked by type
        _ => $"($title)"                    # the value, empty or not
    }
}
```

**Difference.** Haskell's `Maybe` forces the ask (exhaustive construction);
nushell's null is silent — nothing forces a consumer to distinguish `null`
from `''`, so the discipline is: absence is null, values are values, and the
shape check (`describe`) is the only honest way to ask which one you hold.

**Trap.** `is-empty` answers true for BOTH `''` and `null` — a guard on it
cannot tell a deliberately empty title from a missing one. And the elvis
equivalent, `default ''`, is the sentinel factory: default to `null` (or not
at all) at the value level; render '' only at the display edge.

**Gap.** No compiler anywhere asks the question for you; the Opt tagged
record (nushell-fp types.nu) carries absence through generic pipelines when
the value itself could legitimately be null.

Sources: verified live on 0.117.0 for this row (describe on nothing answers
'nothing'; get -o + default null); `nushell-fp/mods/types.nu` (the Opt
carrier); the Kotlin census of 27/11 that kept this concept out of the gate
(7 id-anchored sites, 3 true offenders — the tree decides, not a regex).

## `io-effects-edge` — B20 (U15): errors as values at the edge

**Equivalent.** Nushell's edge discipline is two shapes: every EXTERNAL run
answered by a `complete` record (`{stdout, stderr, exit_code}` — the exit
code is a VALUE the script decides on, never ignored), and every recoverable
failure a `try/catch` whose `catch` carries the error record. Both are
errors-as-values — nushell has no throw channel of its own to launder, so
the discipline is: the edge answers a record, the core folds records.

```nu
# The completed edge: the exit code is a value, the decision is yours.
def probe [cmd: string]: nothing -> record {
    let res = (do { ^nu -c $cmd } | complete)
    if ($res.exit_code == 0) { {tag: 'ok', value: $res.stdout, error: null} } else {
        {tag: 'err', value: null, error: ($res.stderr | str substring 0..160)}
    }
}
```

**Difference.** Kotlin's danger is a HIDDEN channel (cancellation wearing an
exception's clothes); nushell's is an IGNORED channel — an external's exit
code thrown away, stderr swallowed. `complete` makes the channel explicit;
the trap is the pipeline that lets a failed external's zero rows flow on as
if nothing happened.

**Trap.** `complete` captures nonzero exits but NOT command-not-found raises
(the KB's own trap list): the missing binary is a different channel — wrap
the `complete` itself in try/catch when the binary may not exist. And `do {
^... } | complete` needs the braces: `complete` works only on external
commands, never bare pipelines.

**Gap.** No cancellation channel exists (jobs die with the script) — the
one-channel problem Kotlin fights is absent here; the discipline is purely
"answer the record".

Sources: verified live on 0.117.0 (complete records, the missing-binary
raise); `nushell-kb/notes/nu-traps-2026-11-26.md` trap #13 (gh's ANSI paint
through pipes — the same edge family); the Kotlin census of 27/11 (0
laundering sites — the audit's fixes held).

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
