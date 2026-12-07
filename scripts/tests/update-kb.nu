# update-kb.nu — the mirror update. Unit: HEAD trimming, the changed?
# predicate and the one printed line. E2E: the real script with --skip-index
# against a stub `git` on PATH (unchanged, updated, pull-failed), so the
# official mirror, the network and the brain index are never touched.
# kind: unit
# kind: e2e
use std/assert
use ../update-kb.nu [short-head unchanged? mirror-line]

export type PathText = string
export type Paths = list<PathText>
export type ExitCode = int
export type OutputText = string
export type RunResult = record<exit_code: ExitCode, stdout: OutputText, stderr: OutputText>

const HERE: PathText = (path self)
const SCRIPT: PathText = ($HERE | path dirname | path dirname | path join 'update-kb.nu')

# ── unit: HEAD bytes and the comparison ──────────────────────────────────
assert equal (short-head "abc1234\n") 'abc1234'
assert equal (short-head '  abc1234  ') 'abc1234'
assert equal (unchanged? "abc1234\n" 'abc1234') true
assert equal (unchanged? "abc1234\n" "def5678\n") false
assert equal (mirror-line "abc1234\n" 'abc1234') 'mirror unchanged abc1234'
assert equal (mirror-line "abc1234\n" "def5678\n") 'mirror updated abc1234 → def5678'

# ── e2e fixture: a stub git (python: argv-safe, a per-run counter) ───────
let root: PathText = (mktemp -d)
let bin: PathText = ($root | path join 'bin')
mkdir $bin
let stubBody: Paths = [
    'import os, sys'
    'state = os.environ.get("STUB_STATE", "")'
    'mode = os.environ.get("STUB_GIT_MODE", "same")'
    'args = sys.argv[1:]'
    'if "rev-parse" in args:'
    '    nfile = os.path.join(state, "n")'
    '    n = int(open(nfile).read()) if os.path.exists(nfile) else 0'
    '    open(nfile, "w").write(str(n + 1))'
    '    print("def5678" if (mode == "moved" and n > 0) else "abc1234")'
    '    sys.exit(0)'
    'if "pull" in args:'
    '    if mode == "pull-fail":'
    '        print("stub: remote unreachable", file=sys.stderr)'
    '        sys.exit(1)'
    '    sys.exit(0)'
    'sys.exit(0)'
]
($"#!/usr/bin/python3" + (char nl) + ($stubBody | str join (char nl)) + (char nl)) | save -f ($bin | path join 'git')
^chmod +x ($bin | path join 'git')
let e2ePath: Paths = ($env.PATH | prepend $bin)

def run-update [st: PathText, mode: PathText]: nothing -> RunResult {
    let state: PathText = ($root | path join $st)
    mkdir $state
    (with-env { PATH: $e2ePath, STUB_STATE: $state, STUB_GIT_MODE: $mode } { ^$nu.current-exe -n $SCRIPT --skip-index } | complete)
}

# ── e2e 1: an unchanged mirror ───────────────────────────────────────────
let same: RunResult = (run-update 'same-state' 'same')
assert equal $same.exit_code 0 $same.stderr
assert ($same.stdout | str contains 'mirror unchanged abc1234') $same.stdout
assert ($same.stdout | str contains 'index skipped (--skip-index)') $same.stdout

# ── e2e 2: a moved mirror prints both heads ──────────────────────────────
let moved: RunResult = (run-update 'moved-state' 'moved')
assert equal $moved.exit_code 0 $moved.stderr
assert ($moved.stdout | str contains 'mirror updated abc1234 → def5678') $moved.stdout

# ── e2e 3: a failed pull is the hard error ───────────────────────────────
let broken: RunResult = (run-update 'broken-state' 'pull-fail')
assert equal $broken.exit_code 1 "a failed pull stops the update"
assert ($broken.stderr | str contains 'git pull failed') $broken.stderr

^rm -rf $root
print 'update-kb.nu ok — head/line unit, unchanged/updated/failed e2e'
