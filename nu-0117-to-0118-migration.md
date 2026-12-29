# Migrating from Nushell 0.117.0 to 0.118.0

[verified 0.118.0 — 2026-12-29 on this Mac] Sources: official 0.118.0 release
post (`https://www.nushell.sh/blog/2026-12-19-nushell_v0_118_0`, released
2026-12-19), official 0.118 book / lang-guide / command docs in
`~/Projects/nushell-kb/official` (pulled `main` to
`30fa6d7550e21ef496a9a0cd426784c601561dd0`), plus **live drills run on this
machine** via `scripts/verify-0118.nu` (64 cases) and extra targeted probes.

Verification receipts on 2026-12-29:
- `verify-0118.nu` → **0 failures / 64 cases** on `/opt/homebrew/bin/nu`
  (Homebrew `nushell` 0.118.0 bottle `arm64_golden_gate`) and on
  `/Users/lattenero/.local/bin/nu-nightly` (official GitHub tarball 0.118.0),
  exit code `0` on both.
- Both binaries report version `0.118.0`; official tarball binary reports
  commit `9d9b5bd62f818f160df11c0e6cea6482fb7459d0`, built `2026-12-19
  21:25:47 +00:00`, `rustc 1.98.1`.
- Experimental options on both (0.118 defaults): `enforce-runtime-annotations=true`,
  `cell-path-types=true`, `pipefail=true`, `native-clip=true`, `frame-painter=true`.
- Official tarball SHA-256 verified twice (GitHub API `digest` field and release
  `SHA256SUMS`):
  `c5068c9eb4f4d78504ac8acf5899655964db42ee6aa443256970bf02e89a046c`.
  Asset name is `nu-0.118.0-aarch64-apple-darwin.tar.gz` (`nu-...`, not
  `nushell-...`).

---

## 1. What runs on 0.118.0 on this machine now

| Track | Path | Points to after 2026-12-29 | Who uses it |
|---|---|---|---|
| Homebrew `nushell` | `/opt/homebrew/bin/nu` | `Cellar/nushell/0.118.0/bin/nu` | ZCode Bash tool (`nu -l -c` per call), all 15 ZCode hooks (`config.json` hardcodes `/opt/homebrew/bin/nu --stdin <hook>.nu`), `oracle-compile`/`run-nu` child `^nu`, Ghostty, VS Code `nu` profile, GoLand terminal, 8 LaunchAgents |
| Standalone release (legacy name `nu-nightly`) | `~/.local/bin/nu-nightly` | `~/.local/opt/nu-0.118.0/nu` (official GitHub tarball) | `fleet` door (`fleet.nu` shebang + `$nu.current-exe` per verb), `fleet tab` (`lib/tab.nu` `NU` + `tab-run.nu`), `deploy-{all,bot,whatsapp,fork}.nu` `const NU`, ~30 script shebangs incl. `ZCode/scripts`, `pre-commit` secret-scan, 17 LaunchAgents (`ProgramArguments` or shebang) |

Why `nu-nightly` path was kept rather than renamed to `nu`: dozens of shebangs,
deploy `const NU` constants (with tests asserting `nu-nightly` in
`tests/scripts/deploy-wrappers-units.nu`), `FORK.md` and 17 plists pin that
exact path, and it deliberately lives outside `/opt/homebrew` so a future
`brew upgrade` never swaps the interpreter inode under running launchd jobs.
It now runs the exact official `0.118.0` release binary. Its sibling folder
also has all 8 matching `0.118.0` `nu_plugin_*` binaries (fixing the old mix of
`nu` 0.117.0 beside `0.116.2-nightly.28` plugin binaries).

### Plugins and ABI
- **No plugins are registered on this machine** (`version.installed_plugins`
  is `""`, no `plugin.msgpackz` exists anywhere, no `plugin add`/`plugin use`
  in `config.nu` or `env.nu`), so no plugin re-registration was needed.
- `brew upgrade nushell` upgrades all 8 bundled Homebrew `nu_plugin_*` binaries
  to 0.118.0 in lockstep (`formats`, `gstat`, `polars`, `query`, `inc`,
  `custom_values`, `example`, `stress_internals`).
- If you ever register plugins: before Nushell 1.0 a plugin still has to be
  built for the **same minor version** (`0.118.x` plugin for `0.118.x` Nu) and
  re-added with `plugin add` afterwards (per `official/book/plugins.md` and
  `plugin list` docs). Also on 0.118: plugin protocol date values crossing as
  text work across versions, but `plugin add` writing examples with zoned
  dates makes older `0.117` Nu mark that plugin registry entry invalid. And
  never point a 0.118 and a 0.117 process at the same zoned `.nuon` cache.

### Upgrade & rollback procedure (and a real Homebrew gotcha)

- The formula name is **`nushell`**, never `nu` (`brew upgrade nu` fails with
  "nu not installed").
