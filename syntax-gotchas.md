# Syntax and edge cases (gotchas)

The ones marked **[verified 0.116.1]** were confirmed by running on this machine.

## Quoting and shell layers

When invoking `nu -c '...'` from zsh, zsh's quoting applies first: a `'` inside
the nu script closes the zsh string. For non-trivial scripts: write to a
`.nu` file and run `nu file.nu`.

- `'...'` — literal, no escapes.
- `"..."` — supports escapes `\n`, `\t`, `\"`, `\$`.
- **Raw strings**: `r#'...'#` — single and double quotes without escaping [verified].
  With `#` inside: `r##'...'##`, etc.
- Backtick `` ` ``: strings with spaces as a command term.

## String interpolation

```nu
$"val: (1 + 2)"        # => val: 3  [verified 0.116.1]
$"campo: ($rec.attr)"  # subexpressions with ( )
$"($x | into int)"     # pipelines inside
```

## Division: `/` is float, `//` is floor [verified 0.116.1]

```nu
1 / 2    # => 0.5 (float)
7 // 2   # => 3 (int)
```

## null / nothing and optional cell paths

```nu
{x: {y: 1}} | get x.y       # => 1
let r = {a: {b: 1}}
$r.a.c?                      # => null (nothing), no error  [verified 0.116.1]
$r | get a.c?                # same with get
$null | is-null              # true — check with is-null, not with == null
```

Accessing a nonexistent field WITHOUT `?` is an error at runtime (it does not return null).

## Closures capture by value upon creation [verified 0.116.1]

See functions.md. Consequence: the callbacks of `each`/`where` do not see later rebinding
of variables. For state shared between iterations use `reduce`,
an external `mut` with care, or restructure the pipeline.

## Semicolon vs pipeline

- `a; b` — runs a, **discards its output**, runs b.
- `a | b` — passes a's output to b.
- A new line = a new pipeline. A pipeline returns the output of the last command.

## Externals vs builtins

- `^cmd` — forces the external even if a builtin/alias with that name exists.
- `run-external cmd args...` — dynamic construction of the command.
- An external that exits with code != 0 does NOT break the pipeline by itself: use
  `complete` (`cmd | complete` → `{exit_code, stdout, stderr}`) and decide.
- `do { cmd } | complete` captures ALL the output without dirtying stdout.

## Errors

```nu
try { comando } catch { |err| $err.msg }        # err is a record with msg/render
error make {msg: "algo explotó"}                 # raises our own error
error make {msg: "...", label: {text: "...", span: ...}}  # with span for parsing
```

## Typed literals

- Durations: `1sec 2min 500ms 1hr 1day 1wk`. Filesize: `10kb 5mb 2gb` (kb = 1000, kib = 1024).
- Dates: `2026-01-15`, `now`, `1day ago`; binaries: `0x[1f 2a]`.
- Ranges: `1..5` (includes 5), `1..<5` (excludes), `1..` (infinite), `..5`.
- Spread: `[ ...$lista ]` in list literals and `...$args` in calls.
- Lists: `[1 2 3]` (space) or `[1, 2, 3]`; records `{a: 1, b: 2}`; tables
  `[[a b]; [1 2] [3 4]]` (columns; rows).
- Record keys with spaces or symbols: `{ "mi clave": 1 }`, access `$r."mi clave"`.

## PATH and env

On macOS `$env.PATH` is a LIST:

```nu
$env.PATH = ($env.PATH | prepend '/usr/local/bin')
$env.FOO = 'bar'          # set
hide-env FOO              # unset
load-env {A: 1, B: 2}     # multiple set
```

## Parse-time vs runtime

- `def`, `export`, `use`, `source`, `const`, `alias` are resolved at PARSE time:
  they cannot depend on runtime variables (`source $path` with `let` fails —
  use `const path = ...` or the `--dependencies` flag of view source to inspect).
- `mut` + `for` can mutate in the same scope; closures do not see an external `mut`.

## try/catch does NOT catch parse or compilation errors [verified 0.116.1]

`try { 1..3 | str join "," } catch {...}` does NOT catch anything: `input_type_mismatch` is a
PARSE error and kills the whole script/`nu -c` before executing. The same for compilation
errors (`nu::compile::not_in_a_loop`). try/catch only covers RUNTIME errors.

## continue/break only in loops [verified 0.116.1]

Inside the closure of `each`/`par-each`, `continue` is a compilation error
(`nu::compile::not_in_a_loop`). Idiomatic conditional skip:
`each {|x| if $c { null } else { valor } } | compact`.

