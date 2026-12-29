# Nushell 0.118.0: new features for daily use

[verified 0.118.0 — 2026-12-29 on this Mac] Every code example below is from
`scripts/verify-0118.nu` (64/64 PASS on both `/opt/homebrew/bin/nu` and
`~/.local/bin/nu-nightly` on 2026-12-29) or from an official book example
re-run live on 0.118.0 on this machine.

Companion notes:
- [nu-0117-to-0118-migration.md](nu-0117-to-0118-migration.md) — every breaking
  change and before/after fix, the SQLite CVEs still open on 0.118.0, upgrade
  and rollback receipts.
- [version-diffs.md](version-diffs.md) — per-release summary index.

On this machine after the 2026-12-29 migration:
- `/opt/homebrew/bin/nu` is **0.118.0** (Homebrew formula `nushell`, bottle for
  `arm64_golden_gate`). ZCode's Bash tool and all 15 hooks spawn this path, so
  they run 0.118.0 immediately.
- `nu-nightly` at `~/.local/bin/nu-nightly` also points to **0.118.0** — official
  tarball release at `~/.local/opt/nu-0.118.0/nu`. The legacy name `nu-nightly`
  is kept because `fleet`, `fleet tab`, deploy wrappers and 17 LaunchAgents pin
  that path as the stable non-brew interpreter.
- `$env.config.auto_pairs.enable` is **true** in
  `~/Library/Application Support/nushell/config.nu`.

---

## 1. Destructuring patterns (use them every day on rows and records)

Patterns from `match` now work in `let`, `mut`, `const`, `for`, closure
parameters and assignment. `{...}` takes a record by field name, `[...]` takes
a list by position.

### Record basics: rename, optional, default, rest

```nu
let {$name, $size} = {name: "nu", size: 42}; $"($name):($size)"   # nu:42
let {name: $n, ..$rest} = {name: "a", size: 10}; $"($n)-($rest.size)"  # a-10
let {$host, $user?, $port = 80} = {host: "local"}; [$host $user $port] | to json --raw
# => ["local",null,80]
```

The three rules to remember:
- `?` (`$user?`) binds `null` when the field is missing.
- `= default` (`$port = 80`) covers **both missing fields and explicit `null`**
  values, and the default must be a **parse-time constant**:
  `[{n: null} {} {n: 2}] | each {|{$n = 7}| $n }` gives `[7, 7, 2]`. When you
  must distinguish "explicitly null" from "absent", do not use `= default`.
- Extra record fields are ignored unless you collect them with `..$rest` (or
  `..` to discard).

Lists: a list pattern must match the item count **unless** it has `..` or
`..$rest`. `_` skips one position:

```nu
let [$a, _, $c, ..$rest] = [10, 20, 30, 40, 50]; [$a, $c, $rest] | to json --raw
# => [10,30,[40,50]]
```

A pattern that does not fit raises `nu::shell::pattern_mismatch` at runtime
(`let {$id} = {}` → that error code; `const {$id} = {}` fails at parse time and
stops the whole file from running).

### Where patterns work (and where they do NOT)

- **`def` parameters do NOT take patterns.** Declare a typed named parameter
  and destructure inside the body:

  ```nu
  def f [point: record<x: int, y: int>]: nothing -> int {
      let {$x, $y} = $point
      $x + $y
  }
  f {x: 2, y: 5}   # => 7
  ```

  (With our strict alias law, give the record shape a `type` alias instead of
  the inline `record<...>` shown for brevity.)

- **Closures and folds DO take patterns** — this is the biggest daily win for
  FP pipelines:

  ```nu
  [{a: 1, b: 2} {a: 3, b: 4}] | each {|{a: $x, b: $y}| $x * $y } | to json --raw
  # => [2,12]

  # Dot product via a pattern param in reduce (live-verified: 50):
  [{x: 1, y: 10} {x: 2, y: 20}] | reduce --fold 0 {|{$x, $y}, acc| $acc + ($x * $y) }
  # => 50

  # for loops:
  for {$x, $y} in [{x: 1, y: 2} {x: 3, y: 4}] { print ($x + $y) }
  # prints: 3 then 7
  ```

