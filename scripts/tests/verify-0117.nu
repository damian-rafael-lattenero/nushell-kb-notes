# verify-0117.nu — the 0.117 live drills. Unit: the pure verdict (ERROR/OK
# are code predicates, any other expectation matches stdout exactly). E2E:
# the real script, running its 21 `nu -c` cases in this binary and printing
# the PASS/FAIL lines and the summary.
# kind: unit
# kind: e2e
use std/assert
use ../verify-0117.nu [judge]

export type PathText = string
export type ExitCode = int
export type OutputText = string
export type ResultRow = record<code: ExitCode, out: OutputText, err: OutputText>
export type CheckRow = record<label: OutputText, ok: bool, got: OutputText>
export type RunResult = record<exit_code: ExitCode, stdout: OutputText, stderr: OutputText>

const HERE: PathText = (path self)
const SCRIPT: PathText = ($HERE | path dirname | path dirname | path join 'verify-0117.nu')

# ── unit: the verdict table ──────────────────────────────────────────────
let exact: ResultRow = {code: 0, out: '1', err: ''}
let exactVerdict: CheckRow = (judge 'exact' $exact '1')
assert equal $exactVerdict.ok true "an exact stdout match passes"
assert equal $exactVerdict.label 'exact'
assert equal (judge 'exact' $exact '2').ok false "a different stdout fails"

let okRow: ResultRow = {code: 0, out: 'anything', err: ''}
assert equal (judge 'ok' $okRow 'OK').ok true "OK only asks exit 0"
let badRow: ResultRow = {code: 2, out: '', err: 'boom'}
assert equal (judge 'ok' $badRow 'OK').ok false
assert equal (judge 'err' $badRow 'ERROR').ok true "ERROR only asks nonzero"
assert equal (judge 'err' $okRow 'ERROR').ok false

let errVerdict: CheckRow = (judge 'err' $badRow 'ERROR')
assert ($errVerdict.got | str starts-with 'ERR: boom') $errVerdict.got

# ── e2e: the real drill against this binary ──────────────────────────────
let e2eBin: PathText = ($nu.current-exe | into string)
let drill: RunResult = (^$nu.current-exe -n $SCRIPT $e2eBin | complete)
assert equal $drill.exit_code 0 $drill.stderr
assert ($drill.stdout | str contains 'PASS|type-alias-in-def|1') $drill.stdout
assert ($drill.stdout | str contains 'PASS|job-spawn-auto-kill|true') $drill.stdout
assert ($drill.stdout | str contains 'PASS|BREAK-negation|-5') $drill.stdout
assert ($drill.stdout | str contains 'PASS|type-is-reserved|ERR:') $drill.stdout
assert ($drill.stdout | str contains '/ 21 cases ---') $drill.stdout

print 'verify-0117.nu ok — verdict unit, 21-case drill e2e'