- Homebrew on this Mac is in pure **API mode** (no local tap repo in
  `/opt/homebrew/Library/Taps`). Its API cache was from Dec 18 (`0.117.0`), so
  **`brew update` is required before `brew upgrade nushell`** — running
  `HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade nushell` alone would no-op.
- Our `nushell-law` PreToolUse Bash hook classifies `brew update`, `brew
  upgrade` and `agent-brain index` as **declared long runs** and denies them
  inside ZCode's Bash tool. Run them in detached Ghostty tabs:
  `fleet tab <label> "<command>"` then `fleet tab await <label>` (background
  subscription on `~/.fleet/tabs/<label>/run.status`).
- **Measured Homebrew cleanup gotcha:** `HOMEBREW_NO_CLEANUP=1 brew upgrade
  nushell` **still cleaned up the old 0.117.0 keg**! Current Homebrew's hint
  says the correct variable is **`HOMEBREW_NO_INSTALL_CLEANUP=1`**. If you want
  the previous Cellar keg preserved for instant rollback, use
  `HOMEBREW_NO_INSTALL_CLEANUP=1`.
- **Rollback receipts (kept on disk right now):**
  - Previous `nu` 0.117.0 standalone binary is untouched at
    `/Users/lattenero/.local/opt/nu-nightly/nu`. Roll back track 2 by atomically
    repointing `~/.local/bin/nu-nightly` back to it (create temp symlink and
    `mv -f` over it).
  - Track 1 (`/opt/homebrew/bin/nu`) can be repointed to that binary too in an
    emergency (or reinstall 0.117.0 via Homebrew formula history). Note: do NOT
    mix plugin registries once `plugin add` ran on 0.118 with zoned-date
    examples — not applicable here since none are registered.
- Long-lived processes already running before upgrade: four interactive REPLs
  (3 Ghostty tabs, 1 GoLand terminal) kept running 0.117.0 in memory. New tabs
  run 0.118.0. Typing `exec /opt/homebrew/bin/nu` in an old REPL switches that
  tab to 0.118.0 in place. `com.zcode.agent-brain` is `KeepAlive=true` but
  `serve-brain.nu` ends with `exec $BIN serve`, so its resident process is the
  JVM, not `nu` — it did not need a restart. Other nu LaunchAgents are
  periodic/calendar one-shots and pick up 0.118 on their next spawn (all
  checked ones reported `last exit code = 0`).

---

## 2. Breaking changes — complete before/after reference

### Tabular data, `join`, and structured transforms