- **Tables are lists of records.** `parse` returns a table, so destructure the
  one-row table with a list pattern:

  ```nu
  let [{$user, $host}] = "alice@example.com" | parse "{user}@{host}"
  $"($user)@($host)"   # => alice@example.com
  ```

  `[{...}]` requires exactly one row; `[{...}, ..]` takes the first row.
- **Assignment to existing `mut` variables** works and checks the whole value
  before changing anything (so swapping works): patterns in assignment cannot
  contain cell paths like `$r.a`:

  ```nu
  mut a = 1; mut b = 2; [$a, $b] = [$b, $a]; [$a, $b] | to json --raw
  # => [2,1]
  ```

- **In a pipeline, `| let {...}`** binds the pieces and passes the original
  input on unchanged (the form without `=` is the only form allowed after `|`):

  ```nu
  {name: "nu", size: 42} | let {$name, $size} | $size   # => 42
  ```

- Nested patterns work (`{server: {$host}}`), field names needing quotes use
  `{"first name": $first}`. A pattern cannot contain literal values
  (`{type: "file"}` is not a pattern — use `match` for that) or repeat the same
  variable twice.

### Typing patterns (the house typing law on 0.118)

A type annotation goes **after the whole pattern**, and never on individual
variables inside it. Use a named `type` alias (the `nu-law` alias law denies
inline `record<...>` or raw scalars in annotations):

```nu
type Pt = record<x: int, y: int>
let {$x, $y}: Pt = {x: 3, y: 4}
$x + $y   # => 7
```

- Untyped `let {$a, $b} = ...` is **allowed** and produces only a non-blocking
  advisory WARN from `nu-law` (`untyped bindings: {$a, $b} ...`), never a DENY.
- `each {|{$a, $b}| ... }` destructuring beside `if` blocks produces no false
  `nested-if` AST denials (the `ast-nu.mjs` leg now ignores `ctrl_if` shapes
  that touch tree-sitter `ERROR` spans, because the frozen `tree-sitter-nu.wasm`
  predates 0.118 patterns — verified: pure patterns give `[]`, real nested `if`
  beside patterns still denies `nested-if`).

---

## 2. Zoned dates, `date diff`, and the `jiff` date engine

Nushell 0.118 replaced `chrono` with `jiff` and dates can now carry an IANA time
zone name, not just a UTC offset.

### Zoned literals and daylight-saving correctness

Put the IANA zone in brackets after a date literal (RFC 9557 style):

- `2025-03-08T12:00[America/New_York]` — case-insensitive zone name; unknown
  zones (`2025-03-29[Foo/Bar]`) or mismatched offset+zone pairs are parse errors.
- Also zoned: `date now` (when the system names its zone), `date to-timezone`
  with a zone name or `local`, `into datetime -z <zone>`, and `into datetime`
  on strings with a bracketed zone.
- Fixed offset (no zone name) still comes from `UTC`, an offset like `+09:00`,
  or `date to-timezone` with an offset.

A duration like `1day` is always **24 exact hours**, and the date's offset is
recomputed for the destination instant:

```nu
2025-03-08T12:00[America/New_York] + 1day | format date "%H:%M %:z"
# => 13:00 -04:00   (clocks sprang forward, so it lands at 13:00, not 12:00)

(2026-03-08T12:00[America/New_York] - 2026-03-07T12:00[America/New_York]) == 23hr
# => true   (subtracting two dates still gives the exact elapsed duration)
```

### `date diff` vs `-` — the one rule

- `$a - $b` gives the **exact duration** (`23hr`). Use it for elapsed time.
- **`date diff`** gives **calendar units** (years, months, days, weeks, hours,
  minutes, seconds...): use it for "how many calendar days/months/years apart".

`date diff` is an input-oriented command: pipe in one date, pass `other` as
positional. Result = **input minus `other`** (negative when `other` is the
later date):

```nu
2025-12-25 | date diff 2025-03-01 --smallest day | to json --raw
# => {"year":0,"month":9,"day":24}

(2025-03-01 | date diff 2025-03-04 --largest day --smallest day).day
# => -3   (input 03-01 minus later argument 03-04 is negative)
```

Flags:
- `--largest` / `-l` (default `year`) and `--smallest` / `-s` (default
  `nanosecond`): units in the result record, from `year` down to `nanosecond`.
  Time below `--smallest` is dropped. `week` appears **only** when one of the
  two flags is `week`. Adding the result back to `other` reproduces the input
  (minus dropped remainder).
