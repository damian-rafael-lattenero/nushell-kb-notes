# Data recipes: lists, records, tables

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
1..3 | str join ','        # no: str join needs strings → 1..3 | each into string | str join
'2026-01-15' | into datetime | format date '%d/%m'
'42' | into int | into string
'{a: 1}' | from json | to nuon
open data.json | get items | to csv --noheaders
```

## Dates and durations

```nu
(now) - 1hr                # datetime
$'(2day ago | format date %Y)'   # a relative date rendered as its year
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