| Area | 0.117.0 behavior | 0.118.0 behavior | What to do |
|---|---|---|---|
| `from csv`, `from tsv`, `open *.csv`, `open *.tsv`, `http get` on CSV/TSV | Inferred ints/floats/bools from text | **Every field stays a string** (keeps `007`, `1E5`, `NaN` as written). Verified: `"id,qty\n007,10" \| from csv` gives `"007"`/`"10"` strings, and `open` on `.csv` gives strings | Convert columns explicitly: `\| into int qty` (or `into float`, `detect type`) before `math sum`/numeric sort/`where size > ...`. To keep old inference use `open --raw f.csv \| from csv --infer`. `--no-infer` is deprecated (warns on first use; `from csv` `--infer` is the opt-in flag) |
| `join` key equality | Compared formatted display strings (false matches like `1000b` vs `1049b`, null matching `""`) | **Strict typed value equality**; distinct homogeneous non-null key types (string keys from CSV vs int keys) fail with `nu::shell::type_mismatch` (verified error code on 0.118) | Convert join keys to the same type first (`into int id`). Note CSV strings + typed `join` pair together: `'id\n007' \| from csv` keeps string `'007'` while `[{id: 7}]` has int `7` — convert one side deliberately |
| Repeated CSV headers / blank headers | Header collisions handled loosely | Repeated headings get suffixes avoiding reserved names (`x,x,x_1` → `x,x_2,x_1` per upstream 0.118 smoke test) and blank names get `columnN` | Inspect `columns` of untrusted CSVs before indexing by expected names |
| `transpose -d` (`--as-record`) on empty input | Returned `[]` | Returns **`{}`** (empty record). Verified: `[] \| transpose -d \| to json --raw` → `{}`. Also `[{}] \| transpose -d` or `[[key]; [a] [b]] \| transpose -r -d` give `{}` | Handle empty record: `[] \| transpose -d \| length` now errors (`only_supports_this_input_type`), `\| each` runs once on the record, `\| append 1` gives `[{}, 1]` |
| `rename --column` | Ignored rows missing a source column even when target existed | Errors on a missing source column | Use `rename --block` with a closure for conditional renames |
| `from xml` vs `from xml --namespaces` | Plain `from xml` drops prefixes (`id` and `r:id` collide) | Plain `from xml` unchanged; new **`from xml --namespaces`** keeps qualified names and `xmlns` declarations (verified `r:id` → `rel`) | Use `from xml --namespaces` for XML namespaces (note prefix preservation still doesn't resolve URIs — match namespace URIs with care) |
| `to yaml` | Lossy values needed `--serialize` or `--non-roundtrip` | `--non-roundtrip 'lossy'` works alone (verified `OK`) | Use it for intentional lossy YAML on 0.118+ |
| NUON reading (`from nuon` / `open *.nuon`) | Empty doc → `null`; descending-step range text accepted | **Empty / whitespace-only / comment-only / BOM-only docs fail**; raw NUL (`U+0000`) fails anywhere; old **`[1..0..-1]`** descending-step range text **fails** (verified: `error when loading nuon text`) | Write explicit `null` instead of empty `.nuon` files; serialize values with `to nuon` (0.118 writes `1..-1` without default step, and quotes `\0` escapes properly); never hand-edit old `..-1` steps into `.nuon` |
| Zoned dates in NUON vs JSON | Dates only had offsets | `to nuon` preserves zone in `[Zone]` (0.117 `from nuon` fails on it!); `to json` drops zone name (verified: `2025-03-29T12:33:00-04:00` in JSON) | Use JSON + separate `timezone` column when sending dates to other tools or 0.117 readers |

### Ranges (big silent-behavior change!)

Ranges now count **UP only** and mostly behave like bounded number sequences
that also interconvert with lists:

- **Countdown `5..1` is now `[]` (empty), not `[5 4 3 2 1]`!** Verified on 0.118.
  `$a..$b` with `$a > $b` also iterates zero times. Negative step ranges
  (`5..4..1`, or a step that counts down computed at runtime) are an **error**
  ("Ranges count up"). The parser warns on literal `10..1`.
  - **Fix for countdowns:** write `1..5 | reverse` (verified → `[5, 4, 3, 2, 1]`).
  - **Our `nu-law` hook now DENIES literal descending ranges** (`a > b`) in
    loop/pipeline/statement contexts outside slice commands (`rule:
    descending-range-countdown`), so you get taught at edit time instead of
    iterating zero times silently.
- **Negative end is "from the back" ONLY in slice commands:** `slice`,
  `str substring`, `bytes at`, `str index-of --range`,
  `detect columns --combine-columns`, `drop nth`. (`drop nth` now accepts
  negative ends too, and negative-start slice args need no parens: `slice -2..`.)
  **Anywhere else** `1..-1` is a range to `-1`, which counts up from 1 → **empty
  (`[]`)**. To count negative numbers: `(-1)..1 | reverse`.
- **Slices use the range's step:** `[a b c d e] | slice 0..2..4` → `["a","c","e"]`
  (verified — used to ignore step and give all 5). `str index-of --range` and
  `detect columns --combine-columns` need an unbroken stretch and reject step
  ranges that skip positions.
- **Ranges work as list inputs:** commands taking lists (`skip` etc.), spread
  `[0 ...(1..3) 9]`, and `++` now accept a range with an end; `(1..3) == [1 2 3]`
  is `true` (verified) and `uniq` treats them as equal. **Still does not pass a
  raw range to a parameter typed `list<int>`** — spread it:
  `total [...(1..4)]` (`total 1..4` fails `expected list<int>`).
- **`in` and `match` test interval bounds, not enumerated elements:**
  `2.5 in 1..3` is `true` (verified), `match 2.5 { 1..3 => ... }` matches.
  `..0` still starts at 0 (matches only `0`, with a parser warning — use a
  guard `$x if $x <= 0` for nonpositives). Non-default step ranges in `in` or
  `match` are an error: `4 in 1..3..9` raises `nu::shell::range_with_step`
  (verified) and `match 4 { 1..3..9 => ... }` fails to parse (upstream smoke).
  Use `7 in [...(1..3..9)]` for discrete step membership.
- **`random int` / `random float`** on an empty range (like `5..1` or `5..<5`)
  now raise `"No number to pick"` instead of panicking (`random int 5..<5` used
  to panic); `random float 1.5..1.5` returns `1.5`.
- Old `.nuon` files containing `1..0..-1` fail to load (see NUON row above).

### Environment variables and prompt (macOS breaking changes)

- **Environment variable names are case-sensitive on macOS/Linux** (PR #19817).
  `$env.shell` and `$env.SHELL` are now **two different variables** (verified:
  `with-env {SHELL: "/bin/zsh", shell: "fish"}` gives both strings). Inherited
  duplicates differing only in case are both kept.
  - Exceptions that still ignore case on every platform: **`PATH`** (and
    `$env.Path`/`$env.path` aliases it) and **`NO_COLOR`**, **`FORCE_COLOR`**,
    **`CLICOLOR`**.
  - **`env_change` keys follow case:** `$env.config.hooks.env_change.pwd = [...]`
    fails to run on `PWD` changes and prints an error. Use
    `$env.config.hooks.env_change.PWD` (capital `PWD`). **`nu-law` now denies
    `env_change.pwd` (`env-change-pwd-case`).**
  - Both `nu-law` and `nushell-law` **DENY** wrong-case spellings like `$env.pwd`,
    `$env.home`, `$env.term`, `$env.Config` (`env-name-case`).
- **`ENV_CONVERSIONS` `from_string` now runs on every direct string assignment**
  to `$env.VAR` (previously mostly on `ENV_CONVERSIONS` assignment / `load-env`).
  Verified: with `from_string: {|s| $s | into int}`, `$env.PORT_T = "042"` sets
  `$env.PORT_T` to int `42`; a failing conversion (`'bad'`) errors and keeps
  the previous value. Use `load-env --no-convert {VAR: 'raw'}` when you want
  the raw string without conversion.
- **Inherited `config` and `ENV_CONVERSIONS` env vars are ignored at startup**
  (and stripped from external children, along with inherited lowercase `path`
  or `Path`). Verified by launching `nu` with `config=text` in its parent env:
  `$env.config` is still the full config `record<...>`, not the string `"text"`.
- **Legacy `PROMPT_*` variables are no longer seeded by Nushell** (PR #18734):
  `$env.PROMPT_COMMAND`, `$env.PROMPT_INDICATOR`, `$env.PROMPT_INDICATOR_VI_*`,
  `$env.PROMPT_MULTILINE_INDICATOR`, `TRANSIENT_PROMPT_*` exist **only if you set
  them yourself** (or a tool like Starship sets them). What breaks:
  - Code that **reads** `$env.PROMPT_COMMAND` to learn the prompt fails with
    "Environment variable not found". Read `$env.config.prompt.left` instead
    (or use `$env.PROMPT_COMMAND?` with `?` for optional probing).
    **`nu-law` now denies unguarded reads of `$env.PROMPT_*` and
    `$env.TRANSIENT_PROMPT_*` (`prompt-var-unseeded`)**, while allowing
    assignments and `?` optional access.
  - `$env.config.render_right_prompt_on_last_line` **can no longer be read**
    (assigning it still works and sets `prompt.render_right_on_last_line`).
    `nu-law` denies reading it.
  - `hide-env TRANSIENT_PROMPT_COMMAND_RIGHT` errors; use
    `$env.config.prompt.transient.right = null` instead.
  - Variables you explicitly assign in `config.nu` still win over
    `$env.config.prompt.*`; **non-`TRANSIENT_` legacy variables inherited from
    a parent shell are ignored** by prompt rendering (per official
    `configuration.html`). Legacy `PROMPT_*` vi indicators changed to reedline
    defaults (`> ` insert, `: ` normal, `+ ` visual).
  - mamba/pixi shell init lines like `$env.PROMPT_COMMAND_BK = $env.PROMPT_COMMAND`
    fail unless you define `$env.PROMPT_COMMAND` first (not used in our config).

### Dates: `chrono` → `jiff` (besides new zoned features)

- Year range is now **`-9999` to `9999`** (was up to `262142`). `'9999-12-31'`
  at UTC is past the last instant (errors in `into datetime`; `from toml`/
  `from msgpack` keep out-of-range dates as text).
- **Date literals and `from nuon` read more forms as dates:** `2001-02-03T04:05Z`
  (no seconds), `[2024-01-15T10:00]` (bracketed list-like literal), offsets like
  `+0530` and `-08`, and zone names in brackets. Before 0.118 some of these were
  strings. `2024-01-15T1030` stays a string; fraction >9 digits stays a string.
  - Unquoted words like `2025-03-29[UTC]`, `2025-03-29[+05:00]` or
    `2025-03-29T12:33[America/New_York]` used to be strings (or external command
    names at pipeline head!) and are now **dates**. Unknown zone names or
    mismatched offset+zone (`2025-03-29T12:33:00+09:00[America/New_York]`) are
    parse errors. **Quote the word to keep it a string.** Words like
    `2025-03-29[a-z]` or filenames like `2024-01-15.log` stay strings. A word
    written like an invalid date (`2023-02-29`) is a parse error.
- Leap second `:60` reads as `:59`. A local wall time inside a DST spring
  forward gap moves forward by the jump instead of erroring; ambiguous fall-back
  time takes the first occurrence unless offset also given (`declarations` in
  `datetime.html`, verified there).
- `into datetime --format`, `seq date --input-format`, `from kdl` stricter:
  nonexistent dates / weekday mismatches error; `%B`/`%A` full names only and
  `%b`/`%a` short names only; two-digit year window 1969–2068; `%s` can be
  negative and wins over date in text; `%Z` rules (see `nu-0118-new-features.md`).
- `format date` and `datetime_format` accept `%N`, `%#z`, `^` and drop `%E`/`%O`
  from `datetime_format`. `seq date --output-format '%z'` prints `+0000`
  (fixed-offset `UTC` note: `date to-timezone UTC` still gives fixed offset so
  hooks formatting with `date to-timezone UTC` are unaffected).
- Time zone data comes from system tzdata (bundled 2026f fallback instead of
  2025b); DST rules now extend past 2099. Wall-clock records/strings get the
  offset of **their own date**, not today's offset (e.g. converting a July date
  to `local` in December in New York gives `-04:00`, not December's `-05:00`).
  `polars` rejects dates outside 1677-09-21..2262-04-11; `to plist` rejects
  years before 0; `into record` year > 32-bit is an error.

### Streaming, `save`, errors, modules, and types

- **Streaming `$in` and `drop` changes + stream error propagation + `exit` +
  `$env.LAST_EXIT_CODE`:** full recipes and verified examples in
  [nu-0118-new-features.md](nu-0118-new-features.md) §3. Summary of what breaks
  old code:
  - Setup statements before the first `$in` get **nothing** (not input).
  - Streamed external output keeps trailing newline (affects `$in | hash md5`,
    `$in | save`, `o>`), and `lines` on a byte stream ending in newline can keep
    a trailing `""` (`^printf 'a\n\nb\n\n' | do { $in | lines }` → `[a, "", b, ""]`
    per blog).
  - `describe` on streamed `$in` gives `list<int> (stream)` / `byte stream`
    instead of `list<int>` / `string`.
  - `metadata` read before `$in` loses metadata (`metadata` on empty input →
    null); use `metadata access {|meta| ... }` (blog table).
  - `[1 2] | do { let n = 1; append $in }` now appends `$in` (the input) instead
    of `1` to nothing (`[1, 2, 1, 2]` per blog) — bind `$in` first if used as a value.
  - Same-file `save -f` without `collect` can truncate (guarded by our hooks).
  - Errors in discarded stream items now raise (`last`, `skip`, `get`, etc.);
    `take while` predicates that throw raise instead of returning rows; `exit`
    in closures always exits; `$env.LAST_EXIT_CODE` sticks after bare `try`.
- **Module `use` reload and `overlay` directory behavior (PR #19468):**
  - `use <name>` and `overlay use <name>` now **re-read a changed module file**
    (or changed imported modules) and **drop removed definitions** (commands,
    aliases, types, consts, submodules removed from file no longer linger) and
    update imported names. A command you defined yourself keeps its definition.
  - `hide <module>` now also hides commands after `use <module> *`.
  - **Because `use <name>` reads changed files, it now surfaces parse errors
    in that module even where `use` used to keep the cached copy.** A `cd`
    hook doing `use toolkit` shows module parse errors on every `cd` until
    fixed — keep module files `nu-check` clean!
  - The REPL no longer hangs at `:::` when `use`/`source` loads an unclosed
    delimiter; it reports the error immediately.
  - **`overlay hide`, `overlay use`, `overlay new` no longer change `PWD`** (and
    `OLDPWD`) back to where the overlay was created/hidden. Verified on 0.118
    (`cd /tmp; overlay new scratch; cd <dir>; overlay hide scratch` leaves
    `$env.PWD == <dir>`). `--keep-env [PWD]` still works but is unnecessary.
    **If a script used an overlay as a scoped `cd`, it must `cd` back itself
    (or use `do { cd ...; ... }` block scoping).**
  - All `export-env` blocks in an imported module now run **in order** (verified
    locally: two `export-env` blocks appending `a` then `b` produced `["a","b"]`).
  - Bare `use mod` still does **not** import `export type` aliases — import type
    aliases explicitly by name or list (`use mod Name`, `use mod [Name ...]`).
- **Type checking got stricter (and defaults flipped):**
  - **`cell-path-types` is now `true` by default** (was `false` on 0.117 —
    verified in `version` receipts). Cell paths are typed at parse time:
    `let r = {a: 5}; let x: string = $r.a` fails parse-time (verified in drill).
    Optional member `$r.a?` or `$list.5?` includes `nothing` in its type.
  - **`def` bodies with declared output type check bare `if` and `match`
    branches, and `let x = if ...` inside `def` bodies.** However, **measured
    limit on 0.118.0 on this machine:** the checker infers a **branch union**
    for `if` — `def f [b: bool]: nothing -> int { if $b { 1 } else { "x" } }; f false`
    **parsed and returned `"x"`** (exit 0)! So the declared output type does
    NOT catch every mixed-type `if` branch — exercise each branch in tests
    and keep runtime checks at trust boundaries. Opt-out (not our law):
    `NU_EXPERIMENTAL_OPTIONS='cell-path-types=false'`.
  - **Signature defaults errors (PR #19126):** multiple defaults `a = 1 = 2`
    (verified `ERROR`), type annotation after default `a = "x" : int`, default
    with no parameter `[= 1]` are now parse errors. Put annotation **before**
    `=` with at most one default after its type.
- **Alias ending in a value-taking flag (PR #19623):**
  - Now consumes the first word after the alias as the flag's value (like bash):
    `alias hex = into int --radix; 'ff' | hex 16` → `255` (verified).
  - **Breaks:** using it with nothing after it is now a parse-time "Missing flag
    argument" error — even inside `config.nu` or a module file, so the **whole
    file fails to load** (verified both `'ff' | hex` with no `16` and blog's
    `alias j = to json -i; {a: 1} | j` exit `1` on this machine). Also with
    `alias c = cmd --opt`, `c x y` now gives `{opt: x, rest: [y]}` instead of
    `{opt: true, rest: [x, y]}` — first positional goes to the flag.
- **`$in` / streaming loop closures:** `generate` and `each` semantics with
  `$in` early exit change what side effects run (see `nu-0118-new-features.md`
  §3 table from blog).
- **`tui` breaking changes (PR #19423):**
  - `action` key is **reserved in hook results**: a record with an unknown
    `action` or a list mixing actions and other values is an error. Return rows
    that contain an `action` column as `{action: data, value: $rows}`.
  - `tui table` selected row has no `▶` marker (still drawn reversed).
  - `tui progress` renders on one line with label before bar (`50% ████`).
  - Unknown or malformed `$env.config.tui` key **errors** when a TUI starts
    (used to be ignored).
  - `tui bind`: binding a key alone beside a sequence starting with it is an
    error (even without `--when`); bare modifiers in key strings (`'ctrl + s'`)
    are an error — write `ctrl+s`. Label titlebar flag is `--titlebar` (upstream
    noted `--title` still works on 0.118.0 despite deprecation warning).
- **HTTP and proxy behavior:**
  - `http` commands percent-decode `HTTP_PROXY` username/password (even with
    `--pool`). A literal `%` in a proxy password must now be `%25`. Credentials
    that fail UTF-8 decoding make `http` fail ("Invalid proxy credentials"),
    including hosts in `no_proxy`. `http --pool` also honors `no_proxy` (per
    upstream notes).

### Externals, `@structured`, CLI flags, and misc

- **`extern` `--help` forwarding (#19940):** `--help` passed to a command
  defined with `extern` is now forwarded to the wrapped external program
  instead of showing Nushell's help for the extern. Use `help <name>` to read
  Nushell's extern definition. If the `extern` declares `--help(-h)`, `-h` is
  forwarded as `--help`; verified with `@structured [--json]` +
  `extern echo [--help(-h)]`: `echo demo --help` printed `demo --help` from the
  external (not decoded) instead of Nushell help. (Aliases ending in a value
  flag like `alias gcm = git commit -m` still show Nu help on `gcm --help`.)
- **`@structured` decodes on direct runs (#19481):** a command declared with
  `@structured` now decodes structured output **even when run alone** (used to
  decode only when piped into another command). Add `--pipe-only` for old
  behavior. Verified locally: `@structured [] { str trim | str uppercase }` on
  `echo example` gives `EXAMPLE` directly; `@structured --pipe-only` gives
  `example`.
- **Script and `-c` arguments are no longer evaluated as source (0.118 argv
  fix):** arbitrary tokens after `--` are passed as data arguments to `main`
  or `...rest` instead of being executed as Nushell code. Verified in drill:
  `nu -n -c 'def main [--x, ...args: string]: nothing -> string { $args | to json --raw }' -- '--x;print marker' 'a)'`
  returned `["--x;print marker","a)"]` with exit 0 and no side effects (upstream
  security guidance confirms this fix is 0.118-specific — keep program text
  fixed and pass untrusted data via args or `--stdin`, never string-interpolated
  into `-c`).
- **`--stdin` semantics reminder (measured):** bare `nu --stdin` with NO
  script path argument means **REPL reading stdin**, and fails on non-TTY stdin
  ("Nushell launched as a REPL, but STDIN is not a TTY"). `nu --stdin <file.nu>`
  reads script source from stdin with `<file.nu>` as its file identity — that
  is how all 15 ZCode hooks are invoked and it works on 0.118 (all 15 verified
  exit 0 on test payloads).
- **`nu-check` and `nu-check examples` (0.118):**
  - Plain `nu-check` still returns a **bool** (`true`/`false`) and exits `0`
    even on `false` (verified); `nu-check --debug` raises parse errors.
  - **`nu-check examples` is a new subcommand** (`Run a module's @example's that
    have a --result...`), so passing a bare path literally named `examples`
    must be written `nu-check ./examples` (`nu-check examples` with two words
    invokes the subcommand).
  - **Measured on this machine on 0.118.0:** `nu-check examples <module.nu>`
    imports the module and **EXECUTES its `export-env` blocks even when zero
    examples qualify** (our probe's `export-env` wrote a marker file — marker
    existed after run!), and **exits `0` even when an example fails** (our probe
    returned exit `0` with table `[{"status":"fail"}]` for an example with wrong
    `--result`). `nu-check --debug --as-module` on the same module does NOT run
    `export-env` (verified: marker absent before `nu-check examples`). Only run
    it on trusted modules, and assert `nu-check examples $m | where status != pass
    | is-empty` plus expected row count. Both `nu-law` and `nushell-law` now
    **DENY** bare-word `nu-check examples` (`nucheck-examples-exec`); explicit
    file paths and `./examples` pass.
  - Also `nu-check --debug` can reject an invalid `@example` block even where
    import only warns (upstream note).
- **Plaintext `history` numbering starts at 1** instead of `0` (index column is
  1 higher). Our `config.nu` uses SQLite history (`file_format = "sqlite"`), so
  plaintext history numbering does not affect `config.nu`'s custom menus.
- **`idx` globs without a slash match file names anywhere** in the tree
  (`idx files 'foo*'` now finds `src/foo_nested.txt`; directories no longer
  match such a glob — `idx dirs 'foo*'` returns nothing where it found
  `foodir/`). `idx load` loads a **snapshot** — rebuild to see new paths.
- **`sys cpu` on Windows** reports `0.00, 0.00, 0.00` load averages (Windows-only,
  irrelevant to macOS).
- **`input listen` signature change (not in blog's breaking list, found by our
  sweep):** static output type narrowed to `record<type: string>`, and `--raw`
  fields changed to `raw_modifiers` (int bit mask) + `raw_code` (int code point).
  Broke typed `let ev: KeyEvent = (input listen --types [key])` in
  `~/Scripts/scripts/deploy-n.nu` — fixed with `| into record` so runtime checks
  fields into `KeyEvent` (commit `943359a`).

---

## 3. Security advisories still open on 0.118.0 (published 2026-12-28)

Upgrading to 0.118.0 does **not** fix these two CVEs (both published 2026-12-28,
both list affected versions **`<= 0.118.0`** and patch PR
`https://github.com/nushell/nushell/pull/20113` / commit
`ff2047e43603436616af8641882eae30038ef2bc`, merged after the 0.118.0 tag —
latest tagged release and Homebrew stable remain **0.118.0**; `0.118.1` seen in
issues is only `main`'s dev-version bump from PR #20063):

1. **`CVE-2026-160827` — SQL injection in `into sqlite` via column names**
   (CWE-89, CVSS v4 4.8 Medium):
   - Backticks embedded in **record keys** used as column names are not escaped.
   - An attacker controlling keys of piped data (e.g. remote JSON piped into
     `into sqlite`) can inject clauses like `` ON CONFLICT DO UPDATE `` to
     overwrite existing rows in the target SQLite database.
2. **`CVE-2026-160828` — SQL injection in `stor update` via record keys**
   (CWE-89, CVSS v4 4.8 Medium):
   - Unquoted record keys in the `SET` clause can rewrite the `UPDATE`
     statement, adding/modifying assignments and **widening the `WHERE`
     condition to modify every row** of the in-memory `stor` table (e.g.
     applying a remotely fetched JSON patch as a record into `stor update`).

**Mitigation until a patched release ships (hardened 2026-12-29, owner order):**
- **Both writers are HARD-BLOCKED by our hooks on 0.118.0** (`sqlite-key-cve`
  DENY in both `nu-law` and `nushell-law` on `into sqlite` and `stor update`) —
  no WARN-only path. Use parameterized `psql` / `sqlite3` CLI writes with
  identifier allowlists, or exchange CSV/JSON, until a stable release carries
  PR #20113.
- When using `sqlite3` CLI directly or reviewing code outside hooks: never
  pipe untrusted record keys (remote JSON, CSV headers, user-supplied column
  maps) into SQL generation. Allowlist column names against known schema
  columns (`safe-keys` pattern) or reject backticks, quotes and whitespace:

  ```nu
  def safe-keys [allowed: list<string>]: table -> table {
      $in | each {|row|
          $row | reject ...($row | columns | where {|c| not ($c in $allowed) })
      }
  }
  ```

  (Only allowlist keys here — dropping unknown columns keeps attacker-chosen
  keys from ever reaching SQL generation.)
- Two other trust-boundary notes for 0.118.0:
  - `nu-check examples` executes module `export-env` code on import — hard-DENIED
    on the bare `examples` word by our hooks (use explicit file paths or
    `./examples` and assert example statuses in tests).
  - `from xml` without `--namespaces` collapses namespace prefixes so `id` and
    `r:id` overwrite each other — use `from xml --namespaces` when namespace
    identity matters.

---

## 4. Mechanical guards for 0.118 — hard DENY on every trap (owner order 2026-12-29)

Hardened to the max on 2026-12-29: there are **NO 0.118 trap warnings left**
(`warnings-0118` was removed). Every 0.118 breaking/footgun pattern that can be
detected deterministically is a **hard DENY (`exit 2`, logged to `denials.tsv`)**
in BOTH `.nu` files and inline Bash commands.

All live on `~/.zcode/hooks` via symlinks to `/Users/lattenero/Scripts/scripts/hooks/`:

- **`nu-law.nu` (`PreToolUse` on `Edit|Write` of `.nu` files)** — `verdict-0118`
  is one 14-row priority table (first matching row wins), judged against the
  whole prospective file on Edit and non-comment lines:
  1. `env-change-pwd-case` — lowercase `pwd` key in `env_change` (use `PWD`).
  2. `descending-range-countdown` — literal integer `a..b` with `a > b` outside
     slice lines (use `1..5 | reverse`).
  3. `prompt-var-unseeded` — unguarded `$env.PROMPT_*` / `$env.TRANSIENT_PROMPT_*`
     or `render_right_prompt_on_last_line` reads (assignments and `?` allowed).
  4. `sqlite-key-cve` — any `into sqlite` or `stor update` (open CVEs until PR
     #20113 ships in a release).
  5. `csv-no-infer-flag` — deprecated `--no-infer` flag anywhere.
  6. `csv-string-fields` — per-line check: any `from csv` / `from tsv` / `open
     <file>.csv` line lacking `--infer` AND on-line `into int|float|decimal` or
     `detect type` (one `--infer` line never exempts another bare line).
  7. `env-name-case` — `$env.Config`, `$env.Pwd`, `$env.pwd`, `$env.Home`,
     `$env.home`, `$env.Term`, `$env.term`, `$env.User`, `$env.user`, `$env.Lang`.
  8. `date-format-zone-abbr` — `%Z` in `format date` (use `%:z` or `%:Q`).
  9. `into-datetime-ns-default` — integer literal or pure numeric literal
     arithmetic at pipeline-stage start piped to `into datetime` without
     `--unit` (variable pipes like `$ts` or `$tMs * 1_000_000` are not guessed).
  10. `nucheck-examples-exec` — bare word `examples` after `nu-check`
      (`./examples`, `examples/sub.nu` or absolute paths allowed).
  11. `range-step-interval` — literal stepped range directly after `in`
      (`2 in 1..6..2` → `nu::shell::range_with_step` at runtime; spread
      `[...(1..6..2)]` instead).
  12. `cell-path-types-disabled` — `cell-path-types=false` opt-out anywhere.
  13. `pattern-default-non-const` — variable (`$x` / `$env...`) default inside a
      `let`/`const`/`mut` pattern (`nu::shell::not_a_constant` pre-write DENY;
      use `?` + `default` in body or a `const` literal).
  14. `def-param-pattern` — destructuring `{...}` pattern in `def` params
      (`A command's parameter can't be a pattern` pre-write DENY; destructure
      with `let` in body).
  - Pattern-aware typing & alias law: `let {$x}: Pt = ...` pattern annotations
    are checked by `alias-verdict` (no inline `record`/`any`/raw scalar after a
    pattern); untyped patterns still get the non-0.118 typing-law WARN
    (`untyped-bindings`, advisory typing habit — unchanged).
  - AST leg (`~/.zcode/hooks/ast/ast-nu.mjs`): ignores `ctrl_if` shapes
    overlapping `ERROR` nodes so the pre-0.118 tree-sitter grammar's `ERROR`
    recovery on destructuring patterns never causes false `nested-if` or
    `dispatch-chain` denials — while real nested `if`s and chains still deny.
- **`nushell-law.nu` (`PreToolUse` on `Bash`):**
  - DENY `stream-self-truncate`: uncollected external `cat` piped into `save -f`
    of the same path (`collect` before `save` or different target allowed).
  - DENYs the **same 14 rule names above** with matching predicates and
    messages, so inline `nu -c` and Bash pipelines get the exact `.nu` lockdown
    (countdown ranges anchored at command/`in` position via `bash-descending`
    so a prose mention like `git commit -m "... 7..2 ..."` stays legal).
  - Existing 2-minute law still routes `brew update`, `brew upgrade`,
    `agent-brain index` through `fleet tab`.
- **`lib/run-nu.nu` (used by `oracle-compile` and `test.nu`):**
  - `self-truncate` and `self-overwrite` exempt pipelines with `collect`
    before `save`, and `stream-self-truncate` flags external `^cat` into
    forced `save` of same path without `collect`.
  - `headline` runs `ansi strip` before matching so real colored `×` lines
    match the marker branch and return a clean message.
- **Precedence note (`nu-law` stages run typing → logging → alias → lint →
  `verdict-0118`):** to reach `verdict-0118` on `def-param-pattern`, type the
  parameter (`def f [{$a}: Pt]: nothing -> nothing { $a }`) so `typing-verdict`
  doesn't stop first on an untyped param. `oracle-compile.nu` (PostToolUse,
  advisory) separately reports every `--ide-check` parse/type error on the
  0.118.0 compiler after each write.
