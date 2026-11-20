# FP-first Nushell — the gap-check order before writing any command or script

**You are about to write a Nushell custom command, script, or pipeline. Stop and
run the gap check first.** Writing list/table/function code by hand when a
battle-tested piece already exists is the single most common waste in this
codebase. The order is fixed:

1. **Builtin first** — `scope commands` (and this KB). Builtins already cover
   map = `each`, filter = `where`, fold = `reduce`, `zip`, `chunks`, `uniq`,
   `flatten`, `transpose`, `interleave`, `take while`, `sort-by`, `group-by`.
2. **std-rfc module** — `iter`, `conversions`, `date`, `kv`, `path`, `pb`,
   `random`: see [std-rfc-inventory.md](std-rfc-inventory.md).
3. **nushell-fp** — the owner's FP stdlib, indexed in the brain corpus
   (`rag_query` with a `nushell-fp <name>` pattern). Index + typed signatures:
   `~/Projects/nushell-fp/README.md`; functions live in `mods/*.nu`
   (list combinators, curry/compose ladders, `apply-args`, json `get-in`/
   `set-in`/`deep-merge-all`, `traverse-jobs`, telegram), usage in `tests/*.nu`.
   It exists precisely for the gaps builtins leave: `span`, `partition`,
   `scanl`, `unfold`, `zip-with`, `ap-list`, Option/Result ADTs.
4. **Only then minimal new code** — every line justified, and if it is
   generally reusable it lands in nushell-fp `mods/` **with tests and its
   README index row in the same commit**, not in the calling script.

## The laws that ride every .nu file

- **Typing law** — every `def` typed params + input/output signature, bindings
  annotated when the type is not evident: [typing-law.md](typing-law.md).
- **Parse, don't validate** — untrusted data entering a pipeline is parsed
  ONCE into tagged records (`some`/`ok` from nushell-fp `types.nu`;
  `traverse-validated` collects ALL errors), never probed with mid-pipeline
  null-checks. Full law: fp-kb `notes/parse-don-t-validate-adts.md`.
- **Pure core, effects at the edges** — IO, network, filesystem, clock and
  randomness live at the boundary; the middle composes pure functions.
  fp-kb `notes/pure-core-effects-edges.md`.
- **Reactive, never busy-wait** — `job spawn` + `job send/recv --timeout`
  (try/catch — it errors on expiry), `watch` as an event stream; a blind long
  `sleep` is a style error: [reactive-jobs.md](reactive-jobs.md).
- **Minimal code / reuse-first** — fp-kb `notes/minimal-code-law.md`.

## Why this note exists

The corpus measured on 20/11/2026: task-shaped Nushell queries returned only
the official mirror (book/blog), never the FP layer — the official docs cannot
mention laws they never heard of. This note is the bridge: it lives where the
Nushell queries land and routes them to nushell-fp and the fp-kb.
