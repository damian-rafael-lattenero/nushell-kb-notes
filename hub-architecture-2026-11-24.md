# The fleet's script hub — one repo, one door, one law

[verified 0.117.0, 2026-11-24, building `~/Scripts` in one arc]

`~/Scripts` is the single home for the machine's Nushell. This note records
the shape, the reasons, and the six traps the move measured — so the next
agent does not re-derive them.

## The shape

```
~/Scripts/               public repo fleet-scripts (tag hub-v1)
  test.nu                the gate AND the fleet's one verification command
  scripts/<name>.nu      CLIs: effects at the edge
  scripts/fleet.nu       THE door: fleet <verb> [args...]
  scripts/hooks/         the 14 ZCode hooks (the canon)
  lib/<name>.nu          pure cores: answers from arguments alone
  tests/lib|scripts/     the proofs; tests/census.nu is the law
  nushell-fp/            the FP library, git subtree (history kept)
```

Consumption, and why each line is what it is:

| Consumer | Mechanism |
| --- | --- |
| .nu inside the hub | relative `use ../lib/x.nu *` |
| .nu inside a repo | ONE absolute `use /Users/lattenero/Scripts/lib/x.nu *` |
| Kotlin / TS / launchd | `fleet <verb> [args]` (a symlink at `~/.local/bin/fleet`) |
| interactive shell | one `fleet` alias in config.nu |
| nushell-fp | `use /Users/lattenero/Scripts/nushell-fp/mods/x.nu` |

`nu script.nu` and `nu -c` do NOT load env.nu/config.nu, so
`$env.NU_LIB_DIRS` bare-name imports work in an interactive shell and fail
under launchd. **Explicit paths are the contract**; the census verifies they
point inside the hub.

## The law (owner, 24/11)

Every operational `.nu` on the machine has a test. `tests/census.nu` walks the
roots (12 lines in `lib/census.nu` = the machine map), skips PATTERNS
(`venv/`, `archive/`, `build/`, `node_modules/`, `.git/`, `.worktrees/`,
`nushell-fp/`, `official/`, `*.nu-orphans-archive`, `disabled-graveyard/`) and
fails naming every script no test claims. A test claims scripts by

- `# covers: /absolute/glob/*.nu` (any number of lines, explicit scope), or
- the mirror convention: a `<name>.nu` inside a `tests/` dir of the SAME root.

Effect-only scripts get the structural proof (`lib/structural.nu`): parses,
shebang interpreter resolves (absolute path exists, or `/usr/bin/env X` finds
X on PATH), and no stale pre-restructure import survives. Anything richer
needs the script's own test.

## Six traps measured during the move

1. **A symlink breaks relative `use`.** A script invoked through a symlink
   resolves `use ../lib/x.nu` from the LINK's directory. `scripts/fleet.nu`
   therefore imports `/Users/lattenero/Scripts/lib/fleet.nu` absolutely — the
   one absolute import inside the hub. A symlink shim for the old
   `ram-clean.nu` path could never work either: a real wrapper script
   (`run-external $nu.current-exe <real>` in `def --wrapped main`) did.
2. **`path self` is parse-time only.** `let SELF = (path self)` is a runtime
   error ("can only run during parse-time"); `const SELF: path = (path self)`
   works, and `$SELF | path expand` at runtime resolves the symlink.
3. **`export const` + `use *` = `$NAME`.** Writing `CATEGORIES` bare in the
   importing file says `Command not found`; the constant is a variable.
4. **`$"..."` interpolates ANY parenthesis.** A human phrase like
   `"bot (retired)"` executes `retired`. Same for `((x)| length)` inside an
   interpolation — build the string by concatenation when parens are data.
5. **rg `-g` globs match the path AS GIVEN.** With an absolute search root a
   bare `modules/*/src/main/**` matched 0 files where the same tree had 16
   hits; anchoring with `**/modules/...` fixed it (`rg-glob` in
   `lib/audit-fp.nu`).
6. **Single-quoted strings do not interpret `\n`.** `'{"a":1}\n{"b":2}'` is
   ONE line and `from json` (lenient) hands back a string. Join literal lines
   with `(char nl)` in fixtures.

## Operational notes

- `fleet list` is the verb map; a new script is a new verb (glob discovery).
  The five deploy verbs + `healthcheck` are the only explicit rows.
- `nu ~/Scripts/test.nu` runs the hub, nushell-fp and every repo's tests
  through the census; `--ci` keeps only the runner-provable half (the
  `tests/scripts/` layer checks symlinks and config.nu).
