# The launchd one-shot pattern for Nushell scripts

How to run a `.nu` script on a schedule so it survives ZCode restarts and
Mac reboots: launchd owns the job, nu runs it once, nothing stays alive.
This is the pattern behind the fleet's `com.zcode.agent-brain-index` (daily
04:00), `com.zcode.brain-dream` (weekly Sunday 04:00) and
`com.zcode.agent-brain-doctor` (weekly Sunday 04:30).
[verified 0.117.0 — the doctor plist installed + kickstart drill passed
2026-11-21, the announce hit Telegram from launchd's own context]

## The plist (`~/Library/LaunchAgents/com.<owner>.<slug>.plist`)

The keys that matter, all measured:

- `ProgramArguments`: `/opt/homebrew/bin/nu` + the absolute script path —
  invoke through `nu` explicitly so the job never depends on the file's
  exec bit (edits can drop `+x` silently, measured 16/11).
- `StartCalendarInterval`: `Weekday` (0 = Sunday) + `Hour` + `Minute`.
  Omit `Weekday` for a daily job.
- `WorkingDirectory`: absolute repo path — REQUIRED when the script (or the
  CLI it calls) writes cwd-relative artifacts. The agent-brain index plist
  sets it to the repo; without it launchd starts the job at `/` and every
  relative write lands outside the tree or crashes.
- `EnvironmentVariables`: at minimum `HOME` and a minimal `PATH`
  (`/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin`) — launchd's env is
  minimal, nothing from your shell profile survives.
- `KeepAlive: false` + `RunAtLoad: false` for a one-shot: fire on schedule,
  exit, forget. `StandardOutPath`/`StandardErrorPath` to one log file.

## The launchctl trio (the whole lifecycle)

```nu
launchctl bootstrap gui/501 ~/Library/LaunchAgents/com.zcode.agent-brain-doctor.plist  # install
launchctl print gui/501/com.zcode.agent-brain-doctor   # verify: state = not running IS CORRECT for a calendar one-shot
launchctl kickstart gui/501/com.zcode.agent-brain-doctor  # fire it NOW (the drill)
```

- `bootout gui/501/<label>` uninstalls. NEVER bootout a job from inside
  its own script (the job's tree dies mid-run — the 02/11 deploy lesson).
- Wait for a kickstarted one-shot with a BOUNDED retry-gap loop (5 s steps,
  counter-capped), not a blind long sleep — same reactive law as everywhere.

## The script's own laws (one-shot = reactive)

- No sleeps: the external runs to completion and `complete` speaks
  (`exit_code`, folded stderr — fold the list-or-string shape FIRST, the
  15/11 drill crashed there and hid the real error).
- `exit 1` + loud announce on failure (a LaunchAgent one-shot failing is
  just next schedule's retry, but it must SPEAK).
- Announce one honest line via the shared Telegram lib
  (`use ~/Projects/zcode-bot-kotlin/scripts/lib/deploy.nu [announce
  announce-loud]`) — send-only, config-file based, works from launchd's
  minimal env.
- Artifacts: absolute paths in the script, or rely on the plist's
  `WorkingDirectory` — pick one law and keep it.
