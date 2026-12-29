# verify-0118.nu — unit: the pure verdict table (ERROR, OK, EXIT:N, STREAM,
# exact stdout). E2E: the real script run under this binary against this
# binary — every 0.118 drill case must PASS, exit code 0, zero failures line.
# kind: unit
# kind: e2e
use std/assert
use ../verify-0118.nu [judge]

export type Text = string
export type ExitCode = int
export type ResultRow = record<code: ExitCode, out: Text, err: Text>
export type CheckRow = record<label: Text, ok: bool, got: Text>
export type RunResult = record<exit_code: ExitCode, stdout: Text, stderr: Text>

const SELF: Text = (path self)
const SCRIPT: Text = ($SELF | path dirname | path dirname | path join 'verify-0118.nu')

# ── unit: pure verdict table ───────────────────────────────────────────────
let exact: ResultRow = {code: 0, out: '42', err: ''}
assert equal (judge 'exact' $exact '42').ok true 'exact stdout match passes'
assert equal (judge 'exact' $exact '41').ok false 'different stdout fails'
assert equal (judge 'ok' {code: 0, out: 'x', err: ''} 'OK').ok true 'OK accepts exit 0'
assert equal (judge 'err' {code: 2, out: '', err: 'boom'} 'ERROR').ok true 'ERROR accepts non-zero'
assert equal (judge 'err' {code: 0, out: '', err: ''} 'ERROR').ok false 'ERROR rejects exit 0'
assert equal (judge 'exit7' {code: 7, out: '', err: ''} 'EXIT:7').ok true 'EXIT:7 matches exact code 7'
assert equal (judge 'exit7' {code: 1, out: '', err: ''} 'EXIT:7').ok false 'EXIT:7 rejects exit 1'
assert equal (judge 'stream' {code: 0, out: '[1,2,3]', err: "tick\ntick\ntick"} 'STREAM').ok true 'STREAM accepts few producer ticks'
assert equal (judge 'stream' {code: 0, out: '[1,2,3]', err: (1..60 | each {|i| 't' } | str join (char nl))} 'STREAM').ok false 'STREAM rejects 60 producer ticks'
assert equal (judge 'errgot' {code: 3, out: '', err: 'bad'} 'OK').got 'ERR code=3: bad' 'got text carries code and error text'

# ── e2e: run the real drill script with and against this 0.118 binary ──────
let drill: RunResult = (^$nu.current-exe -n $SCRIPT $nu.current-exe | complete)
if $drill.exit_code != 0 {
    print ($drill.stdout | lines | where {|l| $l | str starts-with 'FAIL|' } | str join (char nl))
    print $drill.stderr
}
assert equal $drill.exit_code 0 'every 0.118 drill case passes with exit 0'
assert ($drill.stdout | str contains '0 failures /') 'summary reports 0 failures'
assert ($drill.stdout | str contains 'PASS|destructure-record-basic|') 'destructuring drill ran'
assert ($drill.stdout | str contains 'PASS|date-diff-dst-calendar-day|') 'date diff drill ran'

print 'verify-0118.nu ok — pure verdict unit cases plus full live drill e2e passed'