- Hooks: `~/.zcode/hooks/*.nu` are symlinks into `scripts/hooks/`; the AST
  helper (`~/.zcode/hooks/ast/`) and the logs/state dirs stay machine-side.
- A deployed binary that pins an old script path needs a shim until its next
  deploy — the hub's `.gitignore` documents `ram-clean.nu` as exactly that.

## The deterministic catalogue layer (2026-12-29)

The verb list is also a deterministic "skill list" the harness and the LLM can
match against without a model call:

- **Catalogue edge** — `lib/catalog.nu`: `hub-commands` (glob `scripts/*.nu`
  plus the healthcheck alias), `catalog-rows` (reads each script source with
  `arguments-of` / `description-of`, the same rows `fleet list --json` prints),
  `catalog-all`. `scripts/fleet.nu` `listing-json` now reuses `catalog-rows`,
  so the JSON row shape (`name`, `kind`, `script`, `arguments`, `description`)
  is one definition.
- **Pure matcher** — `lib/fleet.nu`: `words-of` (lowercase, split on
  non-alphanumerics, drop 1-char tokens and stopwords: articles/prepositions,
  quantifiers/determiners `all any each every some more most other same
  current running`, `fleet`, generic commands, `file(s) script(s) tests`),
  `fold-of` (light singular fold for tokens len ≥ 5: strip one trailing `s`
  with `ss`/`us`/`is` guards — `worktrees`→`worktree`, `deploys`→`deploy`,
  `status` stays), `folded-tokens` (adds hyphen parts to args/desc tokens:
  `audit-then-clean` yields `clean`, `--dry-run` yields `dry`), `name-parts`
  (folded), `match-catalog` (exact verb name +20 on the raw token, folded
  name part +10, folded name substring len≥5 +8 with a `name:` tag — so a
  prefix like `health` reaches the hint band, while a 4-letter generic word
  like `work` never hits `worktree-sweep` — folded argument token +2,
  folded description token +1; `why` lists the evidence tags; ties break by
  name ascending), `hint-block` (strong hit = `name:` tag or score ≥8, top
  `limit` lines), `catalog-block` (sorted `name — description`, description
  clipped to 90 graphemes), `near-verbs` (shared name parts, score 10 each).
  Deterministic order: `sort-by name | sort-by {|m| 0 - $m.score}` — Nushell's
  `sort-by ... --reverse` is not a stable ascending-tie sort (measured).
- **Prompt battery** — `tests/lib/fleet-prompts.nu` runs real prompt phrases
  against the live catalogue (expected top verb + hint fired or silent) and
  checks every verb name ranks itself first (except the stopword-shaped
  `find`, the lookup tool). Regression rows: `Clean all the worktrees in my
  mac` → `worktree-sweep` (12, `args:clean name:worktree`); `Stop all de
  current deploys` → `deploy-stop` (20); `Check fleet health` → `healthcheck`
  (8); `run tests` and `zzzz nothing` stay silent.
- **`fleet find <words...> [--json]`** — `scripts/find.nu`: exit 0 with
  matches (table + `--json` rows with `score`/`why`), exit 1 when nothing
  matches (`--json` prints `[]`), exit 2 on no words (usage on stderr).
- **SessionStart** — `scripts/hooks/session-brain.nu` renders the full compact
  list after the memory block under
  `🧰 fleet catalogue — deterministic (fleet find <words> · fleet <verb> --help):`
  (fail-open: an empty/broken catalogue falls back to the legacy four lines).
- **Prompt-time matcher** — `scripts/hooks/fleet-catalog.nu` (symlinked in
  `~/.zcode/hooks/`, registered in `config.json` `UserPromptSubmit`, timeout
  5 s): reads the prompt, emits `additionalContext` with up to 3 strong
  matches (`🎯 fleet verbs matching this prompt ...`), stays silent
  otherwise, always exits 0.
- **Reuse gate** — `scripts/newscript.nu` refuses a name sharing a part with
  an existing verb (`close existing verbs: ...`) unless `--distinct`.
- **Reuse receipt (owner, 2026-12-29)** — every final answer ends with one
  line: `🧰 fleet reuse: <comma-separated hub verbs>` or `🧰 fleet reuse: none`;
  it counts catalogue verbs executed via `fleet <verb>` or their script path,
  excluding tests, hooks, repo scripts and `fleet find`. The rule rides the
  SessionStart REMINDER in `session-brain.nu`.
- **Byte vs grapheme** — `str length` counts UTF-8 bytes in 0.118;
  `str length -g` counts grapheme clusters. `clip` uses `-g` so the width
  matches `str substring`.
