# Terminal syntax highlighting: `nu-highlight`, bat, and the `nu -l -c` order [verified 0.117.0]

Measured live on 2026-11-17 with nu 0.117.0 and bat 0.26.1.

## 1. `nu-highlight` is a stdin-only builtin that uses your palette

- It takes NO positional argument. `nu-highlight "let x = 1"` fails with
  `extra positional argument`; `help nu-highlight` prints nothing in the
  interactive help surface, but `"" | nu-highlight --help` shows the usage.
- Input/output types: `string -> string`. Usage: `'let x = 1' | nu-highlight`.
- It colors with the live `$env.config.color_config` shapes: setting
  `$env.config.color_config.shape_string = "red_bold"` changes the output, so a
  theme change in `config.nu` propagates to highlighted code for free.
- `$env.config.use_ansi_coloring = false` does NOT disable it (it still emits
  escapes). Strip with `ansi strip` when plain text is needed.
- Comments are not colored: `color_config` has no `shape_comment`.
- Multiline code and indentation are preserved. `--reject-garbage` turns
  invalid syntax into an error instead of best-effort output.
- 0.117 has no `--ide-highlight` CLI flag (only `--ide-ast`).

## 2. bat has no Nushell grammar

- `bat --list-languages` has no Nushell entry; sharkdp/bat#2129 is still open.
- For every other language, `bat --plain --color=always --theme=ansi` is the
  terminal equivalent: `--theme=ansi` maps syntax scopes to the terminal
  palette (consistent with Nushell's named ANSI colors), `--plain` drops the
  header and line numbers.
- `nu-plugin-highlight` (syntect + bat assets) is the plugin alternative, but
  its latest release is `1.4.17+0.115.1`: the plugin protocol is pinned to nu
  0.115 and it will not load on 0.117 until the plugin is rebuilt.

## 3. `nu -l -c` order matters

- `nu -l -c '<command>'` runs the command in a login shell.
- `nu -c -l '<command>'` treats `-l` as the command string and prints `-l`;
  the login flag must come BEFORE `-c`.

## Reusable command

`nushell-fp/mods/highlight.nu` exports `highlight-language`, `highlight-text`
and `hl` (nu palette for `.nu`, bat for everything else).
