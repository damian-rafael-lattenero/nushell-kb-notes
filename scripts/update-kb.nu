#!/opt/homebrew/bin/nu
# update-kb.nu — update the official Nushell mirror and reindex the brain.
# Usage: nu update-kb.nu [--skip-index]
# Patterns used: complete for externals (exit_code/stdout/stderr), error make
# for failures, run-external for a dynamic path — see notes/reactive-jobs.md.

const OFFICIAL = "/Users/lattenero/Projects/nushell-kb/official"
const INDEX_BIN = "/Users/lattenero/Projects/agent-brain/core/build/install/agent-brain/bin/agent-brain"

def main [--skip-index]: nothing -> nothing {
    let before = (git -C $OFFICIAL rev-parse --short HEAD | complete)
    if $before.exit_code != 0 {
        error make {msg: $"cannot read the mirror's HEAD: ($before.stderr | str trim)"}
    }
    let pull = (git -C $OFFICIAL pull --ff-only | complete)
    if $pull.exit_code != 0 {
        error make {msg: $"git pull failed: ($pull.stderr | str trim)"}
    }
    let after = (git -C $OFFICIAL rev-parse --short HEAD | complete | get stdout | str trim)
    if $after == ($before.stdout | str trim) {
        print $"mirror unchanged ($after)"
    } else {
        print $"mirror updated ($before.stdout | str trim) → ($after)"
    }
    if $skip_index {
        print "index skipped (--skip-index)"
        return
    }
    let idx = (run-external $INDEX_BIN "index" | complete)
    if $idx.exit_code == 0 {
        print $"index ✓ ($idx.stdout | lines | last 3 | str join ' | ')"
    } else {
        error make {msg: $"index failed: ($idx.stderr | lines | last 3 | str join ' | ')"}
    }
}
