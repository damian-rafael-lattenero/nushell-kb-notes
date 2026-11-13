# Paren-wrapped `let` law [verificado 0.116.1]

**The rule.** In Nushell, `let` is a statement, not an expression. Wrapping it
in parentheses — `(let x = ...)` — is always a parse error ("variable not
found" at the use site), and even where it parses the binding dies when the
paren closes. Discovered by recurrence: 6 failures in one session
(2026-11-08), always inside multi-inspection `nu -c` blocks.

**THE one solution (owner's standing order, applied mechanically).**

- ONE top-level `let` binding: inline `nu -c 'let x = ...; ...'` is fine.
- A SECOND binding, or any doubt: STOP — write a `.nu` script file and run
  `nu scripts/whatever.nu`. Every script-file attempt in the session ran
  clean on the first try; every inline multi-`let` block failed at least once.

**Mechanical enforcement.** `~/.zcode/hooks/nushell-law.nu` (PreToolUse Bash)
DENIES any command whose payload matches `\(\s*let\b` with exit 2 and the
remedy message. Known false-positive: the pattern inside QUOTED literal text
(e.g. saving a law that mentions the pattern) — pass such texts through a
file (`memory save decision (open --raw law.txt | str trim)`).

**Related verified gotchas.** Parens inside `$"..."` interpolate as commands
(prose must not carry parens); tilde in value position parses as a command
(`path expand` or `$env.HOME`); assignments cannot wrap `print` (it returns
nothing). See `typing-law.md` and `parse-stdin-gotchas.md`.
