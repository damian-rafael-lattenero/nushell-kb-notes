# Nushell 0.117 traps hit while writing the write-guard hook [verified 0.117.0]

Measured live on 2026-11-16 while writing `agent-brain/hooks/write-guard.nu`
(a PreToolUse hook that queries the ZCode session store). Each line was a real
parse/runtime failure, then the fix. Complements
[traps-nu-fp-build-0117.md](traps-nu-fp-build-0117.md) — its `std/assert` trap
was re-hit here, see that note.

## 1. Interpolated strings parse a literal `(` as a subexpression

`$'...'` and `$"..."` interpolate only `(...)`, but ANY literal paren opens a
subexpression too:

```nu
# FAILS: "Command `full` not found" — the paren after "Read" starts a command
$'Do this: Read ($path) (full read), then resend.'
```

Fix: escape the parens (`\(`), keep prose paren-free, or build the text by
concatenation. The error points at the first word inside the paren, so it reads
like a missing command, not like a quoting problem.

## 2. There is no `path is-absolute` in 0.117

`help path` lists: `basename, dirname, exists, expand, join, parse,
relative-to, self, split, type`. `$p | path is-absolute` fails with
"extra positional argument ... Usage: path".

Fix: `$p =~ '^/'` (POSIX) or `$p | path expand` and compare.

## 3. sqlite3 from Nushell

```nu
let res = (do { ^sqlite3 $DB_PATH $q } | complete)   # check $res.exit_code, never trust stdout alone
```

- Escape SQL string literals by doubling `'` (`str replace -a "'" "''"`); do
  not mix shell quoting layers.
- One row, `|`-joined columns via `select a, b, c`: `$line | split row '|'`.
  A NULL column comes back as an EMPTY field, not as a missing column.
- JSON columns: `json_extract(data,'$.path')`; build the query by `str join`
  of literals, not `$"..."` (see #1).

## 4. File mtime in epoch seconds

`^stat -f %m $path` (macOS) → seconds. Second precision at worst
under-reports staleness (never invents it), which is the safe direction for a
guard. `(ls $path).0.modified` is a datetime; turning it into ms costs more
code than the guard needs.

## 5. Append a TSV line

```nu
mkdir ($LOG | path dirname)
([(date now | format date '%FT%T') $sid $tag $path] | str join "\t") ++ "\n" | save --append $LOG
```

`save --append` creates the file when missing; a list literal plus `str join`
dodges the interpolation trap in #1.

## 6. Hook payload fields (ZCode side, for the same script)

`PreToolUse` stdin carries BOTH naming styles: `session_id`/`sessionId`,
`tool_name`/`toolName`, `tool_input`/`toolInput`, plus `cwd` and a temp
`transcript_path`. Read the snake_case aliases — they are the Claude-compatible
contract; the camelCase ones are the internal primary.
