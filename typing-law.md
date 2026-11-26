# Static typing: THE law for all Nushell code

[verified 0.116.1] — each form tested live with `nu -c` on 6/11.
Owner's law: **strong typing always and everywhere** — the parser ACCEPTS it without types,
which is why this rule and the hook that makes it mechanical exist (`~/.zcode/hooks/nushell-typing.nu`).

## Hard rules

- **Every `def` carries typed params + an input/output signature**:
  `def f [k: int, --verbose, --out: path]: nothing -> string { ... }`
  No IO signature = rejected by the law (the parser tolerates it, the law does not).
- **Annotated `let`/`const`/`mut`** when the type is not evident at first glance:
  `let x: int = 5` · `const K: int = 7` · `mut y: string = 'a'` (all three forms, verified).
- **The IO signature's payoff**: it is CHECKED at parse-time — a body that does not produce the
  declared type dies with `nu::parser::output_type_mismatch` (verified: `def z []: nothing -> int { }` = exit 1).
  Annotating the signature turns `nu-check` into a real static check.
- **Closures with a typed param ONLY via `do {|n: int| ...}`** (verified). In filter
  builtins (`each`, `where`...) annotating the param is a **parse error**: «parameter needs to be
  'any' instead of 'int'» — the builtin's signature already declares the param's type.
- Composite types and unions: `list<string>`, `record<a: int, b: string>`,
  `table<n: string, s: filesize>`, `oneof<int, string>`; multiple IO signatures:
  `def f []: [nothing -> list, range -> list] { [] }` (verified).

## 0.117: type aliases with the `type` keyword [verified 0.117.0 on 13/11]

- `type Pt = record<x: int, y: int>` — composable (`type Polygon = list<Point>`),
  valid in params, flags, I/O signatures and `let`/`mut`/`const`. The law updates:
  **named types for real domains** (`type DeployResult = record<ok: bool, ...>`)
  instead of repeating the record three times.
- Module export: `export type T = ...` — a bare `use mod` does NOT import aliases
  (commands only); import them by name or in a list. Verified: a def whose signature
  uses a module alias runs fine after `use m` when the alias rides the command.
- **`type` is a reserved keyword** (0.117): `def type []` = parse error
  `nu::parser::name_is_keyword`. Rename commands/aliases/externs named `type`;
  the external is `^type`.
- **Positional-param trap [verified]**: `def fx [p: Pt]: Pt -> int { $p.x }` compiles,
  but `value | fx` does NOT fill `p` (positional ≠ input) → parse error
  `missing_positional` ("Usage: fx <p>"). Pipeline law: `def fx []: Pt -> int { $in.x }`.
  Alias param + I/O signature together: only if the param will be passed POSITIONALLY.
- **`alias` does NOT define types [verified 0.117.0 on 21/11]**:
  `alias DeployLeg = record<name: string>` parses but every USE fails with the
  revealing error «a type alias must be defined with `type Name = <type>`» —
  the parser's own message taught the keyword.
- **Union type aliases do NOT parse yet [verified 0.117.0 on 21/11]**:
  `type LegKind = "pnpm" | "gradle"` → «extra tokens» error. Until the grammar
  grows it, the kind discipline lives in the data rows (a `kind` column + the
  scheduling policy reading it — the zcode-deploy-all pattern).
- **Nullable record fields [verified 0.117.0 on 22/11]**: `oneof<string, nothing>`
  is the nullable field arm that WORKS inside `record<...>` —
  `type FamilyRule = record<pattern: string, family: oneof<string, nothing>>`
  accepts both `"logi-family"` and `null`. A bare `null` literal against a
  plain `string` field FAILS the parse (measured: `let x: R = {a: 'p', b: null}`
  with `b: string` = exit 1). Also measured: `-> list<RowAlias>` signatures
  accept table bodies (a table satisfies its row-alias list), `closure` works
  as a field/param type, and a record literal **MISSING the key** does NOT
  satisfy a `oneof<..., nothing>` field — the nullable arm needs the key
  present (explicit `xfail: false` beats an optional key).
