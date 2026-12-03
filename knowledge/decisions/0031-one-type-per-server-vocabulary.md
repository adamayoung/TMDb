# ADR-0031: One public type per TMDb vocabulary, with a decode-only `unknown`

- **Status:** Accepted (in 20.0.0, unreleased)
- **Date:** 2026-12-03
- **Deciders:** Adam Young (issue #429 decisions of 2026-08-18; shape chosen
  during the 20.0.0 delivery)

## Context

TMDb often uses one vocabulary in two places: a response field, and a filter
parameter on `/discover`. The library had modelled the two sides separately.
Release types were both `ReleaseType` (read from release dates, with
`.unknown`) and `MovieReleaseType` (discover filter, no `.unknown`, with
`.limited` spelled `.theatricalLimited`). TV series status was `String?` on
`TVSeries` and `TVSeriesStatus` on `DiscoverTVSeriesFilter`.

Issue #429 proposed fixing the status side by minting a third type,
`TVSeriesShowStatus`. That would have repeated the release-type duplication it
was raised alongside.

The two sides do not always share an encoding. `/tv/{id}` sends status as a
string (`"Returning Series"`); `/discover/tv`'s `with_status` takes `0`–`5`.

[ADR-0019](0019-decode-tolerance-policy.md) limb 2 and
[ADR-0021](0021-extensible-public-vocabularies.md) row 1 require a
wire-decoded vocabulary to carry a bare `case unknown`, so the shared type has
a member that means nothing as a request.

## Decision

We will keep **one public type per TMDb vocabulary** and use it on both sides:

1. The raw value is the **response** encoding, because decoding is where
   tolerance matters. Where a filter takes a different encoding, an internal
   computed property maps to it (`TVSeriesStatus.discoverFilterCode`).
2. The type carries a bare `case unknown`, decoded from any unrecognised value.
3. `.unknown` is **decode-only**. The service rejects it with
   `TMDbError.badRequest` before any request is built, matching
   `ShowType.unknown` in the v4 list service. The member's DocC says so.

## Consequences

- A caller learns one vocabulary, and a value read from a response can be fed
  straight back into a filter.
- Each filter that takes such a type needs a service-boundary guard. Forgetting
  it would send `with_release_type=7` (the implicit raw value after `tv = 6`),
  or silently drop the `.unknown` element.
- Changing the raw value of an existing filter type is source-breaking for
  anyone who read `.rawValue`. That is why this landed in a major.
- `TVSeries.type` and the filter's `TVSeriesType` were the same split. Issue
  #533 applied the same treatment in 20.0.0 (`TVSeriesType.discoverFilterCode`
  maps to `with_type`'s `0`–`6`).

## Alternatives considered

- **A separate response type (`TVSeriesShowStatus`).** Rejected: it recreates
  the `ReleaseType`/`MovieReleaseType` split that #429 removes in the same
  change.
- **Keeping the filter type numeric and adding the strings as a second
  mapping.** Rejected: the raw value should match the side that decodes, so
  `init(from:)` stays the standard `rawValue ?? .unknown` shape every other
  vocabulary in the package uses.
