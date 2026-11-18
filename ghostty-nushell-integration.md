# Ghostty: forcing `shell-integration = nushell` appends `--execute 'use ghostty *'` to every custom command [verified 2026-11-17]

Ghostty's Nushell shell integration injects `--execute 'use ghostty *'` via
`cmd.appendArg()`. With `shell-integration = nushell` forced in the config, that
argument is appended to ANY `command` configured for a surface or tab — including
a `.nu` script:

```
zcode-fork-deploy.nu --execute "use ghostty *"
→ Error: nu::parser::unknown_flag: The command doesn't have flag `execute`
```

The deploy never starts; the failure looks like a script bug but the flag comes
from the terminal.

Fix: keep `shell-integration = detect` (the default) so only a real Nushell
binary gets the flag, or launch custom commands through a wrapper that ignores
extra args (`/bin/zsh -c 'exec /path/script.nu'`).

The same trap applies to `command = /path/to/script.nu` in the Ghostty config and
to AppleScript `new surface configuration` with a custom `command`.
