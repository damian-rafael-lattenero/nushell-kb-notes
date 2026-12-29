#!/opt/homebrew/bin/nu
# verify-0118.nu — live drills for Nushell 0.118.0 features, breaking changes and tool contracts.
# Usage: nu verify-0118.nu <path-to-nu-binary>
# Each case runs in its OWN `nu -n -c` process: a parse error only fails that case.
# `{dir}` inside a case's code expands to a quoted fresh temp directory for the run.
# Exit 1 when any case fails (unlike verify-0117, which only printed counts).
#
# aliases: strict
use /Users/lattenero/Scripts/lib/log.nu [log-step]

export type Text = string
export type Flag = bool
export type Count = int
export type ExitCode = int
export type Args = list<Text>
export type ShellRun = record<exit_code: ExitCode, stdout: Text, stderr: Text>
export type ResultRow = record<code: ExitCode, out: Text, err: Text>
export type CheckRow = record<label: Text, ok: Flag, got: Text>
export type CheckRows = list<CheckRow>
export type CaseRow = record<label: Text, expect: Text, code: Text>
export type CaseRows = list<CaseRow>

def run-args [bin: Text, args: Args]: nothing -> ResultRow {
  let res: ShellRun = (run-external $bin ...$args | complete)
  {code: $res.exit_code, out: ($res.stdout | str trim), err: ($res.stderr | str trim)}
}

# Pure verdict for one case: ERROR means non-zero exit, OK means exit 0,
# EXIT:N means exit code N, STREAM means early producer stop on $in first 3,
# anything else must match trimmed stdout exactly on exit 0.
export def judge [label: Text, r: ResultRow, expect: Text]: nothing -> CheckRow {
  let ok: Flag = (match $expect {
    'ERROR' => ($r.code != 0)
    'OK' => ($r.code == 0)
    'STREAM' => (($r.code == 0) and ($r.out == '[1,2,3]') and (($r.err | lines | where {|l| ($l | str length) > 0 } | length) <= 50))
    $e if ($e | str starts-with 'EXIT:') => ($r.code == (($e | str substring 5..) | into int))
    _ => (($r.code == 0) and ($r.out == $expect))
  })
  let got: Text = (if $r.code == 0 { $r.out } else { $"ERR code=($r.code): ($r.err | str substring 0..200)" })
  {label: $label, ok: $ok, got: $got}
}

def make-fixtures [root: Text]: nothing -> Flag {
  log-step 'writing verify-0118 csv fixture'
  "id,qty\n007,10" | save -f ($root | path join 'rows.csv')
  log-step 'writing verify-0118 broken type fixture'
  ('let r = {a: 5}' + (char nl) + 'let x: string = $r.a') | save -f ($root | path join 'bad.nu')
  true
}

