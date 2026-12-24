---
paths:
  - "Sources/TMDb/Networking/**/*.swift"
---

# Networking: URL and cache traps

**`URLComponents.queryItems` is not a round trip.** Reading it and assigning
it back turns a literal `%2B` into `+`. Use `percentEncodedQueryItems` when
rewriting a URL that already exists.

**Assigning a badly encoded string to `percentEncodedPath` is a
`fatalError`**, not a thrown error. Validate first.

**Percent-encoding does not stop path traversal.** TMDb's edge decodes the
whole path and then resolves dot-segments, so user-supplied path segments are
rejected at the `TMDbAPIClient` choke point
([ADR-0022](../../knowledge/decisions/0022-reject-traversal-capable-path-segments.md)).
A check that decides whether a string is safe to send compares
`unicodeScalars`: `String.contains("/")` compares grapheme clusters and misses
a separator followed by a combining mark.

**Both caches key on the URL alone**, and a v4 user token travels in a
header, so two users send identical URLs. Whether a response may be cached is
decided by `HTTPRequest.isUserSpecific`, not by the presence of an
`Authorization` header: a bearer-token client sends that header on every
request.

**The in-memory cache's contract is documented in four places.** Change what
invalidates it and all four go stale together: see *The in-memory cache
contract is stated in four places* in `knowledge/gotchas.md`.

**A transport error can carry the credential.** `TMDbError.network`'s payload
is redacted
([ADR-0025](../../knowledge/decisions/0025-redact-transport-error-payload.md));
keep any new error path behind the same redactor.

A change here calls for the `high` review level and `/security-review`
(`/implement-issue`, step 6).