- `--time-zone` / `-z`: the zone in which days/months/years are counted (an
  IANA name, `'local'`, or an offset like `'+05:30'`). Default is the input's
  own zone or offset.

A **calendar day in a named zone is a calendar day even across DST**, whereas a
date at a fixed offset has 24-hour days:

```nu
2025-03-09T12:00:00-04:00 | date diff 2025-03-08T12:00:00-05:00 --time-zone America/New_York --largest day --smallest hour | to json --raw
# => {"day":1,"hour":0}

2025-03-09T12:00:00-04:00 | date diff 2025-03-08T12:00:00-05:00 --largest day --smallest hour | to json --raw
# => {"day":0,"hour":23}
```

### Formatting and field specifiers (avoid the `%Z` trap)

On zoned dates the specifiers mean distinct things:

```nu
2025-03-29T12:33[America/New_York] | format date "%Z %:Q %:z"
# => EDT America/New_York -04:00
```

- `%:z` → numeric UTC offset (`-04:00`). Use this when old scripts expected
  `%Z` to print an offset (`-06:00`).
- `%Z` → zone abbreviation (`EDT`, or offset string for fixed-offset dates).
- `%:Q` → IANA zone name (`America/New_York`).
- `format date` and `$env.config.datetime_format` also accept `%N` and `%#z`
  and the `^` case flag; `datetime_format` drops `%E` and `%O`.

Display/interpolation/`to text`/`to md` of a zoned date now include the zone
in brackets, e.g. `Sat, 29 Mar 2025 12:33:00 -0400 [America/New_York]`.
**Never build log timestamps by interpolating raw `date now`** — always pipe
through `format date` with an explicit format (all our hooks already do:
`date now | date to-timezone UTC | format date '%Y-%m-%dT%H:%M:%S%.3fZ'`, which
gives fixed-offset `UTC` so output is unchanged on 0.118).

### Serialization: NUON keeps zone, JSON drops it; `into record` adds `offset`

- `to nuon` writes the zone in brackets and `from nuon` reads it back — but
  **older Nushell versions (0.117) cannot read zoned NUON** (top-level/record
  zone values fail `from nuon` in 0.117). Don't share zoned `.nuon` files with
  0.117 processes; share JSON (with an explicit `timezone` string column) instead.
- `to json`, `to yaml`, `to toml`, `to msgpack` and `into string` drop the zone
  name (keep offset).
- `into record` puts the zone name in `timezone` and adds an `offset` field;
  a fixed-offset date has `timezone` = offset string and **no `offset` column**:

```nu
2026-03-07T12:00[America/New_York] | into record | select timezone offset | to json --raw
# => {"timezone":"America/New_York","offset":"-05:00"}

let z = 2025-03-29T12:33-04:00[America/New_York]
# z | to nuon | from nuon keeps zone name America/New_York; z | to json -> "2025-03-29T12:33:00-04:00"
```

`==` compares instants only (two dates with different zones but the same
instant are equal).

### `into datetime` and `date from-human` improvements

- **Durations convert to datetime** (interpreted as Unix time from
  1970-01-01 UTC): `1744992000sec | into datetime` = same instant as epoch ms
  `1744992000000 | into datetime --unit ms` (`2025-04-18` in our drill).
- Integers are Unix timestamps in **nanoseconds by default** — for ints in
  seconds or milliseconds pass `--unit sec` / `--unit ms` (`-u sec`/`ms`; also
  `us`, `ns`). (Strings of digits like `'@1744992000'` read seconds with `@`.)
- `date from-human` now reads GNU `date` phrases such as `6pm tomorrow`,
  `today 1430` (verified: formats to `1430`), `@1744972472`, leading
  `TZ="Europe/Paris"`, and gets `next month` / `today at 6pm` right.
