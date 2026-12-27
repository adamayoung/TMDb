# TMDb Live-API Notes

Behaviours of the **live** TMDb API discovered while implementing — the things the
docs don't say, or say wrongly. This is an API-client library, so these recur.
Newest at the top; cite the endpoint and **the date observed** for every entry
that records a measurement (a section preamble date counts when it names which
entries it covers). A handful of undated entries are working *conventions* —
how to read the spec, how to decide optionality — not observations, and carry
no date on purpose: a convention cannot go stale the way a measurement can.

## v4 API

### A v3 API key authenticates v4 *reads* — as a query item, never as a bearer

*2026-08-07.* The two credentials TMDb shows on one settings page are not
interchangeable, and the boundary is not where the docs imply:

| Request | Result |
| --- | --- |
| `GET /4/list/1?api_key=<32-char v3 key>` | **200** with real data |
| same key as `Authorization: Bearer` | **401** — a v3 key is not a bearer token |
| `GET /4/account/{id}/lists` with api_key | **401** — needs a *user* token |
| `POST`/`PUT`/`DELETE /4/list…` with api_key | **401** — needs a *user* token |

So public v4 reads work from a `TMDbClient(apiKey:)`; the v4 auth endpoints and
every write need a bearer credential. The bearer credential is itself two
different things — the **API Read Access Token** identifies the *application*,
the **user access token** (from the approval flow) identifies a *user*.

### Unauthenticated v4 requests auth-gate *before* routing, so 401-vs-404 proves nothing

*2026-08-07.* With no valid credential every v4 path returns an identical `401`,
including `/4/completely/bogus/nonsense`. The usual trick of probing an unknown
REST path and reading 401 ("exists") vs 404 ("wrong path") therefore **cannot
discriminate** on v4 until you hold a working credential. With one, routing shows
through normally and 404 means the path is wrong.

This matters because TMDb's v4 docs name endpoints in prose that is not the
route: the real paths are `POST /4/auth/request_token` and
`POST /4/auth/access_token`, while the documented-sounding
`…/auth/create-request-token` and `…/auth/create-access-token` are **404**.

### The same field has different wire types on different v4 endpoints

*2026-08-07.* Verified by capturing both responses. This is the single most
dangerous v4 behaviour — a shared model across the two endpoints cannot decode:

| field | `GET /4/list/{id}` | `GET /4/account/{id}/lists` |
| --- | --- | --- |
| `public` | `true` (bool) | `1` (int) |
| `sort_by` | `"original_order.asc"` (String) | `1` (int) |
| `runtime` | `8433` (int) | `"0"` (**String**) |
| `adult` / `featured` | absent | `0` (int) |

Dates diverge too: account-list summaries carry `created_at`/`updated_at` as
`"2026-08-06 23:26:00 UTC"` (the format `JSONDecoder.theMovieDatabaseAuth`
already handles) while list *items* carry plain `yyyy-MM-dd`. Neither existing
decoder handles both, so a v4 decoder needs a strategy that tries each in turn.

### v4 account ratings add a third date shape, ISO 8601

