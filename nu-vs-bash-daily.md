# Nu vs bash — daily-driver recipes, verified live

Four problems a programmer actually hits, each solved in one Nu pipeline on
real data (the owner's fleet, 20/11/2026). The point of the note is the
COMPOSITION ORDER made visible: which recipes need only builtins (most),
where nushell-fp earns its seat (two true gaps), and what bash would need.

## 1. "Which repo was I touching?" — fleet commit census [verified 0.117]

Builtins only — `each` IS the functional primitive; the gap-check law says
builtin first, and here the builtin list ends the search (no nushell-fp).

```nu
['agent-brain' 'bot' 'kap' 'zcode-bot-kotlin' 'nushell-fp'] | each {|repo|
  {repo: $repo, commits_14d: (git -C $'/Users/lattenero/Projects/($repo)' log --since='14 days ago' --format=%h | lines | length)}
} | sort-by commits_14d --reverse
```

bash: `for r in ...; do echo "$r $(git -C ... | wc -l)"; done | sort -k2 -rn` —
text shaped, quoting on paths with spaces, no table.

## 2. Your own services as structured data — `http get` + deep-safe access [verified 0.117]

`http get` returns a RECORD, not text: no jq, no quoting. Native `?` covers
ONE level; for deep paths with a default, nushell-fp `json.nu get-in`:

```nu
use ~/Projects/nushell-fp/mods/json.nu *
let h: record = (http get http://127.0.0.1:8765/health)
{present: ($h | get-in [config glm model] 'unset'), missing: ($h | get-in [config postgres host] 'whole-branch-missing')}
```

A nonexistent branch yields the default instead of crashing mid-pipeline —
parse-don't-validate applied to config access.

## 3. Running totals — `scanl` (NO builtin prefix-sum) [verified 0.117]

Per-day commits with a cumulative column. `zip-with` glues the scan back:

```nu
use ~/Projects/nushell-fp/mods/list.nu *
let days: list<record> = (git -C /Users/lattenero/Projects/agent-brain log --since='14 days ago' --date=short --format=%ad
  | lines | group-by | items {|d, cs| {date: $d, commits: ($cs | length)}} | sort-by date)
let cums: list<int> = ($days | get commits | scanl {|acc, x| $acc + $x} 0 | skip 1)
$days | zip-with $cums {|d, c| {date: $d.date, commits: $d.commits, running_total: $c}}
```

bash: awk stateful accumulation, one per column, no reuse.

## 4. One-pass split — `partition` (two `where` = two passes) [verified 0.117]

Weekday vs weekend commits from the same series, one traversal:

```nu
let split: record = ($days | partition {|r| ($r.date | into datetime | format date '%u') not-in ['6' '7']})
{weekdays: ($split.yes.commits | math sum), weekend: ($split.no.commits | math sum)}
```

bash: two grep/awk passes, or one pass writing two files.

## The proof rule

A claim that "FP is being applied" must name WHERE each layer entered: builtin
(demos 1), nushell-fp gap-filler (2, 3, 4), or plain code (none needed here).
Forcing nushell-fp where a builtin exists is the same violation as skipping
it where the gap is real — `use ~/Projects/nushell-fp/mods/json.nu *` (with
the star) is how exports import; a bare `use` brings the module name only.