## save: content via pipeline, path as argument [verified 0.116.1]

`'contenido' | save out.txt` ✓. Inverting the order (`out.txt | save 'contenido'`) creates
SILENTLY a file whose name is the content. Verify the order when writing.

## Verified errors and edge cases

- `job send` to a nonexistent id → error "Job 999 not found" [verified].
- `str join` requires a list of strings; on a range it fails at PARSE time.
  Correct idiom: `1..3 | each {|i| $i | into string } | str join ','` [verified].
- Record keys with spaces: `{"mi clave": 7}` and access `$r."mi clave"` [verified].
- `group-by` returns a record whose keys are STRINGS of the values [verified].
- `split column` generates columns `column0, column1...` (rename afterwards if needed) [verified].
- Durations add up: `5sec + 1sec` → `6sec` [verified].
- Spread in lists: `[1 2 ...$resto]` [verified].
- `reduce -f <inicial>` to fold with an accumulator [verified].
- `uniq-by` keeps the first occurrence per key [verified].

## run-external and external flags [verified 0.116.1]

`run-external $BIN query X --k 1` does NOT compile: Nu parses `--k` as a flag OF
`run-external` (parse error `unknown_flag`). External flags go via spread:
`run-external $BIN ...["query", X, "--k", "1"]`. Same law [verified 0.116.1,
13/11]: `run-external $nu0117 "--version"` — flag-like args ALWAYS quoted
(variable or quoted string; the bare form parses as the builtin's own flag).

## A parenthesized pipeline as command head takes no arguments [verified 0.116.1, 13/11]

`($bin | path join nu) --version` is a parse error ("expected operator"): an `(...)`
as the head cannot take arguments. For a computed binary path:
`run-external $nu "--version"` (with the flag quoted, see the previous section).

## `nu` is a builtin variable [verified 0.116.1, 13/11]

`let nu = ...` = parse error `name_is_builtin_var` (`$nu` exists). Name it
`nu0117`, `nu_bin`, etc.

## `get` rest args swallow comparisons [verified 0.117.0, 13/11]

`get 0.auto_kill == true` → "column '==' is missing": `get` (rest args) claims
`==` and `true` as cell paths. Wrap in parens BEFORE comparing:
`(job list | where id == $j | get 0.auto_kill) == true`.

## `save --append` writes the string AS-IS — no trailing newline [verified 0.117.0, 13/11]

Successive `"line" | save --append f` calls GLUE into one line unless each
string carries its own `"\n"` (measured: a gitignore pattern ended up
commented out — appended straight onto the comment's line). Append with
`$"($line)\n"` or build the whole block and save once.

## `path type` returns null, and `null != ""` is TRUE [verified 0.117.0, 13/11]

`'/nonexistent' | path type` is null — NOT "". An existence check written as
`($p | path type) != ""` is TRUE for every MISSING path (a false-positive
machine: the old polling `wait-for-path` returned true instantly, always —
latent, no callers). Correct checks: `== null` for "anything exists",
`== "file"` / `== "dir"` for a specific type (the deploy's arming wait was
already immune by using `== "file"`).

## A bare word in expression position is a COMMAND CALL [verified 0.116.1, 13/11]

`let e: string = /bin/echo` does NOT bind the path string — it RUNS `/bin/echo`
with no arguments and binds the captured stdout. echo prints one newline and
captured external output has the trailing newline trimmed, so `$e == ""`
(looked like a "magic empty string"; it was a real execution). A bare path to a
real tool EXECUTES it: `let rg: string = /Applications/.../rg` ran rg with NO
arguments → rg exit 2 → the script died AT THE LET LINE, before any other
statement (a script that "fails before printing anything" may be executing a
bare binding). Probes: `/bin/echo hi` bare as a statement prints `hi`;
`let x = (/bin/echo hi)` → x = "hi" (len 2, newline trimmed). Elements INSIDE
list literals are VALUES, not calls: `let d: list<string> = [/some/dir]` keeps
the path strings intact. LAW: quote every path bound in `let`/`const`/`mut`;
bare words are for command calls only.

## Exports of scripts with shebang

A `.nu` script with `def main` runs main with the argv; without main, it runs the file
top-to-bottom. `nu --stdin`, `nu -c`, `nu script.nu` are the three entry points.

## complete vs command-not-found; spread of strings; typed signatures with teeth [verified 0.116.1]

Three edge cases confirmed live on 12/11/2026 while building a typed build script
(`~/Projects/cv/build.nu`):

- `do { ^cmd } | complete` does NOT capture command-not-found: it raises
  `nu::shell::external_command`. To probe whether a binary exists without dying:
  `try { run-external 'cmd' '--version' | complete } catch {|err| {exit_code: 127, stdout: '', stderr: $err.msg} }`.
- **Spread of a string = "Not a list"**: `run-external $c.0 ...$c.1` blows up when
  `$c.1` is a string element (the spread requires a real list). Correct idiom:
  `run-external $c.0 ...($c | skip 1)`.
- **Typed signatures have teeth at the tail**: a `nothing -> int` def whose
  last statement is a `fail` helper typed `nothing -> nothing` does not compile
  (`expected int, but command outputs nothing`), and `error make` does NOT unify either
  (probe: `def f []: nothing -> int { error make {...} }` = parse error
  `output_type_mismatch`). Structure the def so that every path produces the promised value
  (sentinel + validation in the caller) instead of relying on an early exit.

## A script in the current directory is not a command [verified 0.117.0, 17/11]

`deploy-daemon.nu` typed bare fails with `Command not found ... refers to a file
that is not executable`, even when the file is `-rwxr-xr-x` and its shebang
resolves: Nushell does not search the current directory (`.` is not in PATH) and
the hint is misleading. Measured on /tmp with an executable `t.nu`: bare `t.nu`
→ exit 1; `./t.nu` → prints `hi`; `nu t.nu` → prints `hi`.

```nu
./script.nu       # requires +x and a valid shebang
nu script.nu      # explicit interpreter, no +x needed
source script.nu  # runs in the current scope (defs/env leak) — not for deploys
```


## Bare expressions print NOTHING through a `-c` driver — use `print` [verified 0.117.0, 17/11]

ZCode's Bash tool now runs Nu directly (no `nu -c` wrapper). A bare final
expression produces no captured output there: `"hello"` and
`(ls dir | length)` print nothing at all, while `print "hello"` arrives.
The same holds for `nu -c '<bare expression>'` in a script — the value is
produced but not rendered. Diagnostics from an EXTERNAL binary do arrive
(`^rg` prints its matches on stdout), so the trap only bites nu-native
expressions. Law: anything you need to SEE goes through `print` (or
`| to text | print`), and for a command whose stderr matters use
`do { ... } | complete` and print the record's fields.

```nu
"hello"                 # no output through the tool
(ls /tmp | length)       # no output either
print (ls /tmp | length) # prints the number
```

## No `str repeat`; `string * n` is unsupported [verified 0.117.0, 18/11]

`"  " | str repeat 3` fails at parse time with `nu::parser::extra_positional`
(the hint says `str` — there is no repeat subcommand), and `"  " * 3` fails with
`operator_unsupported_type` (`*` does not work on strings). A recursive renderer
threads the PAD string down the recursion instead of converting a depth into
padding:

```nu
const PAD: string = "  "
def render-node [value: any, pad: string] {
    # children receive $pad + $PAD; no repetition operator needed
}
```


## Literal parentheses inside a `$"..."` interpolation are COMMANDS [verified 0.117.0, 18/11]

A double-quoted interpolated string treats every `(` as a SUBEXPRESSION. Prose
parentheses therefore become command calls and the parse dies (or the string
silently loses its parens). Measured three times in one night:
`$"chunk skip=($skip): ($n) hallazgo(s)"` → `Command 's' not found`;
`$"sin secretos (tree): ($dir)"` → `Command 'tree' not found`;
`$"select count(*) from ($table)"` → `Command '*' not found`.

Law: inside `$"..."` write NO literal parens — spell the word (`working tree`,
`hallazgos`) or concatenate (`"select count(*) from " + $table`). A plain
non-interpolated `"..."` is fine; only `$"` parses subexpressions.

## `glob` does NOT expand `~`; the home constant is `$nu.home-dir` [verified 0.116.1, 19/11]

`glob "~/Downloads/**/*.dmg"` returns an EMPTY list silently — no error, just no
matches (tilde is treated as a literal directory name). `$nu.home-path` does not
exist either (`column 'home-path' is missing`); the constant is `$nu.home-dir`.
Working forms: `glob $"($env.HOME)/Downloads/**/*.dmg"` or
`glob ($nu.home-dir | path join "Downloads" "**" "*.dmg")`.

Same session, app-launch recipe: the builtin `open` READS files, so launching a
macOS app needs the external `^open "/Volumes/X volume/X.app"`; multi-step
"mount if needed + open" logic does not fit an `alias` (single command call on
the right side) — it needs a `def` in config.nu.
