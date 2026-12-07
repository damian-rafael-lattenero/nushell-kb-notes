#!/opt/homebrew/bin/nu
# update-kb.nu — update the official Nushell mirror and reindex the brain.
# Usage: nu update-kb.nu [--skip-index]
# Patterns used: complete for externals (exit_code/stdout/stderr), error make
# for failures, run-external for a dynamic path — see notes/reactive-jobs.md.

const OFFICIAL = "/Users/lattenero/Projects/nushell-kb/official"
const INDEX_BIN = "/Users/lattenero/Projects/agent-brain/core/build/install/agent-brain/bin/agent-brain"

export type HeadText = string
export type Flag = bool
export type MessageText = string

# git's HEAD bytes cross once, trimmed.
export def short-head [raw: HeadText]: nothing -> HeadText {
    $raw | str trim
}

# Did the mirror move? Pure: both snapshots are plain strings.
export def unchanged? [before: HeadText, after: HeadText]: nothing -> Flag {
    (short-head $before) == (short-head $after)
}

# The one line the update prints, pure and total over the pair.
export def mirror-line [before: HeadText, after: HeadText]: nothing -> MessageText {
    if (unchanged? $before $after) {
        $"mirror unchanged (short-head $after)"
    } else {
        $"mirror updated (short-head $before) → (short-head $after)"
    }
}

def main [--skip-index]: nothing -> nothing {
    let before = (git -C $OFFICIAL rev-parse --short HEAD | complete)
    if $before.exit_code != 0 {
        error make {msg: $"cannot read the mirror's HEAD: ($before.stderr | str trim)"}
    }
    let pull = (git -C $OFFICIAL pull --ff-only | complete)
    if $pull.exit_code != 0 {
        error make {msg: $"git pull failed: ($pull.stderr | str trim)"}
    }
    let after = (git -C $OFFICIAL rev-parse --short HEAD | complete | get stdout)
    print (mirror-line $before.stdout $after)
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
