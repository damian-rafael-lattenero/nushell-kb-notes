# structural.nu — nushell-kb's note tooling (update-kb, verify-0117): they walk
# the mirror and the notes and are effects on git. Generic proof: parse +
# shebang resolves + no stale import. (official/ is a vendored upstream clone
# and is exempt in the census.)
# covers: /Users/lattenero/Projects/nushell-kb/notes/scripts/*.nu
use std/assert
use /Users/lattenero/Scripts/lib/structural.nu *

let files: list<string> = (glob '/Users/lattenero/Projects/nushell-kb/notes/scripts/*.nu')
assert greater ($files | length) 1 "the glob must see the family"

let found: list<Finding> = (findings $files)
assert equal $found [] ($found | to json)

print $"nushell-kb structural ok — ($files | length) scripts"
