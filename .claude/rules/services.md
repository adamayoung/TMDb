---
paths:
  - "Sources/TMDb/Domain/Services/**/*.swift"
---

# Services: traps that compile and pass

**A protocol-extension convenience that differs from a requirement only by a
default argument becomes that requirement's default implementation.** Default
values are not part of the signature, so a conformer that omits the method
recurses until the stack overflows. Give the convenience a distinct signature.
`make lint-witnesses` checks it.

**A `Date` assigned to a query item compiles and sends `Date.description`**
(`2024-01-01 00:00:00 +0000`), because `APIRequestQueryItems` values are
`CustomStringConvertible`. Format it first, as the sibling requests do. An
`@available(*, unavailable)` overload does not stop it.

**TMDb answers 200 to a query parameter it ignores.** An integration test for
a new parameter asserts that the response changed, never only that the call
succeeded. Vary the other parameters too: what a parameter does can depend on
them (`knowledge/tmdb-api-notes.md`).

**The 29 service protocols are not for conformance outside the package**
([ADR-0030](../../knowledge/decisions/0030-service-protocols-not-for-conformance.md)),
so a new endpoint may add a requirement in a minor release, as long as its
`TMDbTesting` mock gains it in the same change. `make lint-conformance`
checks the mocks. `HTTPClient`, `ExternalLink` and the image-providing
protocols still grow by extension defaults only.

**Deprecating a method the package still calls fails the build**: warnings
are errors. Move every caller in `Sources` first.

A new method also needs its line on the service's DocC page
(`make lint-curation`), an entry point on `TMDbClient` when the service is
new, and parameter names that follow
[ADR-0004](../../knowledge/decisions/0004-service-parameter-name-convention.md).
