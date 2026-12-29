# Data recipes: lists, records, tables

> **0.118.0 updates [verified 0.118.0 on 2026-12-29]:** destructuring patterns
> work in `let`/`each`/`reduce`/`for` (see below and
> [nu-0118-new-features.md](nu-0118-new-features.md)); `from csv`/`open *.csv`
> keep fields as **strings** by default (convert with `into int`); `join` keys
> require matching types; ranges count UP only (`5..1` is `[]` — use `1..5 |
> reverse`); `1..3 | str join ','` now works (`ranges` work as list input); for
> zoned dates use `date diff` for calendar units and `-` for exact duration, and
> `%:z` for numeric offset (see [version-diffs.md](version-diffs.md)).

## Access and selection

```nu
let t = [[name age]; [ana 30] [beto 25] [caro 35]]
$t | select name            # ONLY those columns (table)
$t | get name               # list of the column's values
$t | reject age             # all except it
$t.1                        # row 1 (record)
$t.name                     # column as a list
$t | first | $'($in.name)'  # row record
```

`get` with multiple segments navigates: `$t | get 0.name`. Cell paths: `$t.0.name`,
with an optional `?` so it does not blow up.

## Filter / sort / dedupe

```nu
$t | where age > 26
$t | where name =~ '^a'           # regex
ls | where type == dir | sort-by modified | reverse
[3 1 2] | sort                     # natural
$t | sort-by age --reverse
[1 1 2] | uniq
[[k v]; [a 1] [b 1] [a 2]] | uniq-by k   # the first one per key remains
```

## Transform

```nu
[1 2 3] | each {|x| $x * 2 }            # [2 4 6]
[1 2 3] | each {|x| if $x == 2 { null } else { $x * 10 } } | compact   # [10 30] conditional skip
# there is NO continue/break inside each closures: they belong to loops and raise an error
# of compilation (nu::compile::not_in_a_loop) [verified 0.116.1]
[1 2 3] | reduce {|it, acc| $acc + $it }  # fold: it, acc
[1 2 3] | reduce -f 0 {|it, acc| $acc + $it }
[[a b]; [1 2] [3 4]] | each {|{a: $x, b: $y}| $x * $y }   # 0.118 destructuring in closures → [2, 12] [verified 0.118.0]
[{x: 1, y: 10} {x: 2, y: 20}] | reduce --fold 0 {|{$x, $y}, acc| $acc + ($x * $y) }  # 0.118 destructuring in fold → 50 [verified 0.118.0]
1..5 | enumerate                          # [{index, item}]
[[a 1] [b 2]] | each {|p| $p.0 }          # positional access
$t | update age {|row| $row.age + 1 }
$t | insert dept 'dev'
$t | upsert age 40                        # inserts or updates
[1 [2 3]] | flatten                       # [1 2 3]
{a: 1} | items {|k, v| $"($k)=($v)" }
```

`par-each` = each in parallel (thread pool; in 0.116 chained pools no
longer deadlock). For heavy CPU-bound work it is worth it; for small IO, each.

## Aggregate and group

```nu
[1 2 3] | math sum
$t | group-by age          # record of tables per key
$t | group-by age | to nuon
ls | length
[1 2 null] | compact       # removes nulls
```

## Strings and formats

```nu
'a,b,c' | split row ','
'a-b' | split column '-'   # table with columns column0, column1
'  x ' | str trim
'abc' | str upcase | str contains 'B'
1..3 | str join ','        # on 0.118 ranges work as list input → "1,2,3" [verified 0.118.0]; on older nu: 1..3 | each {|i| $i | into string } | str join ','
'2026-01-15' | into datetime | format date '%d/%m'
'42' | into int | into string
'{a: 1}' | from json | to nuon
open data.json | get items | to csv --noheaders
open data.csv | into int qty | math sum qty   # 0.118: CSV fields are strings until converted!
```

## Dates and durations (0.118 zoned dates and `date diff`)

```nu
(now) - 1hr                # datetime (date now is now zoned on 0.118 — format for strings!)
'2025-03-29T12:33[America/New_York]'   # quote if you want a plain string; unquoted is a zoned date
2025-03-08T12:00[America/New_York] + 1day   # => next day 13:00 -04:00 (24h duration, zone offset recomputed)
(2026-03-08T12:00[America/New_York] - 2026-03-07T12:00[America/New_York]) == 23hr   # exact duration -> true
2025-12-25 | date diff 2025-03-01 --smallest day    # calendar diff -> {year: 0, month: 9, day: 24} (input minus arg!)
2025-03-09T12:00-04:00 | date diff 2025-03-08T12:00-05:00 --time-zone America/New_York --largest day --smallest hour   # {day: 1, hour: 0}
2025-03-29T12:33[America/New_York] | format date "%Z %:Q %:z"   # "EDT America/New_York -04:00" (%z/%:z offset, %Z abbrev, %:Q zone)
5sec + 1sec                # 6sec (durations add up)
(now) > (1day ago)         # true
```

## Common IO

```nu
open file.json | get x               # parses by extension (json/toml/yaml/csv/xml)
open --raw file.txt | lines          # raw text by lines
open --raw bin.dat | into binary
'content' | save out.txt             # save creates/undoes (without --raw it overwrites)
'line' | save --append log.txt
http get https://api.example.com | get data
echo $nu.home-path
```

## glob and filesystem

```nu
glob '**/*.nu'                # list of paths (lazy-safe)
ls **/*.md | length
mkdir a/b
rm -rf dir                    # nu's rm ASKS for confirmation with a wildcard by default in the REPL
which nu | first | get path
```
