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

> **Status: the 20.0.0 window is OPEN.** The `Network.homepage` rename shipped
> into it (2026-08-07), and on 2026-08-12 issue #419 reopened `TMDbError` to add
> `.cancelled` — which finally met the deferred `invalidRating` entry's own
> condition. That entry was settled (rejected outright) and removed; see
> [ADR-0018](decisions/0018-cancellation-as-tmdberror-case.md) and the
> `skill-improvement-log.md` entry of the same date. Anything added here now is
> queued for **21.0.0** unless 20.0.0 is still untagged when you read this.
>
> **Still untagged as of 2026-08-22** (latest tag is `19.0.0`), so the two
> `TMDbIntelligence` vocabulary entries added that day are deferred by **scope
> choice, not by the window** — they were consciously left out of issue #420's
> delivery to keep its diff focused, and could still land in 20.0.0 if someone
> picks them up before the tag. Re-check with `git tag --sort=-v:refname` rather
> than trusting this line.
>
> **This file has earned its keep once.** It was written on 2026-07-27 and read
> on 2026-07-28, while 19.0.0 was assembled but still untagged — which is the
> only reason the `Company.logoPath` decode bug (#404) made that release instead
> of waiting for 20.0.0.

## Backlog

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

### Type `TVSeries.type` with `TVSeriesType`

- **What:** `TVSeries.type` is `String?`, while `DiscoverTVSeriesFilter.withType`
  takes `TVSeriesType` (numeric codes). It is the pattern
  [ADR-0031](decisions/0031-one-type-per-server-vocabulary.md) fixed for
  `TVSeries.status`: give `TVSeriesType` string raw values plus a decode-only
  `.unknown`, map to the filter codes internally, and retype the property.
- **Why it waits:** it was outside issue #429's scope and was spotted during
  that delivery. It can still land in 20.0.0 if 20.0.0 is untagged when you
  read this.
- **Source:** issue #429 delivery (2026-12-03).

