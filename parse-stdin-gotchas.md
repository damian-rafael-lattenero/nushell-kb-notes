# Parsing and stdin: four verified gotchas from building real hooks

[verified 0.116.x] — they came out of writing `~/.zcode/hooks/{session-brain,nushell-law}.nu`
(ZCode hooks that read a JSON payload from stdin and respond with exit code 0/2).
All verified live with `nu -c` before trusting them; `nu-check` did NOT manage to detect 1 and 2.

## Hard rules

- **In interpolation strings `$"..."` parentheses are ALWAYS subexpressions**:
  `$"últimas ($K):"` interpolates the variable; writing `(últimas ($K))` tries to CALL the
  command `últimas` → `External command failed` at runtime. The parse is valid, so
  `nu-check` passes. Literal parentheses: escape `\(` or rewrite without them.
- **`or`/`and` cannot open a line**: a boolean at the start of a line is parsed as an
  external command (`Command 'or' not found`). Chain on ONE line, or build a list
  of bools and use `any {|x| $x }` (also more readable with 4+ conditions).
- **A path with `~` in assignment position is parsed as an external command**:
  `let f = ~/.zcode/foo` fails (`Command '~/.zcode/foo' not found`). The correct form:
  `let f = ('~/.zcode/foo' | path expand)` — `path expand` expands the string's tilde.
- **stdin in scripts**: `echo x | nu --stdin script.nu` leaves stdin in `$in` inside
  `main` (verified). Without `--stdin`, `$in` is `nothing` in `main` — but `^cat | from json`
  inside the script DOES read the process's stdin (the hook's payload). For hooks that
  receive JSON over stdin: `nu --stdin` + `$in | from json`; the fallback is `^cat`.

## Context

The complete hook flow: read stdin JSON → decide → exit code; context output as
`{ hookSpecificOutput: { hookEventName: '...', additionalContext: $txt } } | to json -r | print`
(the schema is strict: any unknown key discards the effect; silent exit 0
to allow, exit 2 with the reason on stderr to deny).
