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

## `pure-function` — B01 (U16, rung 6)

**Equivalent.** A pure command is a closure that touches nothing but its
arguments and returns a value — no `$env` writes, no file reads, no `mut`
outside its own scope. The nushell-fp cores ARE this: every mod's `def` reads
its input, answers its output, and the effects live in the scripts that call
them.

```nu
# Pure: the answer depends on the input alone.
def initials [name: string]: nothing -> string {
    $name | split row ' ' | each {|w| ($w | str substring 0..1 | str uppercase) } | str join ''
}
```

**Difference.** Haskell's type system refuses a lie; nushell's signatures
annotate types but not effects — the discipline is structural (a pure core
inside mods, effects at script edges, the house layout since the hub move).

**Trap.** The ambient read: `$env.PWD` or a global inside a def makes the
answer depend on where it ran — pass the path as a parameter instead.

**Gap.** No effect marker in the signature; the census tests and the mod
layout carry it.

## `first-class-functions` — B03 (U16, rung 7)

**Equivalent.** Closures are first-class: stored in records, passed to
`each`/`where`/`reduce`, returned from defs. The dispatch-table pattern IS
first-class functions — rows whose payload fields are closures, picked and
called by the winner (the fleet's priority tables).

```nu
let steps = [{name: trim, f: {|s| $s | str trim}}, {name: upcase, f: {|s| $s | str upcase}}]
$steps | reduce --fold '  hi ' {|step, acc| ($step.f)($acc) }
```

**Difference.** Haskell's functions are opaque machine values; nushell's
closures capture their ENVIRONMENT by value at creation — a closure built in
a loop sees the loop's value, not the variable (measured: the mut-accumulator
refuses exactly for this reason).

**Trap.** The table-payload eager evaluation (the defer law, fp-kb): a
dispatch table's payload fields evaluate at CONSTRUCTION — a payload closure
is a thunk, built but not called until selected; a bare expression in a row
runs even if the row never wins.

**Gap.** No function type syntax beyond `closure`; the signature says
`closure` and that is the whole type.

## `currying` — B04 (U16, rung 8)

**Equivalent.** No currying: a def takes a parameter list. Partial
application is a hand-written single-parameter closure over the rest:

```nu
def rate [currency: string]: nothing -> closure {
    {|cents| $"($cents) minor of ($currency)" }
}
let rate_eur = (rate 'EUR')
do $rate_eur 100
```

**Difference.** Haskell curries by default; nushell's `def` is a tuple —
partial application is a closure you write on purpose (and `do` calls it).

**Trap.** The closure over a `mut`: the captured value freezes at creation —
the partial application that should track a changing slot silently keeps the
old value.

**Gap.** No sugar; single-parameter closures are the idiom.

## `composition` — B05 (U16, rung 9)

**Equivalent.** The pipeline IS the composition operator — nushell's whole
grammar composes left-to-right, and the fleet's cores are pipeline-shaped
(parse → where → reduce) rather than nested calls.

```nu
$rows | where recent | each {|r| $r.name } | first 3
```

**Difference.** Haskell composes with `.` (backwards, point-free); nushell
composes with `|` (forwards, each stage a visible step) — the same graph with
the arrow drawn the other way.

**Trap.** The inside-out read of `f (g x)`: nushell's parens are
subexpressions, so `(g x) | f` and `g x | f` differ only in grouping — the
pipeline form stays the idiom, and the interpolation-paren trap (a prose
paren inside `$"..."` is a command call) is composition's sharpest edge.

**Gap.** None: the pipeline is native composition.

## `pattern-matching` — B08 (U16, rung 10)

**Equivalent.** `match` on a value with literal arms — over a tagged
record's `tag` (B06's dispatch) or over `describe`'s shape (B07's probe).
Nushell's match binds no patterns: arms are literals, so structural
questions go through destructuring or shape checks first.

```nu
match $r.tag {
    'ok' => $"value: ($r.value)",
    'err' => $"refused: ($r.error)",
}
```

**Difference.** Haskell's `case` deconstructs (`Just (x:xs)`) and the
compiler proves coverage; nushell's `match` compares against literal values,
and a missing arm answers NOTHING (the silence is the bug — the census tests
are the only coverage proof).

**Trap.** The catch-all habit: `_ =>` in every match is the else-branch of
B06's Kotlin law in reverse — it silences the next tag you add. Arms stay
explicit; the census test fails loudly instead.

