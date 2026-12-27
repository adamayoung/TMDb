# ADR-0042: A dated list type for now playing and upcoming

- **Status:** Accepted (shipped in 21.0.0)
- **Date:** 2026-12-27
- **Deciders:** Adam Young (the return type, 2026-12-15); Claude (its shape)

## Context

`/movie/now_playing` and `/movie/upcoming` send a `dates` window beside the usual
page: the release dates TMDb used to choose the movies. Both methods returned
`MoviePageableList`, which has nowhere to put it, so it was dropped (issue #544).

## Decision

`nowPlaying` and `upcoming` return `DatedMoviePageableList`. It wraps a
`MoviePageableList`, forwards `page`, `results`, `totalResults` and `totalPages`,
and adds a `dates: ReleaseDateRange`.

- **`dates` is not optional.** TMDb sent it on every response sampled, including
  empty and out-of-range pages
  ([notes](../tmdb-api-notes.md)). A response without it throws, which is the
  loud failure [ADR-0019](0019-decode-tolerance-policy.md) asks for.
- **It wraps rather than copies the page**, so decoding still goes through
  `PageableListResult` and keeps its dropped-item count.
- **Auto-pagination is unchanged.** `allNowPlayingPages` and `allUpcomingPages`
  still yield `MoviePageableList`, through `pageableList`.

## Consequences

- Source-breaking for a caller that names the return type or passes it on. Code
  that reads `results` or the counts compiles as before.
- A caller who pages with `allNowPlayingPages` and wants the window calls
  `nowPlaying` once. The window is the same on every page.

## Alternatives considered

- **An optional `dates` on `PageableListResult`.** Not breaking, but every list in
  the package would carry a property that is `nil` for all but two endpoints.
- **New sibling methods.** Two ways to fetch the same list.
