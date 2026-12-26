# ADR-0035: Answer "shows like Inception" with a discover query

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-25
- **Deciders:** Claude, for Adam Young to confirm before 21.0.0

## Context

TMDb's `/movie/{id}/recommendations` returns movies and
`/tv/{id}/recommendations` returns TV series. "shows like Inception" asks for one
kind and names a title of the other. The planner looked the title up among TV
series alone, found *The Cruise*, and returned its recommendations.

## Decision

- The plan's `mediaType` is the kind to return. The title is looked up among both
  kinds. An exact title of the kind asked for is kept unless the other kind's
  scores over 20 times higher ([ADR-0033](0033-rank-title-matches-by-votes.md)):
  "shows like Fargo" is the series (3,596 votes against 9,749), and "movies like
  Stranger Things" is not the 2013 film (86 against 22,369).
- When the title is of the other kind, the results come from discover: any of its
  keywords and any of its genres, most votes first. Three pages are read and
  ordered by how many of its genres each result shares.
- `GenreLexicon` maps movie genres to TV genres and back, because TMDb combines
  some for TV (*Action & Adventure*) and has none for others (horror).
- The result carries `SearchDegradation.similarityApproximated`.
- "upcoming movies like Dune" uses the same query with release dates, sorted by
  popularity, though both are movies (#630). Three pages of recommendations for
  *Dune*, *Inception* and *Interstellar* had no unreleased film. When the query
  finds nothing, the recommendations are returned with `relaxedConstraints`.
- "popular" and "trending" only order the results. They do not choose them, for the
  reason under *Sort by popularity* below.

## Consequences

- One request for the genres and keywords and three for the results, against one
  for same-kind recommendations.
- It is as good as the title's keywords. *Saving Private Ryan* gives *Band of
  Brothers* and *The Pacific*. *The Office* is only tagged as a comedy about work
  and family, and gives *Inside Out*.

## Alternatives considered

- **Return the title's own kind, and say so.** The results are better matched, but
  they are not what was asked for.
- **Require every genre.** Two series share all of Inception's genres and one of
  its keywords. With the genres in *Sci-Fi & Fantasy* the query cannot be written
  at all, because discover does not mix "and" with "or".
- **Sort by popularity.** It puts daily soaps and talk shows first.
