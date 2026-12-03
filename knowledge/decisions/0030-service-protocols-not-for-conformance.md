# ADR-0030: Service protocols are not for conformance outside the testing libraries

- **Status:** Accepted (in 20.0.0, unreleased)
- **Date:** 2026-08-18 (decided on issue #427); recorded 2026-12-03
- **Deciders:** Adam Young

## Context

Every TMDb service is a `public protocol` (`MovieService`, `TVSeriesService`, …),
and nothing stopped outside code conforming to one. Adding a requirement to a
protocol is source-breaking for every external conformer, so under SemVer every
new requirement was a major.

[ADR-0005](0005-authenticated-session-additive-overloads.md)'s escape hatch —
grow by protocol-extension default, not by requirement — only works for
conveniences that **forward to existing requirements**. A genuinely new endpoint
needs the internal `apiClient`, which the protocol does not expose, so it has to
be a new requirement. [ADR-0017](0017-v4-api-client.md) had already drawn the
consequence: v4 services ship complete and "v4 work is split by protocol, never
by adding methods to a shipped one". Net effect: **every TMDb API addition was a
major-version event**, or an awkward parallel protocol per endpoint cluster.

The nearest trigger is parity: `TVSeriesService`'s `popular`, `topRated` and
`alternativeTitles` lack the `country`/`language` filters their `MovieService`
equivalents carry, and matching them means changing requirement signatures.

`TMDbTesting` already ships a spy + stub mock for every service
([ADR-0006](0006-tmdbtesting-public-target.md)) — and `TMDbIntelligenceTesting`
one for `NaturalLanguageSearchService` — precisely so consumers never hand-roll
a conformance.

## Decision

**Conforming to a service protocol outside the package's own testing libraries
is unsupported.** Requirements may therefore be added in a **minor** release; a
new TMDb endpoint no longer forces a major. The mocks become the contract rather
than a convenience.

**Scoped by name, not by pattern.** The carve-out covers exactly 29 protocols:
the 28 under `Sources/TMDb/Domain/Services/*/…Service.swift`, plus
`TMDbIntelligence`'s `NaturalLanguageSearchService`. It is **not** "public
protocols are not for conformance": `HTTPClient` is a deliberate extension point
(`CreatingTMDbClient.md` tells readers to conform to it), and so is
`ExternalLink`. The image-providing protocols are untouched too.

**Announced where a conformer will see it.** Each of the 29 carries a DocC
`- Important:` note saying conformance is unsupported, that requirements may be
added in a minor, and naming the `Mock…` type to use instead. The policy is
announced in the 20.0.0 CHANGELOG — a SemVer carve-out is only legitimate if it
is announced, and a major boundary is the place to do it.

**Enforced mechanically.** `Scripts/check-service-conformance.py` (run by `make
lint` and the CI Lint job) keeps the note on all 29, checks that each named mock
exists as a conformer, closes the census so a new service fails until it gets
the note, and fails if the note leaks onto a protocol outside the census.

### The witness guard stays, with a narrower job

[ADR-0024](0024-two-way-witness-guard.md)'s `check-defaulted-witnesses.py`
defends against a hazard that only a **conformer** can reach: an extension
convenience becoming the witness for an omitted requirement. This policy
withdraws support for third-party conformers, so the guard's original
justification is gone.

It is kept anyway. The package's own mocks are conformers: a `Mock…Service`
that omits a newly added requirement would hit the same self-witnessing trap,
silently recursing instead of failing to compile. That risk *rises* under this
policy, because requirements will now be added more often. The guard's job is
now **protecting the `TMDbTesting` mocks**, and its power-set invariant still
protects every caller's call forms, which this policy does not touch.

## Consequences

- New endpoints — including the TV `popular`/`topRated`/`alternativeTitles`
  parity work — can ship in minors.
- [ADR-0017](0017-v4-api-client.md)'s "split by protocol, never by adding
  methods to a shipped one" no longer binds: a shipped service may gain
  requirements in a minor. [ADR-0005](0005-authenticated-session-additive-overloads.md)
  still holds for conveniences that forward to existing requirements — an
  extension default remains the cheaper shape there — but no longer has to be
  bent to fit a new endpoint.
- Anyone who conformed despite the note breaks on a minor. That is the accepted
  cost; the mocks are the supported substitute.
- **Adding a requirement now has a fixed checklist**: the mock in `TMDbTesting`
  (or `TMDbIntelligenceTesting`) must gain it in the same change, or the
  package's own test support stops compiling — which is the point.
- Adding a new service means adding it to `SERVICES` in the checker, with the
  note. The checker cannot see *when* a requirement was added — nothing in the
  tree knows which release a commit lands in — so it guards the announcement,
  not the SemVer arithmetic.

## Alternatives considered

- **Sealed protocols at the next major** — keep `public protocol` for use but
  prevent external conformance structurally (e.g. an inaccessible requirement).
  Cleanest long-term, but needs design work, and Swift has no first-class
  sealing; the documented carve-out gets the same release cadence now.
- **Status quo** — batch new endpoints into majors via `next-major.md`. Zero
  action, but a forced major roughly every time TMDb's API grows.
- **Additive overloads as a general escape.** #459 showed overloads can ship in
  a minor, but only because they forward to existing requirements. A new
  endpoint needs the internal `apiClient`, so it must be a requirement. Rejected
  as a general answer.
- **A blanket "public protocols are not for conformance".** Rejected: it would
  contradict the documented `HTTPClient` and `ExternalLink` extension points.

Related: [ADR-0005](0005-authenticated-session-additive-overloads.md),
[ADR-0006](0006-tmdbtesting-public-target.md),
[ADR-0017](0017-v4-api-client.md),
[ADR-0024](0024-two-way-witness-guard.md), and issue #427.
