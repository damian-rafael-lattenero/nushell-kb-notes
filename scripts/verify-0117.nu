#!/opt/homebrew/bin/nu
# verify-0117.nu — live drills for Nushell 0.117.0 features and breaking changes.
# Usage: nu verify-0117.nu <path-to-nu-binary>
# Each case runs in its OWN `nu -c` process: a parse error would kill a shared process.
#
# aliases: strict

export type Text = string
export type Flag = bool
export type Count = int
export type ShellRun = record<exit_code: int, stdout: string, stderr: string>
export type ResultRow = record<code: int, out: string, err: string>
export type CheckRow = record<label: string, ok: bool, got: string>
export type CheckRows = list<CheckRow>
export type CaseRow = record<label: string, expect: string, code: string>
export type CaseRows = list<CaseRow>

def run-case [bin: Text, code: Text]: nothing -> ResultRow {
  let res: ShellRun = (run-external $bin '-c' $code | complete)
  {code: $res.exit_code, out: ($res.stdout | str trim), err: ($res.stderr | str trim)}
}

# The verdict for one case, pure: ERROR/OK are code predicates, anything else
# must match the stdout exactly. The caller owns the process.
export def judge [label: Text, r: ResultRow, expect: Text]: nothing -> CheckRow {
  let ok: Flag = (match $expect {
    'ERROR' => ($r.code != 0)
    'OK' => ($r.code == 0)
    _ => (($r.code == 0) and ($r.out == $expect))
  })
  let got: Text = if $r.code == 0 { $r.out } else { $'ERR: ($r.err)' }
  {label: $label, ok: $ok, got: $got}
}

def check [bin: Text, label: Text, code: Text, expect: Text]: nothing -> CheckRow {
  let r: ResultRow = (run-case $bin $code)
  judge $label $r $expect
}

def main [bin: Text]: nothing -> nothing {
  let cases: CaseRows = [
    {label: 'type-alias-in-def', expect: '1', code: ([
      'type Pt = record<x: int, y: int>'
      'def fx []: Pt -> int { $in.x }'
      '{x: 1, y: 2} | fx'
    ] | str join (char nl))}
    {label: 'type-alias-exported', expect: '3', code: ([
      'module m {'
      '  export type T = int'
      '  export def idt []: T -> T { $in }'
      '}'
      'use m'
      '3 | m idt'
    ] | str join (char nl))}
    {label: 'type-is-reserved', expect: 'ERROR', code: 'def type []: nothing -> int { 1 }'}
    {label: 'job-spawn-auto-kill', expect: 'true', code: ([
      'let j = (job spawn --auto-kill { job recv | ignore })'
      'let alive: bool = ((job list | where id == $j | get 0.auto_kill) == true)'
      '"m" | job send $j'
      '$alive'
    ] | str join (char nl))}
    {label: 'structured-extern', expect: 'OK', code: ([
      '@structured [] { parse --regex "up (?<days>[0-9]+) day" }'
      'extern "uptime" []'
      'uptime | get 0.days'
    ] | str join (char nl))}
    {label: 'dotenv-count', expect: '7', code: ([
      'cd /tmp/nu-0117-scripts/env-fixture'
      'open .env | load-env'
      'print $"($env.COUNT)"'
    ] | str join (char nl))}
    {label: 'dotenv-path-converted', expect: 'OK', code: ([
      'cd /tmp/nu-0117-scripts/env-fixture'
      'open .env | load-env'
      'print ($env.PATH | describe)'
    ] | str join (char nl))}
    {label: 'older-than-datetime', expect: 'true', code: '2024-01-01 older-than 2026-01-01'}
    {label: 'newer-than-files', expect: 'OK', code: ([
      'cd /tmp/nu-0117-verify'
      'ls | where modified newer-than 30min | length'
    ] | str join (char nl))}
    {label: 'get-spread-paths', expect: '[1, 2]', code: ([
      'let r = {a: 1, b: 2}'
      'let ps = [a b]'
      '$r | get ...$ps | to nuon'
    ] | str join (char nl))}
    {label: 'match-rest-anywhere', expect: '[2, 3]', code: 'match [1 2 3 4] { [$f, ..$m, $l] => $m } | to nuon'}
    {label: 'record-apply-converts', expect: 'true-true', code: ([
      'let r = ({age: "42", email: "A@B.COM"} | record apply {age: {into int}, email: {str lowercase}})'
      'print $"($r.age == 42)-($r.email == "a@b.com")"'
    ] | str join (char nl))}
    {label: 'join-anti', expect: '[[a]; [1]]', code: '[[a]; [1] [2]] | join --anti [[a]; [2]] a | to nuon'}
    {label: 'math-sum-column', expect: '{n: 6}', code: '[[n]; [1] [2] [3]] | math sum n | to nuon'}
    {label: 'where-not-and-cols', expect: '[[a, b]; [false, false]]', code: '[{a: false, b: false}] | where not a and not b | to nuon'}
    {label: 'BREAK-not-precedence', expect: 'false', code: 'not "abc" == "abc"'}
    {label: 'BREAK-negation', expect: '-5', code: ([
      'let x: int = 5'
      '-$x'
    ] | str join (char nl))}
    {label: 'BREAK-alias-pipe', expect: 'ERROR', code: 'alias q = ls | length'}
    {label: 'BREAK-dup-record-field', expect: 'ERROR', code: '{a: 1, a: 2}'}
    {label: 'BREAK-get-ignore-errors', expect: 'ERROR', code: '[1 2] | get -i 5'}
    {label: 'BREAK-filter-removed', expect: 'ERROR', code: '[1 2] | filter { |x| $x > 1 }'}
  ]
  let results: CheckRows = ($cases | each {|c| check $bin $c.label $c.code $c.expect})
  for r in $results {
    let mark: Text = (if $r.ok { 'PASS' } else { 'FAIL' })
    print $"($mark)|($r.label)|($r.got)"
  }
  let fails: Count = ($results | where ok == false | length)
  print $"--- ($fails) failures / ($results | length) cases ---"
}
