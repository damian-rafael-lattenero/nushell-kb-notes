# No opaque types in nushell — named records beat anonymous positions

Owner law (2026-11-17), the nushell reading: a value must say what it IS.
`list<list<record<...>>>` or `list<any>` says nothing; a bare `string` where
the string is an id, a path, or a title says nothing either.

**Records over positional lists.** A function that returns `[[a b c]; ...]`
forces every caller to remember what column 2 was. Return a
`list<record<client_id: int, name: string, cents: int>>`: the field name is the
documentation, `where client_id == $x` reads as a sentence, and `select name`
works. Never a parallel-list pair; a record per row.

**Typed signatures say the role.** `def rate [currency: string, cents: int]`
is already better than bare params; when the domain has meanings, say them in
the parameter names and the return record: `def rate [currency_code: string, amount_cents: int]: nothing -> record<rate_bp: int, as_of: datetime>`.

**Table shapes are records.** A table IS `list<record<...>>`; design the
columns deliberately, one row = one named thing. `list<any>` in a signature is
a smell: name the element or admit the model is not designed yet.

**Anonymous maps.** Nushell records are ordered and typed; a `record<any>` with
string keys used as a bag is the JS object habit. Give the bag a named shape
with the fields it really has.

The test is the same as in Kotlin and FP: hand the signature to someone who
knows the problem — if they must read the body to learn what the values are,
the type is opaque and the model is incomplete. Pair with the parse-don't-validate
ADT habit (`some`/`ok`, `traverse-validated`): parse at the boundary into
precise records, and the inside never asks "what is this string".
