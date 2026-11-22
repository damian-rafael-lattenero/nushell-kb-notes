# Tipado estático: LA ley para todo código Nushell

[verificado 0.116.1] — cada forma probada en vivo con `nu -c` el 6/11.
Ley del owner: **tipado fuerte siempre y en todo lugar** — el parser lo ACEPTA sin tipos,
por eso existe esta norma y el hook que la hace mecánica (`~/.zcode/hooks/nushell-typing.nu`).

## Reglas duras

- **Todo `def` lleva params tipados + firma de entrada/salida**:
  `def f [k: int, --verbose, --out: path]: nothing -> string { ... }`
  Sin firma IO = rechazado por la ley (el parser lo tolera, la ley no).
- **`let`/`const`/`mut` anotados** cuando el tipo no es evidente a primera vista:
  `let x: int = 5` · `const K: int = 7` · `mut y: string = 'a'` (las tres formas, verificadas).
- **Premio de la firma IO**: se CHEQUEA en parse-time — un body que no produce el tipo
  declarado muere con `nu::parser::output_type_mismatch` (verificado: `def z []: nothing -> int { }` = exit 1).
  Anotar la firma convierte `nu-check` en chequeo estático real.
- **Cierres con param tipado SOLO vía `do {|n: int| ...}`** (verificado). En builtins de
  filtro (`each`, `where`...) anotar el param es **parse error**: «parameter needs to be
  'any' instead of 'int'» — la firma del builtin ya declara el tipo del param.
- Tipos compuestos y uniones: `list<string>`, `record<a: int, b: string>`,
  `table<n: string, s: filesize>`, `oneof<int, string>`; múltiples firmas IO:
  `def f []: [nothing -> list, range -> list] { [] }` (verificado).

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

- `try/catch` NO atrapa errores de parseo: si un test de sintaxis falla al parsear,
  mata TODO el `nu -c` — probar cada forma en su propio `nu -c` aislado.
- Tipos solo-de-signatura (`path`, `directory`, `glob`, `cell-path`) anotados en un
  `let` degradan a `string` ($p | describe → string): úsanlos en params de `def`, no en bindings.
- Flag sin anotación = bool (presencia); flag tipada no pasada = `null`.

## El sistema de tipos oficial (barrido web 6/11)

Nu es **strongly typed + gradually typed** (lang-guide/types/00_types_overview):
tipos estrictamente forzados, y el desarrollador elige dónde anotar — esta ley elige: en todos lados.

- **Desde 0.114 (julio 2026) "the type checker got new glasses"**:
  - `enforce-runtime-annotations` pasó a **opt-out**: las anotaciones de asignación se
    chequean EN RUNTIME por defecto (opt-out con `nu --experimental-options '[enforce-runtime-annotations=false]'` — PROHIBIDO por ley).
  - `let x: int = 'hola'` con RHS de tipo conocido = **error de PARSEO** (verificado:
    «expected int, found string»); con tipo desconocido lo agarra el runtime check.
  - El chequeo de operadores entiende `oneof` (acepta si ALGÚN tipo del union es válido; el error queda para el runtime).
  - **El type checking/inferencia DENTRO de un `def` se ve beneficiado por su firma IO**:
    anotar la firma mejora la inferencia del body (segunda razón para la firma obligatoria).
- Historia: record type annotations desde 0.80; `let` annotations desde la era 0.108;
  sistema completo de firmas/compuestos/union en 0.114-0.116.
- Referencias: lang-guide `type_signatures.md` (canónica), book `custom_commands.html`
  (Type checks are a parser feature), blog 0.114 (`type system improvements` + `enforce-runtime-annotations`),
  issue nushell#11108 (proper type system), repo comunitario `hustcer/nushell-craft`
  (35 errores comunes + type guards + null safety — candidato a indexar en el brain).

## Enforcement mecánico (esta máquina)

`~/.zcode/hooks/nushell-typing.nu` (PreToolUse Edit|Write sobre .nu):
- DENY: def sin firma IO · param sin `: tipo` · variable declarada con guión (`let x-y`).
- WARN: let/const/mut sin anotación · prosa entre paréntesis dentro de `$"..."` (gotcha ×4 del 6/11).
- Los archivos del propio sistema (`~/.zcode/hooks/*.nu`) cumplen la ley: mains con
  `def main []: nothing -> nothing` y bindings anotados.

## Referencia

Fuente canónica: `nushell-kb/official/lang-guide/chapters/types/type_signatures.md`
(The infix type operators; Type annotations for flags).
