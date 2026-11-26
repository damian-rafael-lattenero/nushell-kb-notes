# The nu-only law — never bash, not even `^bash -c`

**Verified 0.117.0 · 2026-11-26 · owner order after watching a session escape to bash repeatedly.**

The Bash tool of ZCode runs Nushell (`nu -l -c` inside), and the owner's
terminal is Nushell too (Ghostty `command = nu`). There is no bash to reach
for: the fleet speaks one typed shell.

## The law

- Never run bash or zsh — not even the `^bash -c '...'` escape an earlier law
  allowed for POSIX-only tools. The escapes were habit, not need.
- A POSIX tool is an external binary: call it bare from nu.
  - `^git -C ~/Projects/kap status`
  - `^rg --color never pattern path`
  - `^python3 -I /tmp/script.py` (a file, never a heredoc)
  - `'SELECT …' | ^docker exec -i agent-brain-pg psql -U brain -d agent_brain -At -f -`
- A block that grows — multi-line python, heredocs, heavy quoting — becomes a
  `.nu` or `.py` FILE that nu runs. Same rule as the `nu -c` ban: if it needs
  quoting gymnastics, it wants to be a file.
- The sandbox trap: `nu ls` returns an EMPTY table outside the session's
  working directories. That is the sandbox, not the filesystem — use `^ls`,
  `^find` or `git ls-files`. The empty table is what pushed the first sessions
  toward bash; the escape was the wrong cure.

## Why it holds

One shell means one quoting model, one type system, one place for the hooks to
guard. Every bash escape re-opens the doors the fleet closed: POSIX word
splitting, untyped output, hooks that do not fire. The typed pipeline ends at
the binary boundary (`^tool`), and the data crossing it is strings you parsed
on purpose.