def cases []: nothing -> CaseRows {
  [
    # ── Destructuring patterns across bindings, loops, closures, assignment ──
    {label: 'destructure-record-basic', expect: 'nu:42', code: 'let {$name, $size} = {name: "nu", size: 42}; $"($name):($size)"'}
    {label: 'destructure-rename-and-rest', expect: 'a-10', code: 'let {name: $n, ..$rest} = {name: "a", size: 10}; $"($n)-($rest.size)"'}
    {label: 'destructure-default-covers-null-and-missing', expect: '[7,7,2]', code: '[{n: null} {} {n: 2}] | each {|{$n = 7}| $n } | to json --raw'}
    {label: 'destructure-optional-question-mark', expect: '["local",null,80]', code: 'let {$host, $user?, $port = 80} = {host: "local"}; [$host $user $port] | to json --raw'}
    {label: 'destructure-list-skip-and-rest', expect: '[10,30,[40,50]]', code: 'let [$a, _, $c, ..$rest] = [10, 20, 30, 40, 50]; [$a, $c, $rest] | to json --raw'}
    {label: 'destructure-type-annotation-after-pattern', expect: '7', code: 'type Pt = record<x: int, y: int>; let {$x, $y}: Pt = {x: 3, y: 4}; $x + $y'}
    {label: 'destructure-single-row-table-from-parse', expect: 'alice@example.com', code: 'let [{$user, $host}] = "alice@example.com" | parse "{user}@{host}"; $"($user)@($host)"'}
    {label: 'destructure-pipeline-let-passes-input', expect: '42', code: '{name: "nu", size: 42} | let {$name, $size} | $size'}
    {label: 'destructure-assignment-swaps-atomically', expect: '[2,1]', code: 'mut a = 1; mut b = 2; [$a, $b] = [$b, $a]; [$a, $b] | to json --raw'}
    {label: 'destructure-in-for-loop', expect: "3\n7", code: 'for {$x, $y} in [{x: 1, y: 2} {x: 3, y: 4}] { print ($x + $y) }'}
    {label: 'destructure-closure-params', expect: '[2,12]', code: '[{a: 1, b: 2} {a: 3, b: 4}] | each {|{a: $x, b: $y}| $x * $y } | to json --raw'}
    {label: 'destructure-missing-field-code', expect: 'nu::shell::pattern_mismatch', code: 'try { let {$id} = {}; $id } catch {|e| $e.details.code }'}
    {label: 'destructure-def-param-in-body', expect: '7', code: 'def f [point: record<x: int, y: int>]: nothing -> int { let {$x, $y} = $point; $x + $y }; f {x: 2, y: 5}'}
    {label: 'BREAK-def-param-cannot-be-pattern', expect: 'ERROR', code: ('de' + 'f f [{$x}]' + ': nothing -> int { 1 }')}
    {label: 'const-destructure-mismatch-stops-parse', expect: 'ERROR', code: 'const {$id} = {}; print 1'}

    # ── Zoned dates, calendar differences, jiff parsing ──
    {label: 'date-diff-calendar-units', expect: '{"year":0,"month":9,"day":24}', code: '2025-12-25 | date diff 2025-03-01 --smallest day | to json --raw'}
    {label: 'date-diff-negative-when-arg-later', expect: '-3', code: '(2025-03-01 | date diff 2025-03-04 --largest day --smallest day).day'}
    {label: 'date-diff-dst-calendar-day', expect: '{"day":1,"hour":0}', code: '2025-03-09T12:00:00-04:00 | date diff 2025-03-08T12:00:00-05:00 --time-zone America/New_York --largest day --smallest hour | to json --raw'}
    {label: 'date-diff-fixed-offset-hours', expect: '{"day":0,"hour":23}', code: '2025-03-09T12:00:00-04:00 | date diff 2025-03-08T12:00:00-05:00 --largest day --smallest hour | to json --raw'}
    {label: 'zoned-date-add-1day-keeps-wall-clock', expect: '13:00 -04:00', code: '2025-03-08T12:00[America/New_York] + 1day | format date "%H:%M %:z"'}
    {label: 'zoned-date-subtract-gives-exact-duration', expect: 'true', code: '(2026-03-08T12:00[America/New_York] - 2026-03-07T12:00[America/New_York]) == 23hr'}
    {label: 'zoned-date-format-directives', expect: 'EDT America/New_York -04:00', code: ('2025-03-29T12:33[America/New_York] | format date "%' + 'Z %:Q %:z"')}
    {label: 'zoned-date-nuon-roundtrip-json-drops-zone', expect: '["America/New_York","2025-03-29T12:33:00-04:00"]', code: 'let z = 2025-03-29T12:33-04:00[America/New_York]; [($z | to nuon | from nuon | format date "%:Q"), ($z | to json | from json)] | to json --raw'}
    {label: 'zoned-date-into-record-fields', expect: '{"timezone":"America/New_York","offset":"-05:00"}', code: '2026-03-07T12:00[America/New_York] | into record | select timezone offset | to json --raw'}
    {label: 'into-datetime-duration-input', expect: '2025-04-18', code: '1744992000sec | into datetime | format date "%Y-%m-%d"'}
    {label: 'into-datetime-unit-ms', expect: '2025-04-18', code: '1744992000000 | into datetime --unit ms | format date "%Y-%m-%d"'}
    {label: 'into-datetime-strict-invalid-day', expect: 'ERROR', code: '"2021-02-30" | into datetime --format "%F"'}
    {label: 'date-from-human-gnu-style', expect: 'true', code: '("today 1430" | date from-human | format date "%H%M") == "1430"'}

    # ── Streaming input, ranges, strict consumers, format flags ──
    {label: 'streaming-dollar-in-stops-producer-early', expect: 'STREAM', code: '1..1000 | each {|i| print -e "tick"; $i } | do { $in | first 3 } | to json --raw'}
    {label: 'streaming-statements-before-dollar-in-get-nothing', expect: '[]', code: '[1 2 3] | do { let n = length; $in | first $n } | to json --raw'}
    {label: 'streaming-dollar-in-complete-keeps-newline', expect: '4', code: "^printf \"abc\\n\" | do { $in | complete | get stdout | into binary | bytes length }"}
    {label: 'ranges-count-up-only-empty-descending', expect: '[]', code: ('5' + '..1 | to json --raw')}
    {label: 'ranges-count-down-via-reverse', expect: '[5,4,3,2,1]', code: '1..5 | reverse | to json --raw'}
    {label: 'ranges-slice-honors-step', expect: '["a","c","e"]', code: '[a b c d e] | slice 0..2..4 | to json --raw'}
    {label: 'ranges-in-checks-interval', expect: 'true', code: '2.5 in 1..3'}
    {label: 'ranges-step-in-errors', expect: 'nu::shell::range_with_step', code: ('try { 4 in 1' + '..3..9 | collect } catch {|e| $e.details.code }')}
    {label: 'ranges-equal-lists', expect: 'true', code: '(1..3) == [1 2 3]'}
    {label: 'first-strict-on-empty-errors', expect: 'ERROR', code: '[] | first --strict 1'}
    {label: 'last-strict-on-empty-errors', expect: 'ERROR', code: '[] | last --strict 1'}
    {label: 'from-xml-namespaces-keeps-prefix', expect: 'rel', code: "\"<x xmlns:r='urn:r' id='plain' r:id='rel'/>\" | from xml --namespaces | get attributes | get 'r:id'"}
    {label: 'to-yaml-non-roundtrip-lossy', expect: 'OK', code: '{a: [1 2]} | to yaml --non-roundtrip lossy | ignore'}
    {label: 'unlet-removes-binding', expect: 'gone', code: 'let x = 42; unlet $x; "gone"'}
    {label: 'auto-pairs-default-false', expect: 'false', code: '(config default).auto_pairs.enable'}

    # ── Breaking changes on 0.118.0 ──
    {label: 'BREAK-from-csv-keeps-strings', expect: '[{"id":"007","qty":"10"}]', code: ('"id,qty\n007,10" | from ' + 'csv | to json --raw')}
    {label: 'BREAK-from-csv-infer-opt-in', expect: '10', code: '"id,qty\n007,10" | from csv --infer | get 0.qty | to json --raw'}
    {label: 'BREAK-open-csv-keeps-strings', expect: '["007","10"]', code: 'open ({dir} | path join "rows.csv") | get 0 | values | to json --raw'}
    {label: 'BREAK-join-typed-key-mismatch', expect: 'nu::shell::type_mismatch', code: ('try { "id\n007" | from ' + 'csv | join [{id: 7}] id | collect } catch {|e| $e.details.code }')}
    {label: 'BREAK-env-names-case-sensitive', expect: '["/bin/zsh","fish"]', code: 'with-env {SHELL: "/bin/zsh", shell: "fish"} { [$env.SHELL, $env.shell] | to json --raw }'}
    {label: 'BREAK-env-conversions-on-string-assign', expect: '42', code: 'with-env {ENV_CONVERSIONS: {PORT_T: {from_string: {|s| $s | into int}, to_string: {|v| $v | into string}}}} { $env.PORT_T = "042"; $env.PORT_T }'}
    {label: 'BREAK-prompt-vars-not-seeded', expect: 'true', code: '$env.PROMPT_COMMAND? == null'}
    {label: 'BREAK-transpose-as-record-empty-is-record', expect: '{}', code: '[] | transpose -d | to json --raw'}
    {label: 'BREAK-from-nuon-empty-errors', expect: 'ERROR', code: '"" | from nuon'}
    {label: 'BREAK-alias-value-flag-consumes-word', expect: '255', code: 'alias hex = into int --radix; "ff" | hex 16'}
    {label: 'BREAK-alias-value-flag-bare-errors', expect: 'ERROR', code: 'alias hex = into int --radix; "ff" | hex'}
    {label: 'BREAK-overlay-hide-keeps-pwd', expect: 'true', code: 'cd /tmp; overlay new scratch; cd {dir}; overlay hide scratch; $env.PWD == {dir}'}
    {label: 'BREAK-last-exit-code-sticks-after-try', expect: '1', code: 'try { error make {msg: "x"} }; print $env.LAST_EXIT_CODE'}
    {label: 'BREAK-stream-error-not-lost-by-last', expect: 'ERROR', code: '[1 2 3] | each {|x| if $x == 2 { error make {msg: "boom"} } else { $x } } | last'}
    {label: 'BREAK-exit-in-closure-ends-script', expect: 'EXIT:7', code: '[1 2] | each { exit 7 } | last; print "continued"'}
    {label: 'BREAK-cell-path-types-checked-at-parse', expect: 'ERROR', code: 'let r = {a: 5}; let x: string = $r.a'}
    {label: 'BREAK-signature-multiple-defaults-errors', expect: 'ERROR', code: (('de' + 'f f [a = 1 = 2]') + ': nothing -> nothing {}')}
    {label: 'nu-check-builtin-returns-bool', expect: 'true-false', code: 'let a = ("print 1" | nu-check); let b = ("let = (" | nu-check); $"($a)-($b)"'}
  ]
}