- `into datetime --format` reads strictly now:
  - Nonexistent dates (`2021-02-30`) or mismatched weekdays fail (verified
    `ERROR` for `'2021-02-30'` with `--format '%F'`).
  - `%B`/`%A` take full names only; `%b`/`%a` take abbreviations only.
  - `%Z` reads `UTC`, `GMT`, offsets, or the system zone's abbreviations
    (other zones' abbreviations need `%z` offset too).
  - Two-digit `%y` runs 1969..2068.
- `date diff` docs: official reference at
  `/Users/lattenero/Projects/nushell-kb/official/commands/docs/date_diff.md`.

---

## 3. Streaming `$in`, streaming `drop`/`save`, and error propagation

### When `$in` streams vs collects

`$in` streams when a block pipes it **once** into a pipeline — even after
setup statements (`let n = 3; $in | first $n` streams):

- **Streams (lazy, single-pass, can stop the producer early):** `$in | where ...`,
  `$in | first N`, `let n = 3; $in | first $n`.
  Verified live in the drill (`STREAM` case): with
  `1..1000 | each {|i| print -e "tick"; $i } | do { $in | first 3 }`, the
  producer printed only a handful of stderr ticks (≤50, ~3–10 actual) instead
  of all 1000.
- **Still collects the whole input:** using `$in` twice, `let x = $in`,
  `match $in`, `$in.0`. (`view ir { ... }` shows a `collect` instruction.)

House rule:
- Write **single-pass stream wrappers** as `$in | ...` for large or live input
  (e.g. `def errors [] { $in | lines | where $it =~ error }` now works on
  `tail -f` streams).
- When you need multiple passes or random access, write `let rows = $in` on
  purpose — explicit materialization is clearer and satisfies the law.

### Breaking behaviors to internalize

1. **Statements before the first `$in` get NO input** (they run on empty input):

   ```nu
   [1 2 3] | do { let n = length; $in | first $n } | to json --raw
   # => []   (length before $in sees nothing and gives 0!)
   ```

   Fix: reference `$in` in setup (`let n = $in | length; ...` collects once) or
   `let input = $in` (collects explicitly for multi-pass). Same rule applies
   inside nested `if` bodies and bare `print`/`length`/`^wc` setup calls — an
   external that gets no input reads the terminal's stdin in a REPL!
2. **Streamed external output keeps its trailing newline** when `$in` streams
   it: `^printf "abc\n"` into `$in | complete` keeps all 4 bytes
   (`stdout` bytes length = `4`, verified). Previously collected `$in`
   stripped the trailing newline. This changes `$in | hash md5`, `$in | save`
   and `o>` for streamed external output.
3. `^cmd | do { $in | complete }` now returns `{stdout: ..., exit_code: ...}`
   (previously `complete` errored because input was already collected).

### Safe file replacement on 0.118 (data-loss rule)

`drop` and a single piped `$in` now **stream**. Writing back to the SAME file
without materializing first can truncate the file before it is read:

- `^cat f | do { $in | save -f f }` — can empty `f` (same as `cat f > f`).
- `^cat a.txt | lines | drop 1 | save -f a.txt` — can lose data.
- With `open`, `save` usually refuses with `pipeline input and output are the
  same file`, which is safe — but external readers (`^cat`) have no such guard.

**Safe bounded recipe (collect + check producer exit code BEFORE overwriting):**
prefer capturing the external result with `complete` at the boundary, because
upstream's smoke test on 0.118.0 measured that `lines | drop 1 | collect |
save -f` inside `try` could still let a failing producer's exit `7` overwrite
the file with the partial output without entering `catch`:

```nu
def drop-footer [file: string]: nothing -> nothing {
    let target = ($file | path expand --strict)
    let result = (^cat $target | complete)
    if $result.exit_code != 0 {
        error make {msg: $"Reader exited ($result.exit_code)"}
    }
    $result.stdout | lines --strict | drop 1 | save --raw -f $target
}
```

(With our `nu-law` strict law, type `$file` with a named alias such as
`type FileText = string` and `log-step` before the `^cat`/`save` steps.)
For `open` input on bounded lines: `open f | lines | drop 1 | collect |
save -f f`. Our mechanical guards now back this rule: `nushell-law` denies
uncollected `^cat f ... save -f f` on Bash lines (`stream-self-truncate`), and
`lib/run-nu.nu` flags `stream-self-truncate` (and exempts `collect` before
`save`).

### Stream errors and `exit` are no longer swallowed

- `last`, `get`, cell paths on streams, `skip`, `skip while/until`, `take
  while/until`, `select`, `drop`, `drop nth`, `slice`, `every`, `update`,
  `upsert`, `window`, `lines`, `zip`, `to text` no longer drop an error item
  they skipped over:

  ```nu
  [1 2 3] | each {|x| if $x == 2 { error make {msg: "boom"} } else { $x } } | last
  # raises `boom` (used to return 3 and exit 0)
  ```

- Failing closures in `take while`, `take until`, `skip while`, `skip until`,
  `chunk-by`, `split list` now raise instead of acting as `false`. For optional
  record fields use `$r.field?` inside the predicate.
  To handle per-row errors, `try` each row inside `each` BEFORE buffering
  commands (`reverse`, `sort-by`, `drop`, `last` raise error items).
- **`exit` inside a closure always terminates the script**, whichever command
  consumes the stream, and `do --ignore-errors` (`do -i`) cannot ignore `exit`:

  ```nu
  [1 2] | each { exit 7 } | last; print "continued"   # exits 7, never prints continued
  ```

- `;` no longer discards an error returned as a single value; `catch` sees
  errors from `first` and `last`. `try` drains inside the block.
- **`$env.LAST_EXIT_CODE` keeps failures until reset** (like PowerShell):
  `try { error make {msg: "x"} }; print $env.LAST_EXIT_CODE` prints `1` even
  though the `nu -c` process exits `0`. To restore the old "handled = 0" state,
  set `$env.LAST_EXIT_CODE = 0` inside `catch` (or right after a handled
  failure). Failing `pre_prompt`/`pre_execution`/`env_change` hooks also set
  `LAST_EXIT_CODE`. (Prefer `cmd | complete` and explicit `.exit_code` checks
  over `LAST_EXIT_CODE` — matches our FP edge discipline.)
- **`first --strict` / `last --strict`** reject empty input (plain `first 1`
  on `[]` returns `[]`; the `--strict` forms raise). Verified both raise.
- Upstream 0.118.0 also measured (verified in `nushell-pro` smoke on 0.118.0):
  `^cmd | do { $in | complete }` may omit `stderr` key when stderr was never
  captured, so read `stdout`/`stderr` with `get -o` or `.stderr?`.

---

## 4. Interactive REPL features (`auto_pairs`, `frame-painter`, clipboard, prompt)

### `auto_pairs` — enabled on this machine

`$env.config.auto_pairs.enable = true` is set in `config.nu`. Typing an opener
inserts its closer, typing the closer steps over it, and Backspace inside an
empty pair deletes both.

Defaults (verified `(config default).auto_pairs` on 0.118):
- `enable`: `false` upstream (we set `true`).
- `pairs`: `["()" "[]" "{}" '""' "''" "``"]` (brackets, quotes, backticks).
- By default Nushell does **not** insert a closer inside strings or comments,
  right after a letter/digit, or in front of existing text. Opt specific pairs
  into those positions via `auto_pairs.also` (each key is a list of pair strings
  taken from `pairs`; all default to `[]`):

  ```nu
  # Example from official config_reference.md: pair brackets, not quotes, inside strings
  $env.config.auto_pairs.also.in_string = ["()" "[]" "{}"]
  ```

  Keys: `in_string`, `in_comment`, `after_word`, `before_text`. Our `config.nu`
  leaves `also` empty (defaults). Note: when `bracketed_paste` is off or the
  terminal doesn't support it, pasted text also gets paired.

### `frame-painter` (new reedline painter — on by default, opt-out if needed)

0.118 turns on the new experimental option `frame-painter` (verified
`experimental_options` in `version`: `frame-painter=true`). If you see rendering
artifacts in the REPL, call the old painter back for that session with:

- `nu --experimental-options '[frame-painter=false]'`, or
- `NU_EXPERIMENTAL_OPTIONS=frame-painter=false` (applies to sessions that load
  config files).

### Native clipboard and prompt config (`$env.config.prompt`)

- `native-clip` is on by default, so `clip copy` and `clip paste` are built-in
  commands (`use std/clip` still adds OSC 52 `clip copy52` / `clip paste52`).
  Our `copy`/`copyv` commands use `^pbcopy` and are unaffected.
- Prompt components live under `$env.config.prompt`:
  `left`, `right`, `indicator`, `vi_insert`, `vi_normal`, `vi_visual`,
  `multiline` (string or zero-arg closure, or `null` on `left`/`right` for
  Nushell's built-in prompt) and `render_right_on_last_line` (`false` default).
- `$env.config.prompt.transient.*` mirrors those keys; `null` keeps whatever
  the normal prompt showed for that component (`transient.right` and
  `transient.multiline` default to `""` so they disappear after Enter). Set
  them to `null` to keep the full prompt on transient lines.
- Legacy `$env.PROMPT_COMMAND` etc. still **override** `$env.config.prompt.*`
  when you set them in config, but Nushell no longer seeds them — see
  `nu-0117-to-0118-migration.md` for what breaks when code *reads* them.
- Vi-mode default indicators follow reedline's defaults now: insert `"> "`,
  normal `": "`, visual `"+ "` (used to be `": "` insert, `"> "` normal).
- Async prompt fill: `commandline set-prompt` has flags `--right`,
  `--indicator`, `--vi-insert`, `--vi-normal`, `--vi-visual`, `--multiline`
  (default is left prompt). Can be called directly from a hook/prompt closure
  or from a `job spawn` background job; outside the REPL it is a no-op.

---

## 5. Other verified 0.118 additions and tools

- **Strict range behavior (new capabilities too):**
  - Ranges work as lists of numbers in commands that take lists, in spreads,
    and with `++`: `1..5 | skip 1` works, `[0 ...(1..3) 9]` works, `(1..3) ==
    [1 2 3]` is `true` (verified in drill).
  - Count down cleanly with `1..5 | reverse` (verified → `[5,4,3,2,1]`).
  - Slices (`slice`, `str substring`, `bytes at`, `drop nth`) honor range step:
    `[a b c d e] | slice 0..2..4` → `["a","c","e"]` (verified).
  - `in` and `match` test **interval membership** for ranges (`2.5 in 1..3` →
    `true`, verified); `..0` still starts at 0 (use a guard `$x if $x <= 0` to
    mean all nonpositive numbers); non-default steps in `in`/`match` ranges are
    an error (`nu::shell::range_with_step` — verified — or parse error in a
    literal `match` pattern). To test discrete steps, spread:
    `7 in [...(1..3..9)]`.
- **`from xml --namespaces`:** keeps prefixes and `xmlns` declarations, where
  plain `from xml` collapses local names (`r:id` overwrote/merged with `id`):

  ```nu
  "<x xmlns:r='urn:r' id='plain' r:id='rel'/>" | from xml --namespaces | get attributes | get 'r:id'
  # => rel
  ```

- **`to yaml --non-roundtrip 'lossy'`:** accepted without needing `--serialize`
  (verified). Keep `--serialize` if targeting pre-0.118 Nushell too.
- **`unlet`** (experimental category): deletes one or more variables so later
  reads fail (`let x = 42; unlet $x; "gone"` → `"gone"`). Builtins `$nu`,
  `$env`, `$in` cannot be unlet. `unlet` on a `const` hides the name from the
  parser for the rest of the block (a later `$x` is a parse error), but code
  parsed earlier (`def show [] { $x }` defined before `unlet`) keeps the
  copied constant value.
- **`input listen` signature change (useful to know when typing scripts):**
  `input listen` static output signature narrowed from a key-event record to
  `record<type: string>` (the common shape of all 5 event kinds), and `--raw`
  now returns `raw_modifiers` (int bit mask) plus `raw_code` (int code point
  for char keys) instead of `raw_code`/`raw_flags` from 0.117 (measured via
  `scope commands` and `help input listen` on 0.118). Runtime `--types [key]`
  still yields `{type, key_type, code, modifiers}`; to bind it to a typed
  `KeyEvent` alias, widen then check at runtime:
  `let ev: KeyEvent = (input listen --types [key] | into record)`
  (the exact fix applied to `~/Scripts/scripts/deploy-n.nu`).
- **`run` keyword (since 0.114, good with 0.118 pipelines):** runs a `.nu`
  script file in isolated scope as a pipeline stage (`ls | run process.nu |
  select name size`), passing piped input and `...rest` to `def main`.
  `run --full-reparse` reloads on each call inside `watch` loops. Target must
  be a constant available at parse time.
- **`use` reloads changed modules now** — an everyday workflow improvement:
  editing a module imported with `use <name>` means next `use <name>` picks up
  the edit and drops deleted exports without restarting. Details and caveats
  in `nu-0117-to-0118-migration.md`.