*2026-12-15 (#541), from the v4 OpenAPI examples — the cloud session that built
it had no user token; `V4AccountIntegrationTests` checks it live.* The
`/4/account/{id}/{movie|tv}/rated` items carry
`account_rating: {"created_at": "2012-02-15T15:18:04.000Z", "value": 8.0}` next
to the usual list-item fields. That ISO 8601 form (fractional seconds, `Z`) is
neither of the two shapes the rest of v4 uses, so `JSONDecoder.theMovieDatabaseV4`
now tries it too. The favourites, watchlist and recommendations endpoints send
plain v3-shaped movie/TV list items (recommendations add `media_type`).

### v4 list quirks: a state-changing GET, a 404-means-false status, and out-of-band comments

*2026-08-07.* Four shapes that will not be guessed from the docs:

- **`GET /4/list/{id}/clear` clears the list** — `POST` to it returns 404. A
  state-changing GET must be kept out of any response cache. It returns
  `items_deleted`.
- **`GET /4/list/{id}/item_status`** returns 200 for a member and **404**
  (`status_code` 34) for a non-member. There is no `item_present` boolean, so a
  `Bool`-returning wrapper has to catch not-found — and that conflates "not in
  the list" with "no such list" and "no access", all of which are also 404.
- **`comments` is a top-level dictionary** keyed `"media_type:id"` (e.g.
  `"movie:550"`, `"tv:1399"`) with nullable values. List items carry no comment
  field of their own, so a per-item comment must be stitched in from that dict.
- **Create returns HTTP 201** with `id` — not v3's `list_id`. Delete returns
  `status_code` 13.
- **Add-items accepts a per-item `comment`, answers `success: true`, and stores
  nothing.** Only `PUT /4/list/{id}/items` persists one. So an add-items input
  model must *not* expose a comment field, or it is a parameter that silently
  does nothing.
- **A write's `success` describes the request, not the items.** Removing an item
  that is not in the list returns overall `success: true` with that item's
  per-item `success: false`. Always read `results[]`.

### v4 list writes are not read-after-write consistent

*2026-12-02 (#477).* A `GET /4/list/{id}` issued straight after a successful
write can still return the pre-write state: `clear` answered
`items_deleted >= 1` and the very next `details` still listed items. A re-run
minutes later passed, so it is a convergence window, not drift. The client's own
cache is not involved (user-token reads bypass both layers), so the lag is
upstream. Integration tests read a v4 write back through the `eventually`
helper in `Tests/TMDbIntegrationTests/TestUtils/` — a bounded poll that still
fails if the state never converges — never with a single immediate assertion.

### `{"public": false}` is ignored on create; `{"public": 0}` is honoured

*2026-08-07.* `POST /4/list` accepts a visibility field, but only as an
**integer**. Sending the boolean `false` returns a list that reads back
`public: true`; sending `0` produces a private list. `is_public` and `private`
are ignored entirely. `PUT /4/list/{id}` accepts *either* form, so the asymmetry
is specific to create.

This is why the v4 auth work concluded "TMDb ignores the visibility field" and
nearly shipped without the parameter — the probe had sent a boolean. **Prove a
field is honoured by reading the resource back, and if it appears ignored, try
the other wire type before concluding anything.** The same endpoint reports
`public` as a bool on read while requiring an int on create.

### `sort_by` is honoured on create, update **and read**, with exactly ten values

*2026-08-07.* `GET /4/list/{id}?sort_by=title.desc` genuinely reorders the
response — it is not decoration, so a client wrapping this endpoint needs a sort
parameter on its *read* methods, not only on create and update.

Accepted values, each confirmed by setting it and reading the list back:
`original_order`, `vote_average`, `primary_release_date`, `release_date` and
`title`, each `.asc` and `.desc`. **Rejected** (`success: false`, value
unchanged): `popularity`, `runtime`, `revenue`, `first_air_date`, `vote_count` —
several of which *are* valid on the v3 discover endpoints, so the sets are not
interchangeable. A new list defaults to `original_order.asc`.

### List creation is spam-filtered — `status_code` 18

*2026-08-07.* Creating several lists in quick succession, with
machine-looking names (`probe 24985`, `probe 7122`, …), gets them rejected with:

```json
{"success": false, "status_code": 18, "status_message": "Validation failed.",
 "errors": ["Content is suspected to be spam"]}
```

Two consequences. An integration suite that creates a list per test can trip
this in CI, so create once per run with a plausible name — and do **not** turn
the rejection into a skip, or a run that created nothing looks exactly like one
that worked.

And the diagnostic trap: ten identical failures across a parameter sweep read as
a definitive answer about the *parameter*. Here they were a rate limit, and only
the error **body** disproved it. A uniform failure across a sweep is evidence
about the sweep, not about what you were varying.

## v3 lists and account states

### v3 list writes: `language` in the body, `confirm` in the query, and unknown keys are ignored

*2026-12-22, #571 and #572.* `POST /3/list` reads the list's language from
`language`. Sending `iso_639_1` or `iso6391` instead still returns 201, and the
list silently reads back as `en`. `POST /3/list/{id}/clear` takes `confirm=true`
as a **query item**. With it in the JSON body the call fails with a 400
(`status_code` 29, "You must confirm this action").

A **private** v3 list can't be read through `GET /3/list/{id}` without a session
(`status_code` 3), and `ListService.details` doesn't send one. Read it back through
`GET /3/account/{id}/lists`, which showed each write immediately.

### An unrated item is `"rated": false`, not `null`

*2026-12-22, #552.* `account_states` sends `{"value": n}` for a rated item and
the boolean `false` for an unrated one.

*2026-12-22, #553.* A season returns `{"id", "results": [{"id", "episode_number",
"rated"}]}` and an episode returns `{"id", "rated"}`. Neither has `favorite` or
`watchlist`. The OpenAPI example for the episode endpoint is a copy of the movie
one, so don't model from it.

## Guest sessions

### `guest_session_id` works for rating writes, not for `account_states`

*2026-12-15, #540.* The v3 spec lists `guest_session_id` as an alternative to
`session_id` on `POST`/`DELETE` of `/movie/{id}/rating`, `/tv/{id}/rating` and
`/tv/{id}/season/{s}/episode/{e}/rating`, and live it works (`status_code` 1 on
add, 13 on delete). The spec also lists it on the three `account_states`
endpoints, but live `GET /movie/550/account_states?guest_session_id=…` answers
`success: false, status_code: 3` ("Authentication failed"). So the package has
guest overloads for the rating writes only; don't add them for `accountStates`.

### A guest's rated lists 404 until the first rating lands

*2026-12-15, #540.* `GET /guest_session/{id}/rated/{movies,tv,tv/episodes}`
returns **404** (`status_code` 34) for a guest with no ratings, not an empty
page, and keeps doing so for a second or two after the first successful rating
write. Read-back tests treat `notFound` as "none yet" inside `eventually`. With
a rating present all three return 200 (the earlier HTTP 500s that disabled the
empty-list integration tests weren't seen on this date).

## HTTP caching

### Every GET response is HTTP-cacheable — `Cache-Control: public, max-age` + `ETag`

*2026-06-24.* TMDb serves standard caching headers on every GET endpoint:
`Cache-Control: public, max-age=<seconds>` plus a weak `ETag` (and an `age`
header — responses are CDN-fronted). The `max-age` varies sensibly by resource:
`movie/{id}` ~18909s (~5h), `search/movie` ~15340s (~4h), `configuration` and
`person/{id}` several hours, `trending/*` ~36–395s (minutes). So responses are
fully cacheable *and* conditionally revalidatable (a stale entry's `ETag` yields
a `304 Not Modified`). This is why the default `URLSession` adapter's `URLCache`
gives real on-disk caching for free on Apple platforms — see
[ADR-0007](decisions/0007-document-existing-response-caching.md).

**The v4 surface does the same** — `GET /4/list/{id}` serves
`Cache-Control: public, max-age=300` (verified 2026-08-07). Left alone that is a
hazard rather than a gift: v4 list responses are *user-private* yet carry no
credential in the URL, so both cache layers would key them identically across
users. **Resolved in the v4 list work (2026-08-07)** — credential-bearing
responses now bypass both layers. For the predicate and how it is applied, see
[ADR-0017](decisions/0017-v4-api-client.md) → *Resolved in the v4 list work*;
don't restate the mechanism here, it lives with the code.

## Errors

### Error bodies are `{success, status_code, status_message}` — and `status_code` ≠ HTTP status

*2026-07-24.* Every GET error response carries the same flat JSON body, e.g.

```json
{"success":false,"status_code":34,"status_message":"The resource you requested could not be found."}
```

Verified live: **400** → code 22 (bad `page`), **401** → code 7 (invalid API key),
**404** → code 34 (`movie/{bogus id}`), **422** → code 20 (a `changes` date range
longer than 14 days).

- TMDb's numeric `status_code` is **not** the HTTP status and is **many-to-one**
  against it: a 404 can be code 6, 34 or 37; a 401 spans 14 different codes. Keep
  both — the HTTP status for coarse handling, the TMDb code for the exact cause.
  The full table is at <https://developer.themoviedb.org/docs/errors> (47 codes).
- **Key order varies** between endpoints (`success` sometimes first, sometimes
  last), which is harmless for keyed `Decodable` but will break any byte-compare
  of fixtures.
- POST body-validation can instead return an `{"errors":[…]}` array with no
  `status_code`, so a decoder for the shape above must degrade gracefully
  (the client decodes it with `try?` and keeps the HTTP status).
- **The v4 API uses this same body shape** (verified 2026-08-07), so error
  mapping needs no v4-specific handling.

### Path handling at the edge: one percent-decode, then dot-segment resolution

*2026-08-13.* TMDb's edge percent-decodes the request path **exactly once** and
*then* resolves `..`, so an encoded separator is **not** inert. Measured with
`curl --path-as-is` (without it curl normalises the path itself and you measure
curl, not TMDb); `MOVIE` below means the response was Fight Club's movie payload,
i.e. the request reached a different endpoint than the one named:

| Path | Result |
| --- | --- |
| `/3/credit/abcdefdoesnotexist` | `404` — baseline for an unknown credit |
| `/3/credit/x/../../movie/550` | `200` MOVIE |
| `/3/credit/x%2F..%2F..%2Fmovie%2F550` | `200` MOVIE |
| `/3/credit/x%2f%2e%2e%2f%2e%2e%2fmovie%2f550` | `200` MOVIE — lowercase escapes |
| `/3/credit/x%252F..%252F..%252Fmovie%252F550` | `404` — double-encoded |
| `/3/credit/x%5C..%5C..%5Cmovie%5C550` | `404` — backslash |
| `/3/credit/x%EF%BC%8F..` | `404` — fullwidth solidus, no NFKC folding |
| `/3/credit/x;a=b` | `404` — no path-parameter handling |
| `/3/credit/..%00` | `400` — edge rejects NUL |
| `/3/credit/x%2Fy` | `404` — separator decoded, but no route matches |

Three things follow, and the negatives carry as much weight as the positives:

- **The double-encoded row is the discriminator.** `%252F` decoding to a literal
  `%2F` rather than to `/` is what proves a *single* decode; every other row is
  consistent with one decode or several.
- **The decode is case-insensitive**, so a guard must percent-*decode* and inspect
  the result — never match on the literal `"%2F"`.
- **Backslash, fullwidth solidus and semicolon path-params are excluded** from the
  class by measurement. They are the usual suspects on IIS-ish and Java-ish
  stacks; they do nothing here, so a guard needn't carry rules for them.

This is why [ADR-0022](decisions/0022-reject-traversal-capable-path-segments.md)
refuses such a request rather than encoding it: the encoding is undone before
routing.

### Credentials and PII live in the URL *path*, not just the query

*2026-07-24.* Where a secret appears differs by kind, which matters for anything
that logs or surfaces a request path:

- **Path segments:** `guest_session_id` (`/guest_session/{id}/rated/…`, a
  bearer-like credential) and `account_id` (`/account/{id}/…`, personal data).
- **Query items:** `api_key`, `session_id`, and `guest_session_id` on the
  rating writes.
- **Request bodies:** `username`, `password`, `request_token`.

So a path is *not* automatically safe to expose. This is why `TMDbErrorContext`
runs its `endpointPath` through `EndpointPathRedactor` (see
[ADR-0012](decisions/0012-structured-tmdberror-context.md)); redaction keys off
the **first** path component so `/authentication/guest_session/new` is untouched.

## Rate limiting

### v3 GET responses expose **no** `X-RateLimit-*` headers — you cannot budget against them

*2026-07-28, `/3/movie/{movie_id}`.* A successful v3 GET returns only
`server`, `cache-control`, `etag` (and an `age` when CDN-cached). There is **no**
`X-RateLimit-Limit` / `-Remaining` / `-Reset`, so a client has no way to see how
close it is to a limit, and no header to drive pre-emptive throttling. A burst of
12 back-to-back requests returned no `429`, consistent with TMDb having retired
its old 40-requests-per-10-seconds cap.

Consequences for this package:

- `RetryHTTPClient` and `HTTPResponse.retryAfterDuration` do parse and honour a
  `Retry-After` header (capping it to `maxDelay` so a hostile `Retry-After:
  86400` can't park the calling task) — but that path fires only *reactively*, on
  a `429` we have never observed live. **Treat the 429 branch as unexercised
  against the real API**; its unit tests are the only coverage.
- Don't add "remaining quota" style API to the client — there is no source of
  truth for it.
- **Not reproduced:** an actual `429`, and therefore whether TMDb sends
  `Retry-After` with it at all (the header is assumed, not confirmed). Deliberately
  not pursued — inducing one means abusing the live API. If a real `429` is ever
  captured in the wild, record its headers here.

## Search

### `popularity` does not say how well known a title is; `vote_count` does

*2026-12-25.* On `search/movie` and `search/tv`, `popularity` follows current
interest, not standing. *The Fast and the Furious* (2001) had popularity 1.4
with 11,465 votes, while *Avengers: Doomsday*, in cinemas that week, had 1,204
with 1,308 votes. It also runs far higher for TV than for movies: *Game of
Thrones* 280 and *Friends* 120, against *Titanic* 41 and *Avatar* 28. Comparing
a movie with a series on `popularity` therefore favours the series. `vote_count`
is steadier, though it runs somewhat lower for TV. Title resolution in
`TMDbIntelligence` ranks on votes for this reason
([ADR-0033](decisions/0033-rank-title-matches-by-votes.md)).

### Search matches titles that the result does not carry

*2026-12-25.* `search/movie?query=X-Men 2` returns *X2* third and
`query=Evil Dead 2` returns *Evil Dead II* fifth: TMDb also matches alternative
and translated titles, which a list item does not include. The same mechanism
pads thin result sets with unrelated titles: `search/tv?query=E.T` returned
*Game of Thrones* second. A result whose `title` does not resemble the query
may therefore be the right one or noise, and nothing in the list item says
which.

### Search does not reliably equate "2" with "II"

*2026-12-25 (issue #596).* `search/movie?query=Rocky 2` returns *Rocky II*, but
`query=Die Hard II` returns three films without *Die Hard 2*, `query=Halloween 2`
has no *Halloween II* in its top 8, and `query=Paddington II` returns no movies at
all. *Die Hard 2* has no "II" among its alternative titles; *Halloween II* does
have "Halloween 2" and still misses the top 8. To find a numbered title, search
for both spellings.

### Search finds a number word from a digit, but not always the reverse

*2026-12-25 (issue #603).* `search/movie?query=Ocean's 11` returns *Ocean's
Eleven*, and so did every digit tried for a title that spells its number out
(about 30, such as "16 Candles" and "4 Lions"). From the word it works up to
about ten ("Toy Story Two", "Scream Four") and mostly fails above that:
`query=Apollo Thirteen` returns only *Apollo 13: Survival*, and `query=Fifty
First Dates` and `query=Twelve Years a Slave` return nothing. A small number can
fail too: `query=Halloween Two` has no *Halloween II* in its top 8. Search
again in digits.

### Search often ranks a sequel with no number in its title first

*2026-12-26 (issue 614).* `search/movie?query=Avatar 3` returns *Avatar: Fire and
Ash* and then *Avatar*, and `query=Star Wars V` has *The Empire Strikes Back* first,
although neither result says it is the third or fifth film. It is not reliable enough
to take on its own: `query=Avengers 3` has two obscure films above *Avengers:
Infinity War*, and `query=The Thing 2` starts with *The Thing with Two Heads*.

### Finding a person for a name proves nothing

*2026-12-25 (issue #606).* `search/person` has a result for nearly any word:
"Star Wars", "Harry Potter", "Batman", "A24" and "Japanese" all find somebody,
with a popularity under 0.5. Use the popularity, and compare with a title search
([ADR-0036](decisions/0036-weigh-person-title-and-studio.md)).

### Company search is unranked, and a studio is many companies

*2026-12-25 (issue #606).* `search/company?query=Disney` does not have Walt Disney
Pictures on its first page, and `query=Disney Pictures` does. The results carry no
measure of size. A studio is usually split, with Marvel as Marvel Studios (420),
Marvel Entertainment (7505) and more, each with its own films. To get a studio's
films, search for "X" and "X Pictures" and join every match with `|`.

### A collection has no votes, and only its `original_name` stays in English

*2026-12-26 (issue #627).* `search/collection` returns neither votes nor
popularity, so how well known a collection is has to come from the `parts` of
`collection/{id}`. `name` follows `language`, along with the word for
"Collection": "James Bond Filmreihe" in German, "James Bond 007 - Saga" in French.
`original_name` is "James Bond Collection" in each. Compare a typed name with both.

## Discover

### `discover/movie` has *two* distinct release-date filters

*2026-06-24.* `release_date.gte`/`.lte` and `primary_release_date.gte`/`.lte` are
**not** the same parameter. `primary_release_date.*` bounds only a movie's
**primary** release; `release_date.*` bounds **any** release type (and pairs with
`with_release_type` + `region`). They return different result sets — so a client
needs both. In this package: the year-granular `primaryReleaseYear` filter maps to
`primary_release_date.*`, and the `Date`-granular `releaseDateMin`/`releaseDateMax`
maps to `release_date.*`.

### `with_companies` takes `|` for OR

*2026-12-25 (issue #606).* On `/discover/movie` and `/discover/tv`,
`with_companies=420,7505` asks for titles made by both companies and `420|7505`
for either, as for genres and keywords. `DiscoverFilterJoin` covers all three.

### `with_crew` matches any job, being thanked included

*2026-12-26 (issue #609).* `/discover/movie?with_crew=608` (Hayao Miyazaki) has
*Avengers: Age of Ultron*, where his credit is `Thanks`. There is no job parameter.
The jobs are in `/person/{id}/movie_credits`. For 13 film-makers, discover had no
film that was missing from those credits, left out about 2% of them, and filled
every page but the last. TMDb files novels, characters and original stories under
the Writing department with jobs of their own, not `Writer`
([ADR-0037](decisions/0037-credits-decide-a-film-makers-films.md)).

`with_people` matches the cast and the crew, `Thanks` included. It combines with
`with_cast` and `with_crew`, so `with_people=6593&with_crew=3556` is *Chinatown*,
which Roman Polanski directed and John Huston acts in.

### `with_origin_country` includes every co-producer

*2026-12-25 (issue #606).* `/discover/movie?with_origin_country=FR` starts with
*Terminator 2*, because each country with a production company counts.
`with_original_language=fr` gives what people mean by French films. The language
codes are ISO 639-1, except that Cantonese is `cn`.

### `with_runtime.lte` on discover also matches an unknown runtime

*2026-12-25.* TMDb stores an unknown runtime as `0`, so
`/discover/movie?with_runtime.lte=90` returns every title with no runtime yet,
and sorted by popularity those are the most anticipated unreleased films
(*Avengers: Secret Wars* was second for "under 90 minutes"). Send
`with_runtime.gte=1` with it. Natural-language search adds the floor in
`SearchPlanExecutor+Helpers.swift` (PR #602).

### `with_runtime` on `discover/movie` matches the runtime of any translation

*2026-12-26.* A film's translations each have a `runtime`, and one that is in
range is enough. *Sully* is 96 minutes and matches `with_runtime.gte=121`
because its Slovak translation says 125. For Tom Hanks and that floor, 7 of 36
results were 120 minutes or less, and 12 of the 60 most popular films for 90 to
120 minutes were outside it. `language`, `region` and `with_original_language`
make no difference. Where the range has to hold, read `runtime` from each
film's details, as natural-language search does in
`SearchPlanExecutor+Minimums.swift` (issue #610).

### `region` on `discover/movie` swaps the release date, and narrows only with a date window

*2026-12-24.* Sent alone, `region` returns the **same movies in the same
order** and replaces each result's `release_date` with that country's date:
on the first page of `primary_release_year=2026`, 14 of 20 dates changed for
`region=US`. Adding `with_release_type` without a date window still changes
nothing about which movies match (186 Danish-language 2019 movies with or
without it, for any region).

It narrows only alongside `release_date.gte`/`.lte`, where the window is then
matched against that country's releases: Danish-language movies with a
release in June 2019 were 25 with no region, 17 for `region=DK` and 0 for
`region=US`, and `with_release_type` cut each of those further. A blank or
unknown region is ignored (HTTP 200, same as none), and the code is not case
sensitive. In this package it is `DiscoverMovieFilter.country`, which is not
defaulted from `TMDbConfiguration.defaultCountry` because that would change
the dates existing callers get.

### TMDb silently ignores unknown query parameters (returns 200)

*2026-06-24.* `discover/movie` and `discover/tv` return **HTTP 200** for a bogus
query key rather than erroring, so a misspelled or unsupported parameter looks like
it "works" but is a no-op. To confirm a parameter is real and effective, compare
**result counts** with vs without it (a bogus key yields the *unfiltered* count) —
status code alone proves nothing.

**The same applies to request *bodies*, and it is worse there** — a body field is
accepted, reported as a success, and dropped. Both observed on v4 lists,
2026-08-07:

- `POST /4/list/{id}/items` with a per-item `comment` returns
  `{"success":true}` per item, and the comment is **never stored** — reading the
  list back shows `null`. Only `PUT /4/list/{id}/items` persists one.
- Creating a list with `"public": false` returns success and yields a **public**
  list.

So verify a body field by **reading the resource back**, never by the response's
success flag. Anything else risks exposing a parameter the API ignores — a
public method that silently does nothing.

## OpenAPI spec

### The spec is ~3 MB minified JSON on a single line

- `https://developer.themoviedb.org/openapi/tmdb-api.json` is one giant minified
  line. **Never** `cat` / `grep` / `Read` it whole (it dumps the entire file into
  context). Extract one endpoint with `jq`:
  - List paths: `jq -r '.paths | keys[]' tmdb-openapi.json`
  - One 200 schema: `jq '.paths."/3/movie/{movie_id}".get.responses."200".content."application/json".schema' tmdb-openapi.json`

### Response schemas are inlined per endpoint — no reusable components

- It's OpenAPI 3.1, but there is **no `components.schemas`**; each endpoint inlines
  its response schema. Don't look for shared model definitions — read the
  endpoint's own schema.

## TV seasons

### `tv-season-details` returns top-level `networks` and `_id`

*2026-06-19, `/3/tv/{series_id}/season/{season_number}`.*

- The season-details response carries a **top-level `networks`** array (the
  networks that aired the season — e.g. Game of Thrones S1 → HBO, id 49), mapped
  onto `TVSeason.networks` as `[Network]?`. It arrives on the **base** endpoint —
  no append-to-response option is needed.
- The response also has a top-level **`_id`** string (TMDb's internal
  Mongo-style document id). It is **intentionally unmapped**, consistent with how
  other models ignore `_id`.
- `TVSeason`'s decoder is reused by `TVSeasonDetailsResponse.init(from:)` (via
  `try TVSeason(from: decoder)`), so `networks` also surfaces on the appended
  details response for free.

## Pagination

### `total_pages` can exceed the last page served — 500, or 20,000 on the change lists

*2026-12-22, #558.* `/discover/movie`, `/discover/tv`, `/movie/popular` and
`/person/popular` report `total_pages: 1001`, but page 501 answers **400**, code
22, "Pages start at 1 and max at 500". `/search/*` and `/trending/*` clamp the
reported total to 500; `/4/list/{id}`, `/movie/{id}/reviews` and
`/person/{id}/tagged_images` reject 501 too.

**The change lists are the exception.** `/movie/changes`, `/tv/changes` and
`/person/changes` accept pages up to **20,000** and reject 20,001 with "max at
20000". A 14-day movie window (the longest accepted) reported about 2,220 pages
and served real rows on the last of them, so a blanket 500 cap would drop data.
A page past `total_pages` but within the limit answers 200 with no rows. Hence
`PagingPolicy.defaultMaximumPage` and `changesMaximumPage`.

**The change-list limit moves without notice.** It was 1,000 on 2026-12-22, with
an error that still said "max at 500", and 20,000 a day later. The integration
test `ChangesIntegrationTests.lastServedPage` pins both sides of it, so if that
test goes red, re-probe the limit before suspecting the code.

## Decoding resilience

### `credit_type` is not just `cast`/`crew` — `"creator"` exists

*2026-08-12, found in a 300-credit sample.* `GET /credit/{id}` can return
`"credit_type": "creator"` (with `department` and `job` both `"Creator"`) — live
example `5257855d19c29531db28adea`, Steven Spielberg on *Invasion America*. Rare
(1 in 300) but a normal category: it is how TMDb models a TV series creator.

`CreditType` models it as `.creator`, and any other unrecognised value decodes
to `.unknown` rather than throwing — the same tolerance `Status`, `VideoType`,
`ReleaseType`, `VideoSize`, `Gender` and `TMDbStatusCode` have. Before 20.0.0 it
was a two-case `cast`/`crew` enum with synthesized `Decodable`, so
`credits.details(forCredit:)` failed outright for every creator credit.

The lesson generalises past this field: a two-case enum over server vocabulary is
a latent whole-response failure, and "the API only documents two values" is not
evidence that it only sends two. `credit_type` was not in the reviewed inventory
of brittle enums precisely because nobody had sampled it.

### A season's guest star can have no person — only `person_id`

*2026-12-02, #520.* `GET /tv/{id}/season/{n}` can return a guest star whose
person no longer resolves: no `id`, no `name`, just `person_id` (a 24-hex
internal id), `character`, `credit_id`, `order` and `episode_count`. Live example:
Game of Thrones (1399) season 3, `episodes[2].guest_stars[21]` ("Genna"). Only
season details carries it — `/season/{n}/credits`, `/aggregate_credits`, the
episode endpoint and the series credits all omit the same credit. A sweep of
3,787 seasons found two (the other is 82873 season 3); no crew credit failed.
`TVEpisode` skips and counts such a credit — see the ADR-0019 amendment.

### A person's credits list films TMDb has deleted, without `genre_ids`

*2026-12-26, #639.* `/person/{id}/movie_credits` and `/combined_credits` keep a
credit on a film that `/movie/{id}` answers with a 404. The row still has the title,
overview, language, poster and credit fields. It has no `genre_ids`, `popularity`,
`release_date`, `softcore`, `video`, `vote_average` or `vote_count`. Live example:
1173608 in Peter Jackson's (108) cast credits. A sweep of about 6,000 people found
seven such films in 180,000 movie credits, and no TV credit without `genre_ids` or
any other required key in 116,000. So a film in somebody's credits may have no
details to fetch. Every model with `genreIDs` reads them through
`KeyedDecodingContainer.decodeGenreIDs(forKey:)`, which takes a missing list as empty.

### A TV series' `/credits` is its latest season; `/aggregate_credits` is the series

*2026-12-25.* `GET /tv/{id}/credits` returns the cast and series-level crew of
the latest season only. The Office (2316) has 4 cast and no Steve Carell;
Breaking Bad (1396) has no director at all, because episode directors, writers,
cinematographers and editors are not series-level crew. `GET
/tv/{id}/aggregate_credits` covers every season: 686 cast for The Office, sorted
by `total_episode_count`, and each crew member's `jobs[]` with an
`episode_count` per job. Its crew is in no useful order, so sort by episode
count. Creators are in neither; they are `created_by` on `GET /tv/{id}`. That
is empty for 46 of the 300 series with the most votes (2026-12-26), mostly
anime. Their author is an aggregate crew member instead, with the job "Comic
Book", "Original Concept", "Original Story" or "Author".
An aggregate crew entry is one person in one `department`, so a person who
worked in two departments appears twice, and `department` differs from
`known_for_department` for about a quarter of Breaking Bad's crew.
Natural-language search reads the aggregate (`ShowCredits+SeriesCredits.swift`,
PR #601).

### Unknown enum-like string values should decode resiliently

- Fields like `status` and `media_type` can return values not in our enums; decode
  them resiliently (fall back rather than throw) so a new backend value doesn't
  break an otherwise-valid response. (See the resilient-decoding work in recent
  history.)

## Field nullability

### `/credit/{id}`: dates are `""`, image paths are `null` — never the other way round

*2026-08-12 (#432), 300-credit sample* biased toward sparse records (upcoming
movies, in-development TV, and the combined credits of prolific people).
Measured, not guessed:

| field | `null` | `""` | absent | notes |
| --- | --- | --- | --- | --- |
| `media.release_date` | 0 | **6** of 215 movie | 0 | 2.8% of movie credits |
| `media.first_air_date` | 0 | **1** of 85 tv | 0 | 1.2% of tv credits |
| `media.poster_path` | 32 | 0 | 0 | never an empty string |
| `media.backdrop_path` | 85 | 0 | 0 | never an empty string |
| `person.profile_path` | 13 | 0 | 0 | never an empty string |
| `media.character` | 0 | 15 | **109** | absent on every crew credit |

The `""`/`null` split is the whole point: **the two date fields needed
`decodeNonEmptyDateIfPresent` and the three image paths did not.** `null` and an
absent key both decode to `nil` through plain `decodeIfPresent`, so a
null-bearing field is already safe; only `""` throws. This measurement is what
justified guarding the dates and leaving `posterPath`/`backdropPath` alone —
matching every sibling model, where image paths are unguarded package-wide.

- **`character` is absent, not empty, on crew credits** — so a crew credit is
  the cheapest fixture for an absent-optional branch. Cast credits carry
  `character` (sometimes `""`, on unreleased titles).
- Every required decode held: top-level `department`, `job`, `id`; `media.id`;
  `person.id`, `person.name`. None was ever `null` or absent in 300 records.
- Unmodelled keys on `media`, ignored by the decoder: `genre_ids`, `adult`,
  `video`, `softcore`, `original_language`, `origin_country`, `episodes`,
  `seasons`.

### `/list/{id}` holds movies and TV series, with different keys for each

*2026-08-12, `/3/list/{list_id}`.* A v3 list is mixed media, and each shape gets
its own keys — a movie row carries `title`, `original_title`, `release_date` and
`video`; a TV row carries `name`, `original_name`, `first_air_date` and
`origin_country`, and **none** of the movie keys. A model that requires the
movie-shaped keys fails on any list containing a series, which is most of them.

- **List `1`** ("The Marvel Universe") is **movie-only** — which is why it hid
  this for so long; it is the list every test used.
- **List `8679585`** is genuinely mixed. It is a third-party user list, so assert
  shape, not content, against it. TMDb publishes no stable mixed-media list.

### `/tv/{id}/lists` returns list summaries, not media rows

*2026-08-12, 70/70 rows across 4 series.* Each row is
`{ description, favorite_count, id, item_count, iso_639_1, iso_3166_1, name,
poster_path }` — **no `media_type` at all**, and no `list_type`. It is the same
shape `/movie/{id}/lists` returns, i.e. `MediaListSummary`, not `Media`.

### Element-model nullability, measured across ~7,900 records

*2026-08-12, sweeping every model reachable as an element of a tolerant
container.* The point of recording this is the **exclusions** — each of these is
cleared by measurement, not by assumption, so a future change need not re-litigate
them:

| Model | Required decodes | Sample | Result |
| --- | --- | --- | --- |
| `ProductionCompany` | `id`, `name`, `originCountry` | `/search/company` ×5, N=100 | never `null`/absent |
| `MediaListSummary` | `id`, `name`, `itemCount`, `favoriteCount` | `/movie\|tv/{id}/lists`, N=539 | never `null`/absent |
| `TaggedImage` | 8 fields + nested `media` | `/person/{id}/tagged_images`, N=229 | never `null`/absent |
| `TVSeriesListItem` | incl. `originCountries` | search/discover/trending/similar, N=1,046 | never `null`/absent (7 rows `[]`) |
| `MovieListItem` | `title`, `originalTitle`, … | search/discover/trending, N=758 | never `null`/absent |
| `CollectionListItem`, `PersonListItem`, `Review`, `Keyword`, `TVEpisode` | — | N=228/443/195/180/194 | never `null`/absent |

**`ProductionCompany.originCountry` does not inherit the `/company/{id}` result
below.** Those are different serialisers: `/search/company` emits four keys and
never nulls `origin_country` (100/100), while `/company/{id}` nulls it in 9% of
records. A nullability note transfers between endpoints only if measured there.

Not measurable here: the whole **v4** surface (no MCP tooling) and the
**rated-TV-episodes** page (needs a session). CI does not cover the latter either
— `AccountIntegrationTests` asserts those pages are *empty*, so
`PageableListResult<TVEpisode>` and `<MediaListSummary>` have never decoded a
real row in CI.

### `/person/{id}/tagged_images`: the nested `media_type` vocabulary, and what it dropped

*2026-08-12, N=229 across 11 people.* The nested `media.media_type` was `movie`
165, **`tv` 31**, `tv_episode` 33 — so ~13.5% of every tagged-images page was
discarded, and far more for TV-heavy people (person 17419 lost 18 of 20 on page
one). **Fixed in 20.0.0 (#486):** `TaggedImageMedia` now has a
`tvSeries(TVSeriesListItem)` case, so `tv` decodes. The drop was worse than a
short page — an all-`tv` page decoded to *zero* results, and an empty page ends a
`PagedAsyncSequence`, so `allTaggedImages` stopped there and lost every later
page too.

*2026-08-20, N=219 across 30 people (re-sampled for #486).* `movie` 109, `tv` 56,
`tv_episode` 53 — and **`tv_season` 1** (person 57755, *True Detective* S1). The
vocabulary on this endpoint is **not** closed at three: a 12-person / 378-row
sweep the same day found only movie/tv/tv_episode and looked conclusive, and
widening it to 30 people falsified that. Two consequences worth keeping: **do
not** assert an exact `droppedItemCount` against this endpoint live (ADR-0019's
carve-out applies), and the 56 `tv` rows span 13 distinct series with all five of
`TVSeriesListItem`'s non-optional fields present and non-null on every one.

*2026-08-24, N=3,386 across 900 popular people (#487/#489).* `movie` 2284,
`tv_episode` 745, `tv` 327, **`tv_season` 29** (0.86%), **`collection` 1**
(0.03%). Five values — and the sweep before this one, at 300 people, returned the
same five, so the pattern of each widening finding a new type has (for now)
stopped. **Both remaining types are modelled in 20.0.0**: `tvSeason(TVSeason)`
and `collection(CollectionListItem)`. Every value measured on this endpoint now
decodes.

That is **not** a claim the vocabulary is closed — 12 people found three types,
30 found four, 900 found five — so the carve-out above still stands and no live
`droppedItemCount` assertion should be added.

Field detail from that sweep, since these decode into shared public models:

- **`tv_season` rows carry exactly 10 keys**, identical on all 29: `id`,
  `media_type`, `name`, `overview`, `poster_path`, `season_number`, `show_id`,
  `episode_count`, `air_date`, `vote_average`. **Nothing is ever `null`.**
  `overview` is `""` on 11 of 29; `air_date` and `poster_path` are never empty,
  which matters because `TVSeason.posterPath` uses plain
  `decodeIfPresent(URL.self,…)` and would throw on `""`.
- **`show_id` is the only key `TVSeason` did not model**, which is why
  `TVSeason.showID: Int?` was added rather than a `TVSeasonListItem` sibling —
  the other nine map onto existing stored properties.
- **`collection` could not be bounded by sampling.** Tripling the sweep
  (1,479 → 3,386 rows) found **zero** additional collection rows — still the one
  *Venom Collection* row on person 2524. It was bounded a different way instead:
  `CollectionListItem` is already the payload of `Media.collection`, and
  `/search/multi` **does** return collection rows (2 in 2,897 sampled, all four
  of its non-optional `String`s present and non-null). Those fields are therefore
  already load-bearing on a shipped path, so modelling the tagged-images row adds
  no new failure class. Collection `poster_path`/`backdrop_path` *are* nullable
  (1 of 2 on `/search/multi`); both are already `Optional`.

The endpoint also **ignores the `page` query parameter**: `?page=1`, `?page=2`
and `?page=3` return identical result ids, and the `page` field is always `0`
despite a `total_pages` above 1. `allTaggedImages` therefore yielded duplicates
until #488, which made both tagged-images sequences de-duplicate by image `id`
and stop at the first page that adds nothing new (an internal
`deduplicatingByID:` option on `PagedAsyncSequence`/`PagedPagesAsyncSequence`).
If TMDb ever honours `page` here, the sequences keep working unchanged.

Note also that the **top-level** `media_type` on a tagged image uses a *different
vocabulary* from the nested one, with three known divergences: `episode` where
the nested object says `tv_episode`, `season` where it says `tv_season`, and
**`null`** where it says `collection`. Only the nested key is decoded.

### `/find` sends `show_id` on a season result

*2026-08-24 (#487).* `/find/{external_id}?external_source=tvdb_id` populates
`tv_season_results` with the **same 10-key season shape** the tagged-images
endpoint sends, `show_id` included — verified on tvdb_id `522572` → season 59780,
`show_id` 46648. It is the only endpoint besides `/person/{id}/tagged_images`
known to send it: `/tv/{id}/season/{n}` and a series' own `seasons` array both
omit it, because the parent is already known there. That asymmetry is why
`TVSeason.showID` is `Optional`.

A third emitter exists but nothing decodes it: **`/credit/{id}` carries
`media.seasons[]`** whose entries have the same season shape — `media_type:
"tv_season"`, `show_id`, `episode_count` — but **null** `air_date` and
`poster_path`, where the tagged-images rows are never null (see
`Tests/TMDbTests/Resources/json/credit-tv-blank-first-air-date.json`).
`CreditTVSeries` does not model `seasons`, so those keys are ignored today. If
that ever changes, note that the nullability does **not** transfer from the
tagged-images measurements above — `TVSeason` already treats both as optional,
so it would decode, but the sparse variant is the one to test against.

### `/company/{id}`: `logo_path` and `origin_country` are frequently `null`

*2026-07-28, `/3/company/{company_id}`, 54-company sample.* Measured, not
guessed:

| field | `null` | `""` | notes |
| --- | --- | --- | --- |
| `logo_path` | **9** (17%) | 0 | never an empty string |
| `origin_country` | **5** (9%) | 0 | |
| `parent_company.logo_path` | **2 of 8** | 0 | parents are sparse too |
| `description` | 0 | 53 | empty, never null |
| `headquarters` | 0 | 12 | empty, never null |
| `homepage` | 0 | 23 | empty, never null |

- The nulls hit **prominent** companies, not obscure ones — Time Warner (128)
  and Viacom International (5308, Paramount's parent) return `null` for *both*
  `logo_path` and `origin_country`. Don't assume sparse records are edge cases.
- **The two null-bearing fields are exactly the two that were modelled as
  required**, so `details(forCompany:)` threw for those companies until 19.0.0.
- The `""`/`null` split tells you where a guard is *load-bearing*: `homepage`
  needs `decodeNonEmptyURLIfPresent` because it genuinely *is* `""` 23 times;
  for `logo_path` the guard is belt-and-braces, since the API never sent one.
  **Both `Company.logoPath` and `Company.Parent.logoPath` guard it anyway** —
  see the gotcha *Guard consistently within a type*: an unobserved value is a
  reason to rank the risk low, not a reason to leave one property of a type
  behaving differently from its neighbour.

### `/tv/{id}/translations`: `homepage` is `""` on essentially every locale

*2026-08-14, all 68 locales of `/tv/1396/translations` (#457).* Every one sends
`"homepage": ""`, and most send `"name": ""` for the original-language row —
empty strings, not `null` and not absent. `TVSeriesTranslationData` types
`homepage` as `String?`, so `""` decodes as `""`, **not** `nil`: this is not a
`decodeNonEmptyURLIfPresent` case, because the property is a string rather than a
`URL`. A test asserting `homepage == nil` here is wrong; assert `== ""`.

### Verify optionality against real responses, not assumptions

- A property should be optional (`?`) only if the API can return `null` or omit
  it. Confirm against a live response via `mcp__tmdb__*` and the OpenAPI schema
  before deciding — the docs aren't always accurate about which fields are
  guaranteed.

## Response shapes

*Measured 2026-08-14 while re-capturing orphaned fixtures (#457), except where
an entry carries its own date.*

### The now playing and upcoming `dates` window ignores `region`

*2026-12-27, `/movie/now_playing` and `/movie/upcoming`.* Both send
`"dates": {"minimum": "…", "maximum": "…"}` on every page, including pages with
no results. Across 19 regions and two languages each endpoint sent one identical
window: 2026-11-18 to 2026-12-30 for now playing, 2026-12-30 to 2027-01-20 for
upcoming. So `DatedMoviePageableList.dates` is not optional, and it does not say
when a film leaves cinemas in a given country. The TV equivalents
(`/tv/on_the_air`, `/tv/airing_today`) send no `dates`.

### Images and videos are tagged with a region (`iso_3166_1`) the image docs deny

*2026-12-15, `/movie/550/images` and `/movie/550/videos`.* The image-languages
guide (updated 2025-10-01) says regional variants "are not supported for images
at this time", but live images carry `iso_3166_1` next to `iso_639_1`: Fight
Club posters come as `(en, US)`, `(pt, BR)`, `(pt, PT)`, `(ru, RU)`; logos as
`(es, ES)` and `(es, MX)`. Language-less backdrops send `null` for both.
`include_image_language=pt-BR` returns only the `(pt, BR)` images, and
`include_video_language=pt-BR` likewise only the Brazilian trailer.

The package's `*ImageFilter` requests strip the region (`pt-BR` → `pt`) and
append `null` before sending, so an image filter never narrows by region; the
`*VideoFilter` requests pass locale codes through untouched. Pick regional
artwork client-side with `ImageMetadata.countryCode` (#542).

### `language` also filters images appended to a details request

*2026-12-22, `append_to_response=images` on movie, TV, season and episode.*
`language` hides every image tagged with another language **and every image with
none**: `/tv/1399` returns 34 backdrops for `en`, and 247 with
`include_image_language=en,null`. Things that are easy to get wrong:

- With no `language`, TV, season and episode details behave as `en-US`, so
  untagged images are still dropped. The standalone `/images` endpoints return
  everything instead.
- On movies, `language=en-US` returned *every* language for 550, 27205 and 129
  but only English for 603. Don't rely on either.
- `language=en-GB` matches the region literally and returned no images at all.
- `/person/{id}` profiles are not filtered.

The append requests send `<language without region>,null` when images are
appended and a language is set (#555).

### `/tv/{id}/watch/providers` keys `results` by country — an object, not an array

`results` is a **map** from ISO-3166-1 country code to a per-country object, not
a list:

```json
{"id": 1396, "results": {"JP": {"link": "…", "flatrate": [...]}, "RU": {...}}}
```

Each country carries `link` plus **any subset** of `flatrate`, `buy`, `rent`,
`free`, `ads` — the categories are genuinely sparse per country, and a country
with only `ads` (Russia, for Breaking Bad) is normal. `ShowWatchProvider` types
all five as optional arrays, so an absent category decodes as `nil`, never `[]`;
assert `nil` rather than emptiness when covering them.

### The `changes` endpoints tolerate a trailing time on `start_date`/`end_date`

*2026-08-21 (#490).* `changes/movie/list` returns **byte-identical**
results for `start_date=2026-08-18` and for
`start_date=2026-08-18 00:00:00 +0000` — same `total_results`, same pages. TMDb
parses the leading calendar day and ignores the rest.

Measured because `MovieChangesRequest` and `MovieChangesListRequest` had been
sending the second form for their whole existence: they assigned a `Date` into
`APIRequestQueryItems` (whose value type is `CustomStringConvertible`), so it was
stringified by `Date.description` rather than formatted. Nothing failed, which is
why it went unnoticed — the divergence was found by reading, not by a red test.

They now format through `DateFormatter.theMovieDatabase` like their six siblings.
**Do not read this leniency as licence** to send the timestamp form: it is
undocumented, and the day-precision contract the library now advertises
([ADR-0029](decisions/0029-day-precision-dates-at-gmt.md)) depends on sending
`yyyy-MM-dd`.

### `/movie/{id}/release_dates` sends a full ISO timestamp, not a day

`release_date` here is `"1999-10-15T00:00:00.000Z"` — **not** the `yyyy-MM-dd`
form every other v3 endpoint uses. `JSONDecoder.theMovieDatabase`'s day-precision
strategy cannot parse it, so `ReleaseDate` carries its own `init(from:)` that
parses the timestamp explicitly (`Sources/TMDb/Domain/Models/ReleaseDate.swift`).
Change that initialiser and the endpoint breaks even though the shared decoder
looks untouched.

### `/find/{external_id}` returns **list**-shaped rows, not details-shaped

A `/find` movie carries `genre_ids` and has no `runtime`, `budget`, `genres`,
`production_companies` or `imdb_id` — it is the search/list shape. It is decoded
into the full `Movie` model all the same, which works only because those fields
are optional. A fixture for this endpoint that carries details-shaped fields was
not captured from it.

Note also that `/find` can return matches in more than one array for a single
lookup: `tt0137523` (Fight Club) returns a movie **and** an unrelated TV series
whose IMDb id upstream has been mapped to the same string.

## Unmodelled fields

### `first_credit_air_date` on person TV credits is undocumented

*2026-12-15.* `/person/{id}/tv_credits` and `/combined_credits` send
`first_credit_air_date` on every TV cast and crew row, though the OpenAPI spec
doesn't list it. It's the air date of the first episode the person is credited
on, which can be years after the series' `first_air_date` (person 287, Growing
Pains: 1985-09-24 vs 1987-11-10). It's sometimes `null`, so it decodes through
`decodeNonEmptyDateIfPresent` like `first_air_date`. Modelled as
`firstCreditAirDate` on `TVSeriesCastCredit` / `TVSeriesCrewCredit` (#544).

### Logo `file_type` names the original, not the served file

*2026-12-15.* Company and network logo rows in `/company/{id}/images` and
`/network/{id}/images` carry `file_type` (`.svg` or `.png`). `file_path` is
always a raster `.png`, even when `file_type` is `.svg`: TMDb keeps a vector
master and serves a PNG rendering. Poster/backdrop rows don't send it. Modelled
as `fileType` on `ImageMetadata` and `NetworkLogo` (#544).

### `/watch/providers/movie|tv` rows carry per-country `display_priorities`

*2026-12-15.* Each catalogue row has a `display_priorities` object keyed by
ISO 3166-1 code (`{"GB": 7, "US": 13, …}`) next to the scalar
`display_priority`. The per-title `/movie/{id}/watch/providers` rows don't send
it. Modelled as `WatchProvider.displayPriorities`, with
`displayPriority(forCountry:)` falling back to the scalar (#544). Its keys are
upper-case country codes. The key strategies don't touch `[String: _]` keys
(checked on Swift 6.1 Linux: `.convertToSnakeCase` encodes `["GB": 1]` as
`{"GB":1}`), so they survive a decode/encode round trip.

### `softcore` is on every movie and TV row, package-wide

*2026-08-12, measured across ~7,900 records spanning search, discover, trending,
lists, credits and the changes endpoints.* TMDb now sends `softcore` on
essentially every movie/TV object, not just the changes endpoints where it was
first noticed. No model carries it.

This costs nothing: an unmodelled key is ignored by **any** `Codable` decoder.
Tolerance settings are irrelevant to it — a decoder only fails on keys it asks
for. (An earlier version of this note attributed the absorption to
`PageableListResult`'s tolerant element decoding, which was wrong twice over:
that tolerance is about *elements*, not keys, and `ChangedID` never passes
through it — see below.)

## Changes endpoints

### `changes/movie|tv|person` list responses are large, and are not decoded as a page

*2026-06-18, `/3/movie/changes` (and the tv/person equivalents).*

- These list endpoints return many pages — `total_pages` was ~76 for the default
  24-hour movie window — so iterate them with a bounded `.prefix(n)` rather than
  draining the whole sequence.
- Each result object is `{ id, adult, softcore }`; `ChangedID` models `id` and
  `adult`.
- `ChangedID` is **not** an element of a decoded `PageableListResult`. The
  response decodes as `ChangedIDCollection` and the page is assembled in Swift at
  `ChangesService+Pagination.swift` — so none of the page-level decode tolerance
  applies to it. The same is true of `PageableListResult<MediaListItem>` and
  `PageableListResult<V4ListItem>`: check how a page is *built* before reasoning
  about its decode behaviour.
- The change **list** endpoints return a paged shape (`page`/`total_pages`/
  `total_results`, modelled as `ChangedIDCollection`), but the per-entity change
  **detail** endpoints (`/movie/{id}/changes` etc.) return an unpaged
  `{ changes: [...] }` (`ChangeCollection`) — see [ADR-0002](decisions/0002-changes-auto-pagination-adapter.md).