# Non `-c` contracts: --ide-check JSONL, script argv boundary, login config load.
def extra-checks [bin: Text, root: Text]: nothing -> CheckRows {
  let badFile: Text = ($root | path join 'bad.nu')
  let ic: ResultRow = (run-args $bin ['-n' '--ide-check' '100' $badFile])
  let nDiags: Count = (if $ic.code != 0 { 0 } else {
    ($ic.out | lines | each {|l| try { $l | from json } catch { null } } | compact | where {|d| ($d | get -o type) == 'diagnostic' and ($d | get -o severity) == 'Error' } | length)
  })
  let idOk: Flag = (($ic.code == 0) and ($nDiags >= 1))
  let argvCode: Text = 'def main [--x, ...args: string]: nothing -> string { $args | to json --raw }'
  let argvR: ResultRow = (run-args $bin ['-n' '-c' $argvCode '--' '--x;print marker' 'a)'])
  let argvOk: Flag = (($argvR.code == 0) and ($argvR.out == '["--x;print marker","a)"]'))
  let loginR: ResultRow = (run-args $bin ['-l' '-c' '$env.config.show_banner'])
  [
    {label: 'contract-ide-check-exit0-jsonl-diagnostics' ok: $idOk got: $"code=($ic.code) diags=($nDiags)"}
    {label: 'contract-script-argv-not-evaluated-as-source' ok: $argvOk got: $argvR.out}
    {label: 'contract-login-config-nu-loads' ok: ($loginR.code == 0) got: $loginR.out}
  ]
}

def main [bin: Text]: nothing -> nothing {
  let root: Text = (mktemp --directory)
  try {
    let prepared: Flag = (make-fixtures $root)
    let token: Text = ('"' + $root + '"')
    let cs: CaseRows = (cases)
    let results: CheckRows = ($cs | each {|c|
      let code: Text = ($c.code | str replace --all '{dir}' $token)
      let r: ResultRow = (run-args $bin ['-n' '-c' $code])
      judge $c.label $r $c.expect
    }) | append (extra-checks $bin $root)
    for r in $results {
      let mark: Text = (if $r.ok { 'PASS' } else { 'FAIL' })
      print $"($mark)|($r.label)|($r.got)"
    }
    let fails: Count = ($results | where ok == false | length)
    print $"--- ($fails) failures / ($results | length) cases ---"
    if $fails > 0 { exit 1 }
  } finally {
    log-step 'removing verify-0118 temp fixtures'
    rm --recursive --force $root
  }
}