**Gap.** No structural patterns, no exhaustiveness proof — the discipline is
the uniform-shape law plus the census.

Sources: verified live on 0.117.0 across the rung examples; the nushell-fp
mods (the pure cores), the priority-table pattern (fp-kb's defer law for the
eager-payload trap).

## `recursion-folds` — B09 (U17, rung 11)

**Equivalent.** `reduce` is the fold — left-to-right, the accumulator carried
by the pipeline; `math sum`/`math max` are the folds whose combining step has
a name. Recursion survives where the shape is a tree (a JSON path walk), not
a list.

```nu
# The left fold: order matters — the accumulator flows down the list.
[1 2 3] | reduce --fold 1 {|x, acc| $acc * $x }   # 6: the product
```

**Difference.** Haskell's `foldr` can stop early on infinite lists; nushell's
`reduce` consumes the whole list — no laziness, the list is a value.

**Trap.** The empty list: `reduce` without `--fold` raises on empty input
(the math-sum trap, B21's row); the `--fold` identity makes totality.

**Gap.** No right fold — reverse first when the order truly matters.

## `type-classes` — B10 (U17, rung 12)

**Equivalent.** No typeclasses: the nearest shape is the INSTANCE AS RECORD —
a record of closures playing the interface, passed explicitly (the
dispatch-table pattern, rung 7's law).

```nu
# The codec "instance": methods as closure fields, the record passed by hand.
let row_codec = {
    encode: {|row| $row | to json -r },
    decode: {|s| $s | from json },
}
```

**Difference.** Haskell's instances are global and coherent; nushell's
"instances" are values — two codec records for one shape can disagree, so the
law test travels WITH the record.

**Trap.** The fake instance: a record with the right field NAMES and wrong
behavior — the shape check (describe) cannot catch it; only the law test can.

**Gap.** No constrained generics at all — a `closure` parameter type is the
whole contract.

## `functor` — B11 (U17, rung 13)

**Equivalent.** `option-map` in `nushell-fp/mods/types.nu` — the
structure-preserving map over the Opt tagged record, with the functor laws
TEST-PINNED in that module (identity, composition — the module header says
so, mirroring kap's LAWS.md).

```nu
# The hand-rolled functor over a list of rows (map preserves the shape):
$variants | each {|v| $v | update status 'done' }   # same length, new rows
```

**Difference.** Haskell's `fmap` is one function for every functor (the class
abstraction); nushell maps per shape — `each` for lists, `option-map` for
Opt — the abstraction is by convention and by law tests, not by one
signature.

**Trap.** The shape-changing map: `each` that filters inside (returning
nothing for some elements) breaks the functor laws — map answers the SAME
shape or it is not map.

**Gap.** No polymorphic `map` across shapes; each carries its own.

## `applicative` — B12 (U17, rung 14)

**Equivalent.** `option-ap` and `traverse-option` in types.nu — the
INDEPENDENT combination, all-or-nothing over Options. The module's own
ruling: VALIDATED is applicative-only BY DESIGN — error accumulation is not a
monad (mirroring kap).

```nu
# The traverse: every row parsed or NOTHING lands (all-or-nothing).
$rows | each {|r| parse-tag $r.wire } | traverse-option
```

**Difference.** Haskell's applicative generalizes over every functor with a
lifted apply; nushell's applicative lives in the types.nu operators over Opt
— per shape again.

**Trap.** Reaching for `option-bind` when the pieces are independent: the
bind short-circuits and hides later errors — `traverse-option` collects
them all-or-nothing, which is the honest answer for a form.

**Gap.** No error-ACCUMULATING validated (the fleet's nushell shape is
all-or-nothing Option; accumulation stays in Kotlin's kap).

## `monad` — B13 (U17, rung 15)

**Equivalent.** `option-bind` and `fold-result` in types.nu — the dependent
chain: the next shape decided by the previous value. The laws are
test-pinned in the same module (left/right identity, associativity —
mirroring kap's LAWS.md).

```nu
# The dependent chain: each step's tag decides whether the next runs.
load-user $sid | option-bind {|u| load-profile $u.id } | option-bind {|p| render $p }
```

**Difference.** Haskell's do-notation flattens the ladder; nushell's chain is
the ladder — and the same direct-style law applies: extract named steps
instead of nesting binds.

**Trap.** The bind-for-everything habit (B12's trap from the other side):
dependent and independent shapes need different operators, and the wrong one
hides errors or loses accumulation.

**Gap.** No do-notation; the chains are read by their lines.

Sources: `~/Projects/kap/LAWS.md` (the executable laws), `nushell-fp/mods/types.nu`
(the twin implementations, law tests in-file), `fp-kb/notes/kap-abstractions.md`.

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

## `foldable-traversable` — B15 (U18, rung 16)

**Equivalent.** The traversal is the walk-with-a-verdict: every element runs
a fallible step, and the answer is all-or-nothing — `parse-all` over the
rows (rung 14's shape generalized). The collapse side is `reduce`/`math sum`
(B09's row).

```nu
# The traverse: every row parsed or NOTHING lands — the shape walked,
# the verdict carried.
$rows | each {|r| parse-tag $r.wire } | traverse-option
```

**Difference.** Haskell splits Foldable (collapse) from Traversable
(walk-with-effect); nushell walks with `each` and collapses with `reduce` —
the two roles on one grammar, told apart by what the step answers.

**Trap.** The walk that writes: an `each` whose closure saves a file is a
fold pretending to be a traversal — effects at the edges, the walk stays
pure.

**Gap.** No Traverse abstraction; the pattern is by convention per shape.

## `laziness` — B16 (U18, rung 17)

**Equivalent.** Nushell is strict — and the ISLAND is the closure: a thunk
built but not called until `do` touches it (the defer law's whole design),
`nushell-fp/mods/lazy.nu` carries the deferred-value pattern.

```nu
# The island: the expensive value is a promise until do touches it.
let verdict = {|rows| $rows | reduce --fold 0 {|r, acc| $acc + $r.n } }
let total = (do $verdict $rows)   # NOW it runs
```

**Difference.** Haskell defers EVERYTHING by default; nushell defers only
what you wrap in a closure — the promise is explicit, and so is the moment
it turns into a value.

**Trap.** The forgotten do: a thunk never called is a guard never run (the
U8 silent-skip bug's cousin) — the closure that must run needs its `do` at
the edge that owns the effect.

**Gap.** No pervasive laziness; `lazy.nu` is the one sanctioned island.

## `newtype` — B17 (U18, rung 18)

**Equivalent.** Nothing compiles-time distinct exists — the nearest is the
TAGGED RECORD as the discipline: `{tag: 'turn-id', value: ...}` makes the
kind visible at the value level, with wrap/unwrap functions as the only
doors.

```nu
def turn-id [v: string]: nothing -> record { {tag: 'turn-id', value: $v} }
def turn-id? [r: record]: nothing -> any { if ($r.tag == 'turn-id') { $r.value } else { null } }
```

**Difference.** Haskell's newtype is a distinct TYPE, compiler-checked;
nushell's tagged record is the same record shape as everything else — the
distinction is a convention the wrap functions enforce, and describe cannot
prove the kind.

**Trap.** The untagged escape: building the record by hand skips the
constructor's door — same trap as the un-tagged record (B06's row), one
level up.

**Gap.** REAL: no zero-cost distinctness; the compile-time protection is the
one thing the language cannot give, and the census tests police it.

## `higher-kinded-types` — B18 (U18, rung 19)

**Equivalent.** No generics beyond `list<T>`/`record` — abstracting over a
SHAPE (list vs Opt vs Res) is impossible; the instance-as-record pattern
plays the role: an operator table per shape, passed explicitly.

```nu
# The "map for Opt", as an instance record (per-shape, by hand):
let opt_functor = { map: {|fa, f| option-map $fa $f } }
```

**Difference.** Haskell abstracts `f` once (`Functor f`); nushell writes the
operators per shape — the abstraction ceiling is the language's whole type
system.

**Trap.** The stringly-typed shape dispatch: passing 'list'/'opt' as a
STRING parameter and branching on it — the shape belongs in the operators'
names, never in a parameter.

**Gap.** REAL and total; the fleet's answer is concrete operators per shape,
law-tested.

## `parametricity` — B19 (U18, rung 20)

**Equivalent.** The weakest form anywhere: a `closure` parameter type says
NOTHING about what it does — nushell has no parametric promises, only
SIGNATURE honesty: the parameter types state what enters, the output type
states what leaves, and the space between can do anything.

```nu
# The honest pick: the signature promises blindness the body keeps.
def pick [flag: bool, a: any, b: any]: nothing -> any { if $flag { $a } else { $b } }
# The moment the body inspects $a's shape, the any-typed signature lied.
```

**Difference.** Haskell's parametricity is a theorem the compiler proves;
nushell's `any` is an open door — the discipline is signature honesty
(concrete types over `any` wherever the shape is known), kept by the typing
hook and review.

**Trap.** The `any` habit: typing everything `any` to dodge the type checker
— the no-opaque-types law's exact opposite; the parameter type is the
documentation AND the promise.

**Gap.** TOTAL: no free theorems here; the tests are the only theorems.

Sources: kap's `traverseSettled` (the isolation law), `fp-kb/notes/defer-law-nu.md`
(the thunk discipline), Wadler's *Theorems for free!* (parametricity),
`nushell-fp/mods/lazy.nu` (the sanctioned laziness island).

## `semigroup-monoid` — B14 (U19, rung 21)

**Equivalent.** Nushell has no typeclasses either, so the monoid is the
classic dictionary: a RECORD of operations — `{empty, combine}` — and the
ready-made ones live in `nushell-fp/mods/algebra.nu` (verified live):

```nu
use nushell-fp/mods/algebra.nu
let sumM = (algebra monoid-sum)
[1 2 3 4 5] | algebra fold-map {|x| $x} $sumM      # 15
[] | algebra mconcat $sumM                          # 0 — the empty is the identity
```

identity and associativity both verified (`mconcat []` is `0`;
`(1⊕2)⊕3 == 1⊕(2⊕3)`). The laws are pinned in algebra.nu's tests,
mirroring kap's LAWS.md.

**Difference.** Haskell gives the classes plus Sum/Product newtypes;
nushell's numbers carry one combine, so duality needs records — and
`reduce` without `--fold` has NO identity, the half-monoid that raises on
empty (the completed-edge trap of rung 16).

**Trap.** The name says append, the operation is any associative combine
with an honest identity — and the nushell-specific version: `math sum`
raises on an EMPTY list (no identity), while the monoid's fold answers the
empty with `empty`, not an error.

**Gap.** No Sum/Product dual monoids; the laws run as tests, nothing more.

Sources: the Canon (`semigroup-monoid`), `nushell-fp/mods/algebra.nu` (the
dictionary encoding, verified 0.117.0), the Canon note's foldMap
equation, LYAH § Monoids.

## `laws-as-properties` — B22 (U19, rung 22)

**Equivalent.** A law is a Bool-valued function over GENERATED cases —
and nushell-fp already ships the harness: `prop.nu`'s `for-all` (seeded
generators — nushell's `random` is NOT seedable — shrink-lite, tagged
verdicts):

```nu
use nushell-fp/mods/prop.nu
prop for-all {|seed| prop gen-int $seed --min 0 --max 500 } {|x|
    (do $sumM.combine $sumM.empty $x) == $x
} --runs 100 --seed 19
# tag: ok · runs: 100 · seed: 19
```

Verified live: the monoid identity holds over 100 generated cases
(`tag: ok`), and the evil instance is caught by the property, not the
parser: `evil-fmap [1]` is `[1,1]`, not `[1]`.

**Difference.** QuickCheck generates FROM the types and shrinks; the
nushell form generates from explicit seeded generators (replay on
failure) and shrink-lite (empty, halves, tail).

**Trap.** The hand-picked law: a law tested only on chosen values has not
been tested; and comparing functions — laws between functions run
POINTWISE at generated arguments.

**Gap.** No type-driven generation: the generator is the input space,
written by hand.

Sources: the Canon (`laws-as-properties`), `nushell-fp/mods/prop.nu` (the
harness, verified 0.117.0), `fp-kb/notes/pbt-metamorphic-recipe.md`.

## `free-monad-tagless-final` — B23 (U19, rung 23)

**Equivalent.** The program as a VALUE: nushell's honest encoding is the
list of instruction records — no interpreter has touched it — and the
meaning arrives as a fold; two interpreters, one script:

```nu
let script = [{msg: hi}, {msg: bye}]
def log-interp [p: list<any>]: nothing -> list<string> { $p | each {|i| $i.msg } }
def loud-interp [p: list<any>]: nothing -> string {
    $p | each {|i| $"[($i.msg | str uppercase)]" } | str join ''
}
```

Verified live: `log-interp` → `hi,bye`, `loud-interp` → `[HI][BYE]` —
nothing ran until an interpreter walked the value. The tagless-final form
is the dictionary again: an interface-record whose instances are the
interpreters (algebra.nu's monoid record is exactly that shape).

**Difference.** Haskell has `Free f` with three monad laws and
`iter :: (f a -> a) -> Free f a -> a`; nushell has no continuation-
carrying tree — the program is a flat (or nested) list of records, and
the interpreter is `each`/`reduce` over it.

**Trap.** The instruction records that RUN while being BUILT: a closure
field executed at construction time makes the script eager — the program
stops being a value; keep the payload inert (strings, ids, numbers) and
let the interpreter do the work.

**Gap.** TOTAL: no Free machinery; the description-as-value discipline is
hand-kept.

Sources: the Canon (`free-monad-tagless-final`), wiwinwlh § Free Monads
and § Finally Tagless, `nushell-fp/mods/algebra.nu` (the dictionary as the
tagless shape).

## `streaming-backpressure` — B24 (U19, rung 24)

**Equivalent.** No named-strategy channels here — the nushell discipline
is the REACTIVE LAW: bounded everything, deadline mandatory. The two
sanctioned shapes (both verified live):

```nu
use nushell-fp/mods/wait.nu
use nushell-fp/mods/async.nu
wait wait-until 1sec {|| probe } --interval 100ms   # the deadline is MANDATORY
[{|| 1} {|| 2} {|| 3}] | async traverse-jobs --timeout 5sec   # bounded fan-out, timeout = the failure signal
```

Verified live: `wait-until` answered true inside the budget;
`traverse-jobs` over three closures returned `[1,2,3]` in structure order,
out-of-order arrival restored by index, timeout kills every spawned job.

**Difference.** pipes/conduit await/yield; Kotlin's Flow speaks
buffer-overflow enums; kap-stream names the strategy as a VALUE at every
stage — nushell has NO named-strategy channel: the bounded job + the
mandatory deadline IS the whole discipline (the reactive law), and jobs
are threads that die with the nu process.

**Trap.** The blind `sleep` as fake backpressure: it bounds nothing — the
deadline names the budget, the probe closure answers readiness, and
`job recv --timeout` raising on expiry is the honest failure signal (a
try/catch, never a poll loop).

**Trap 2.** (the honest gap) A slow consumer cannot throttle a producer
in nushell the way a Backpressure.Suspend stage does: mailboxes are
unbounded — the discipline compensates with bounded fan-out
(`traverse-jobs`), budgets, and completion counting, not by dropping.

**Gap.** No named-strategy channels; no await/yield composition — the
drop-semantics laws (DropOldest/DropLatest) have NO nushell home.

Sources: the Canon (`streaming-backpressure`), `nushell-fp/mods/wait.nu`
(the deadline law), `nushell-fp/mods/async.nu` (bounded fan-out, verified
0.117.0), `fp-kb/notes/concurrency-reactive.md` (rule 2), kap LAWS.md
§ KapStream laws (the contrast).

## `denotational-design` — B25 (U19, rung 25)

**Equivalent.** The method in nushell: the denotation sentence first, the
equations next, the implementation last — and the Canon's own foldMap
equation verified as the homomorphism check:

```nu
let a = ([1 2 3] | algebra fold-map {|x| $x + 1} $sumM)
let b = ([1 2 3] | each {|x| $x + 1} | algebra mconcat $sumM)
# a == b — foldMap g = mconcat . map g, both routes one answer
```

Verified live: both routes give 9. The fleet's nushell denotations are
the typed signatures (the typing law) + the tagged shapes (types.nu's
ok/err): the meaning of `Res` is stated BEFORE any handler touches it,
and a failing equation redesigns the denotation, never patches the code.

**Difference.** Haskell's denotations yield free theorems; nushell's are
stated contracts kept by the tests (algebra.nu's pinned laws) and the
[verified <version>] tags — evidence, not machine-checked semantics.

**Trap.** Implementing first, naming the meaning after: the nushell
version is the untyped helper that grew — the fix is the sentence (the
header ADR line), the equations (the tests), THEN the def.

**Gap.** No denotation checker; the method lives as the design-guard hook
and these rows.

Sources: the Canon (`denotational-design`),
`fp-kb/notes/denotational-ladder.md` (the method),
`nushell-fp/mods/algebra.nu` (the equation verified), the typing law
(`nushell-kb/notes/typing-law.md`).
