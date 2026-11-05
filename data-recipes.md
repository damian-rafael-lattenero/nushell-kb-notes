# Recetas de datos: lists, records, tables

## Acceso y selección

```nu
let t = [[name age]; [ana 30] [beto 25] [caro 35]]
$t | select name            # SOLO esas columnas (tabla)
$t | get name               # lista de valores de la columna
$t | reject age             # todas menos
$t.1                        # fila 1 (record)
$t.name                     # columna como lista
$t | first | $'($in.name)'  # record de fila
```

`get` con múltiples segmentos navega: `$t | get 0.name`. Cell paths: `$t.0.name`,
con `?` opcional para no explotar.

## Filtrar / ordenar / dedupe

```nu
$t | where age > 26
$t | where name =~ '^a'           # regex
ls | where type == dir | sort-by modified | reverse
[3 1 2] | sort                     # natural
$t | sort-by age --reverse
[1 1 2] | uniq
[[k v]; [a 1] [b 1] [a 2]] | uniq-by k   # queda el primero por clave
```

## Transformar

```nu
[1 2 3] | each {|x| $x * 2 }            # [2 4 6]
[1 2 3] | each {|x| if $x == 2 { null } else { $x * 10 } } | compact   # [10 30] skip condicional
# NO hay continue/break dentro de closures de each: son de loops y dan error
# de compilación (nu::compile::not_in_a_loop) [verificado 0.116.1]
[1 2 3] | reduce {|it, acc| $acc + $it }  # fold: it, acc
[1 2 3] | reduce -f 0 {|it, acc| $acc + $it }
1..5 | enumerate                          # [{index, item}]
[[a 1] [b 2]] | each {|p| $p.0 }          # acceso posicional
$t | update age {|row| $row.age + 1 }
$t | insert dept 'dev'
$t | upsert age 40                        # inserta o actualiza
[1 [2 3]] | flatten                       # [1 2 3]
{a: 1} | items {|k, v| $"($k)=($v)" }
```

`par-each` = each en paralelo (pool de threads; en 0.116 los pools encadenados ya
no se deadlockean). Para CPU-bound pesado vale la pena; para IO chico, each.

## Agregar y agrupar

```nu
[1 2 3] | math sum
$t | group-by age          # record de tablas por clave
$t | group-by age | to nuon
ls | length
[1 2 null] | compact       # saca nulls
```

## Strings y formatos

```nu
'a,b,c' | split row ','
'a-b' | split column '-'   # tabla con columnas column0, column1
'  x ' | str trim
'abc' | str upcase | str contains 'B'
1..3 | str join ','        # no: str join necesita strings → 1..3 | each into string | str join
'2026-01-15' | into datetime | format date '%d/%m'
'42' | into int | into string
'{a: 1}' | from json | to nuon
open data.json | get items | to csv --noheaders
```

## Fechas y duraciones

```nu
(now) - 1hr                # datetime
$'hace (2day ago | format date %Y)'
5sec + 1sec                # 6sec (durations se suman)
(now) > (1day ago)         # true
```

## IO común

```nu
open file.json | get x               # parsea por extensión (json/toml/yaml/csv/xml)
open --raw file.txt | lines          # texto crudo por líneas
open --raw bin.dat | into binary
'contenido' | save out.txt           # save crea/deshace (sin --raw sobrescribe)
'linea' | save --append log.txt
http get https://api.example.com | get data
echo $nu.home-path
```

## glob y filesystem

```nu
glob '**/*.nu'                # lista de paths (lazy-safe)
ls **/*.md | length
mkdir a/b
rm -rf dir                    # rm de nu PIDE confirmación con wildcard por defecto en REPL
which nu | first | get path
```
