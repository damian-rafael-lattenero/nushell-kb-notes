# Parseo y stdin: cuatro gotchas verificados construyendo hooks reales

[verificado 0.116.x] — salieron de escribir `~/.zcode/hooks/{session-brain,nushell-law}.nu`
(hooks de ZCode que leen un payload JSON por stdin y responden con exit code 0/2).
Todos verificados en vivo con `nu -c` antes de confiar; `nu-check` NO alcance a detectar 1 y 2.

## Reglas duras

- **En strings de interpolación `$"..."` los paréntesis son SIEMPRE subexpresiones**:
  `$"últimas ($K):"` interpola la variable; escribir `(últimas ($K))` intenta LLAMAR al
  comando `últimas` → `External command failed` en runtime. El parseo es válido, así que
  `nu-check` pasa. Paréntesis literales: escapar `\(` o reescribir sin ellos.
- **`or`/`and` no pueden abrir línea**: un booleano al inicio de línea se parsea como
  comando externo (`Command 'or' not found`). Encadenar en UNA línea, o armar una lista
  de bools y usar `any {|x| $x }` (además más legible con 4+ condiciones).
- **Un path con `~` en posición de asignación se parsea como comando externo**:
  `let f = ~/.zcode/foo` falla (`Command '~/.zcode/foo' not found`). La forma correcta:
  `let f = ('~/.zcode/foo' | path expand)` — `path expand` expande la tilde del string.
- **stdin en scripts**: `echo x | nu --stdin script.nu` deja el stdin en `$in` dentro de
  `main` (verificado). Sin `--stdin`, `$in` es `nothing` en `main` — pero `^cat | from json`
  adentro del script SÍ lee el stdin del proceso (el payload del hook). Para hooks que
  reciben JSON por stdin: `nu --stdin` + `$in | from json`; el fallback es `^cat`.

## Contexto

El flujo completo del hook: leer stdin JSON → decidir → exit code; salida de contexto como
`{ hookSpecificOutput: { hookEventName: '...', additionalContext: $txt } } | to json -r | print`
(el esquema es estricto: cualquier clave desconocida descarta el efecto; exit 0 silencioso
para permitir, exit 2 con el motivo por stderr para denegar).
