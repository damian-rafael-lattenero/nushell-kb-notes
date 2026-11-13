#!/opt/homebrew/bin/nu
# update-kb.nu — actualizar el mirror oficial de Nushell y reindexar el brain.
# Uso: nu update-kb.nu [--skip-index]
# Patterns usados: complete para externals (exit_code/stdout/stderr), error make
# para fallos, run-external para path dinámico — ver notes/reactive-jobs.md.

const OFFICIAL = "/Users/lattenero/Projects/nushell-kb/official"
const INDEX_BIN = "/Users/lattenero/Projects/agent-brain/core/build/install/agent-brain/bin/agent-brain"

def main [--skip-index]: nothing -> nothing {
    let before = (git -C $OFFICIAL rev-parse --short HEAD | complete)
    if $before.exit_code != 0 {
        error make {msg: $"no se puede leer HEAD del mirror: ($before.stderr | str trim)"}
    }
    let pull = (git -C $OFFICIAL pull --ff-only | complete)
    if $pull.exit_code != 0 {
        error make {msg: $"git pull falló: ($pull.stderr | str trim)"}
    }
    let after = (git -C $OFFICIAL rev-parse --short HEAD | complete | get stdout | str trim)
    if $after == ($before.stdout | str trim) {
        print $"mirror sin cambios ($after)"
    } else {
        print $"mirror actualizado ($before.stdout | str trim) → ($after)"
    }
    if $skip_index {
        print "index omitido (--skip-index)"
        return
    }
    let idx = (run-external $INDEX_BIN "index" | complete)
    if $idx.exit_code == 0 {
        print $"index ✓ ($idx.stdout | lines | last 3 | str join ' | ')"
    } else {
        error make {msg: $"index falló: ($idx.stderr | lines | last 3 | str join ' | ')"}
    }
}
