# Next Major Version — Breaking-Change Backlog

Changes that are approved in principle but **breaking**, so they wait for a
major version bump. This file exists because deferred breaking changes
previously lived only in rejection logs and API notes, and nothing consulted
them at release time — they missed the 19.0.0 window as a result.

**Read this when:** you open a `[X.0.0]` section in `CHANGELOG.md` (the
sentinel comment there points here), or a plan already contains one breaking
change (batch deliberately, or record why not) — and **`/cut-release` reads it
before tagging**, which is the backstop for entries queued after the CHANGELOG
section was already open.
**Write to it** via `/capture-knowledge` whenever a fix is rejected or
deferred *because* it is breaking. **Remove an entry when it ships** (the
CHANGELOG records it) or is rejected outright (record that in
`skill-improvement-log.md`).

> **Status: 20.0.0 shipped on 2026-12-03, and the 21.0.0 window is OPEN.**
> Anything added here is queued for **21.0.0**. Every entry below was carried
> forward from the 20.0.0 window on purpose: each is conditional (it waits on a
> trigger named in its own text, not just on a major), and none of them landed in
> 20.0.0. Re-check with `git tag --sort=-v:refname` rather than trusting this
> line.
>
> **This file has earned its keep once.** It was written on 2026-07-27 and read
> on 2026-07-28, while 19.0.0 was assembled but still untagged — which is the
> only reason the `Company.logoPath` decode bug (#404) made that release instead
> of waiting for 20.0.0.

## Backlog

### Give `nowPlaying` / `upcoming` a dated response type

- **What:** `GET /movie/now_playing` and `/movie/upcoming` send a
  `"dates": {"minimum": "…", "maximum": "…"}` window (the release-date range TMDb
  used) beside the usual page. `MovieService.nowPlaying` and `upcoming` return a
  plain `MoviePageableList`, so the window is dropped on decode.
- **Decision:** Adam chose a **dedicated response type** for those two methods
  (2026-12-15, issue #544) over an optional `dates` on the shared
  `PageableListResult` or new sibling methods. Changing the two return types is
  source-breaking, so it waits for 21.0.0. `MockMovieService`'s
  `nowPlayingResult` / `upcomingResult` change type with it.
- **Source:** issue #544 (the other three fields in that issue shipped additively).

### Give `SearchPlan.RelativeDate` an open-ended bound

- **What:** `SearchPlanMapper.swift:94-98` collapses a lone upper bound — "movies
  up to 2010" — to `.exactYear(2010)`, because `RelativeDate` has no open-ended
  case. The prompt asks for a range and gets a single year, silently. The mapper's
  own comment records the gap.
- **Why it waits:** the fix is a new payload-carrying case (`upTo(Int)` /
  `from(Int)`, or generalising `between(start:end:)` to optional bounds) on a type
  that **stays an enum** by decision — [ADR-0021](decisions/0021-extensible-public-vocabularies.md)
  excludes `RelativeDate` from the extensible-struct shape because a catch-all
  member would be uncomputable for a constraint the executor must derive year
  bounds from. So the addition is source-breaking for exhaustive switchers with no
  valve available.
- **Note:** this is a *functional* gap, not an extensibility one. It was left out
  of issue #420 deliberately to keep that diff to the two things the issue asked
  for.
- **Source:** issue #420 delivery (2026-08-13).

### Convert `SearchPlan.MediaType` to an extensible struct — if the result surface grows

- **What:** `MediaType` (`movie` / `tv` / `person`) is the one payload-free
  vocabulary in `SearchPlan` left as a closed public enum after
  [ADR-0021](decisions/0021-extensible-public-vocabularies.md).
- **Why it waits — and the condition:** it is bounded by this feature's **result
  surface**, not by TMDb's media taxonomy. `NaturalLanguageSearchResult` exposes
  exactly `movies`, `tvSeries` and `people`, so a fourth media type could not be
  *returned* without a larger change than adding a member. **Convert it when, and
  only when, that result surface grows** — at which point the conversion is the
  smaller half of the work. (Beware the tempting wrong rationale: "TMDb has
  exactly three media types" is false — core `Media` models four including
  `.collection`, `TaggedImageMedia` adds `.tvEpisode`, and the package ships
  `CollectionService`. A reviewer caught that claim in #420's first draft.)
- **Source:** issue #420 delivery (2026-08-13), code review.

### Promote v4 to the unprefixed names — if TMDb deprecates v3

- **What:** `client.lists` is the v3 list service and `client.v4Lists` the v4
  one. Should TMDb ever deprecate v3, the v4 surface should take the plain
  names. The inventory, so the eventual major doesn't rediscover it:
  `TMDbClient.v4Lists` **and** `TMDbClient.v4Authentication`, plus
  `V4ListService`, `V4AuthenticationService`, `V4List`, `V4ListSummary`,
  `V4ListItem`, `V4ListItemComment`, `V4ListItemsResult`,
  `V4ListItemStatusResult` and `MockV4ListService`.
- **Why it waits — and the condition:** it renames everything, and v3 is not
  deprecated. Do it only in the major that follows a TMDb v3 deprecation.
  (`V4List.sortBy: String` vs `V4ListSummary.sortBy: Int` is deliberate and
  documented. Leave it.)
- **Source:** issue #429, item 6 (2026-12-03). Items 1–5 shipped in 20.0.0.

### Remove the deprecated `KeywordService` movie methods

- **What:** delete `KeywordService.movies(forKeyword:page:language:)` (a protocol
  requirement), its `movies(forKeyword:)` convenience, the
  `allMovies(forKeyword:language:)` / `allMoviesPages(forKeyword:language:)`
  pagination helpers, `KeywordMoviesRequest`, the `TMDbKeywordService`
  implementation, the `MockKeywordService` movie stubs and their tests.
- **Why it waits:** removing a public API is breaking. They were deprecated in a
  minor (issue #543) because TMDb deprecated `GET /3/keyword/{id}/movies` in
  favour of `/discover/movie?with_keywords=`, which `DiscoverService` already
  covers.
- **Condition:** none beyond the major. Remove sooner (as a fix) only if TMDb
  actually retires the endpoint.
- **Source:** issue #543 (2026-12-15).
