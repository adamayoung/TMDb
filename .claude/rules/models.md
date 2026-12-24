---
paths:
  - "Sources/TMDb/Domain/Models/**/*.swift"
---

# Models: decode traps a green unit test does not catch

**Decide optionality from a sample, not one record.** Pull tens of records
with the TMDb MCP server and tabulate which fields are null or absent
([`tmdb-api.md`](../docs/tmdb-api.md)). When you fix one required field that
can be null, sweep for the failure class, not the property name: the records
that return `logo_path: null` also returned `origin_country: null`.

**A `CodingKeys` case with no stored property stops `Encodable`
synthesising**, and the compiler names the conformance, not the case. A model
that decodes two spellings of a key hand-writes `encode(to:)`.

**`Date.ParseStrategy` rolls an out-of-range day over into a real date.**
`Date.ISO8601FormatStyle` rejects it. Day-precision dates are interpreted at
GMT ([ADR-0029](../../knowledge/decisions/0029-day-precision-dates-at-gmt.md)).

**Decode tolerance has one policy**
([ADR-0019](../../knowledge/decisions/0019-decode-tolerance-policy.md)): skip
an unmodelled `media_type`, stay loud for everything else. Mark a skippable
failure inside a `DecodingError`, never as a custom error type, because every
model's `init(from:)` is public. A page whose rows are all dropped looks like
the last page and ends auto-pagination.

**A public type is not `Sendable` unless it says so**, and a new public
vocabulary follows
[ADR-0021](../../knowledge/decisions/0021-extensible-public-vocabularies.md)
and
[ADR-0031](../../knowledge/decisions/0031-one-type-per-server-vocabulary.md).
Turning a public enum into a struct drops two implicit conformances: see
**Public API** in `knowledge/gotchas.md`.

A change to a model's stored properties needs its fixtures and its
`TMDbTesting` sample checked in the same change.