- **Nullable lets cannot carry path [verified 0.117.0 on 22/11]**: the
  signature-only types degrade in `let` bindings (the known trap) — and the
  union with `nothing` inherits it: `let k: oneof<path, nothing> = null` parses,
  but `= /tmp` (a path VALUE) is a runtime/parse rejection; `oneof<string, nothing>`
  with a path value fails too. A nullable path binding keeps the plain
  `path` annotation (null rides as `null` unannotated) or the string form.
- **Row + book aliases compose [verified 0.117.0 on 22/11]**: name the ROW
  and the LIST separately — `type DetailRule = record<when: closure, render: closure>`
  then `type DetailRules = list<DetailRule>` (closure-typed fields compose
  fine). This kills the inline `list<record<when: closure, ...>>` at
  predicate-table sites: the rule book reads as a domain word, not a shape.
  Lived proof: health-check + brain-sentinel DetailRules (agent-brain
  2bc18d7).
- **Nullable-arm rows resist the annotation [verified 0.117.0 on 22/11]**:
  a dispatch-table literal whose payload field is `null` in some rows and a
  record in others infers `table<keep: oneof<nothing, Res>, ...>` — an
  explicit `list<record<keep: Res, ...>>` annotation REJECTS that union
  (runtime annotation check). Leave such table bindings inference-typed and
  guard the null arm after (or make the payloads thunks so every row's type
  matches). Lived: nushell-fp result-join (types.nu).
- **OWNER LAW (22/11): ALWAYS type aliases.** Every non-trivial record/list
  shape in a signature gets a `type` alias — the no-opaque-types law satisfied
  by the language itself. Lived proof: `zcode-deploy-all.nu` ee33399
  (DeployLeg/DeployWave/LegVerdict/LegVerdicts), live-validated by the 22/11
  wave. Mechanical layer: `nushell-typing.nu` gains a MEDIUM warn on deep
  anonymous `record<...>` (>2 fields) in def signatures.

## Gotchas

- `try/catch` does NOT catch parse errors: if a syntax test fails to parse,
  it kills the WHOLE `nu -c` — test each form in its own isolated `nu -c`.
- Signature-only types (`path`, `directory`, `glob`, `cell-path`) annotated in a
  `let` degrade to `string` ($p | describe → string): use them in `def` params, not in bindings.
- A flag without an annotation = bool (presence); a typed flag that is not passed = `null`.

## The official type system (web sweep 6/11)

Nu is **strongly typed + gradually typed** (lang-guide/types/00_types_overview):
types strictly enforced, and the developer chooses where to annotate — this law chooses: everywhere.

- **Since 0.114 (July 2026) "the type checker got new glasses"**:
  - `enforce-runtime-annotations` became **opt-out**: assignment annotations are
    checked AT RUNTIME by default (opt-out with `nu --experimental-options '[enforce-runtime-annotations=false]'` — PROHIBITED by law).
  - `let x: int = 'hola'` with a known-type RHS = **PARSE error** (verified:
    «expected int, found string»); with an unknown type the runtime check catches it.
  - The operator check understands `oneof` (it accepts if SOME type of the union is valid; the error is left for the runtime).
  - **Type checking/inference INSIDE a `def` benefits from its IO signature**:
    annotating the signature improves the body's inference (the second reason for the mandatory signature).
- History: record type annotations since 0.80; `let` annotations since the 0.108 era;
  the complete signature/composite/union system in 0.114-0.116.
- References: lang-guide `type_signatures.md` (canonical), book `custom_commands.html`
  (Type checks are a parser feature), blog 0.114 (`type system improvements` + `enforce-runtime-annotations`),
  issue nushell#11108 (proper type system), community repo `hustcer/nushell-craft`
  (35 common errors + type guards + null safety — a candidate to index in the brain).

## Mechanical enforcement (this machine)

`~/.zcode/hooks/nushell-typing.nu` (PreToolUse Edit|Write on .nu):
- DENY: def without an IO signature · param without `: tipo` · variable declared with a hyphen (`let x-y`).
- WARN: let/const/mut without an annotation · prose in parentheses inside `$"..."` (gotcha ×4 of 6/11).
- The system's own files (`~/.zcode/hooks/*.nu`) obey the law: mains with
  `def main []: nothing -> nothing` and annotated bindings.

## Reference

Canonical source: `nushell-kb/official/lang-guide/chapters/types/type_signatures.md`
(The infix type operators; Type annotations for flags).
