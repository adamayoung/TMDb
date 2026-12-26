# ADR-0036: Weigh a person, a title and a studio against each other

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-25
- **Deciders:** Adam Young

## Context

"Rocky movies" and "Marvel movies" have the shape of "Tom Hanks movies", and
TMDb has a person for nearly any word. So "Rocky" was Rocky Carroll, "Marvel" was
Elizabeth Marvel and "Harry Potter" was an actor in one unknown film (issue #606).
The prompt's text cannot tell these apart: "Prince movies" and "Twilight movies"
look the same.

## Decision

- When a plan gives one name and no job, the executor looks the name up as a
  person, a title and a studio, and takes the best known (`NameEvidence`). There
  is no list of franchises or studios.
- Everything is counted in votes, since titles and studios have them:

  | Reading | Evidence |
  | --- | --- |
  | Person | `popularity` × 600 (× 150 for TV), × 10 if the name is all of theirs |
  | Title | votes of the best known, a third if the title only starts with the name |
  | Studio | a third of the votes of its fifth best known title |

- "movies with X" and "movies starring X" say that X is a person, so nothing is
  weighed. The executor gets the prompt for this, because `SearchPlan` is public
  and has no place for it.
- A studio is every company whose name contains the words, joined by OR. It is
  only looked up when the other readings have under 5,000 votes.
- Beside a list word ("popular Marvel movies") the winner needs the evidence of a
  person of popularity 1. Below that, the list itself is the better answer.
- A nationality ("French films", "British tv shows") is a word list in the
  planner. It is a small, closed set, and TMDb finds a person for each of them.
- Without a language model, "tom hanks movies" is read as a name too. With one,
  the model decides, because "time travel movies" has the same shape.

The numbers were chosen on about 400 names against the live API. These pin them:

| Name | Is | Against |
| --- | --- | --- |
| Cher (1.6) | the person | *Cher: The Farewell Tour*, 10 votes |
| Prince (1.0) | the person | *Prince of Persia*, 7,504 |
| Hitchcock (3.5) | the person | *Hitchcock*, 1,703 |
| Lucy Liu (5.9) | *Lucy* | 17,710 |
| Eric Christmas (1.2) | *A Christmas Carol* | 5,122 |
| Debra Monk (3.3, TV) | *Monk* | 1,376 |
| Elizabeth Marvel (5.2) | the studio | fifth film 29,847 |

## Consequences

- A name costs one more request, and up to three more when neither the person nor
  the title is well known.
- `popularity` follows the news, so a name near a boundary can change sides. The
  closest above is Hitchcock, with 1.2 times the evidence of the film.
- Some names go to the reading a person might not mean: "Emma" is Emma Watson,
  and "Burton", "Bay" and "Roth" are companies. Asking more of a studio would
  lose A24, whose fifth film has 5,121 votes. The full name still works.
- A franchise whose titles do not start with its name is still missed: "James
  Bond movies" and "Narnia movies".

## Alternatives considered

- **A list of franchises and studios.** Simple and exact, but out of date with
  every release. The maintainer chose the comparison.
- **Compare `popularity` on both sides.** It follows trends for titles
  ([ADR-0033](0033-rank-title-matches-by-votes.md)), so an old classic loses to
  anyone.
- **`with_origin_country` for every nationality.** TMDb lists each co-producing
  country, so films from France start with *Terminator 2*. A nationality that is
  also a language uses `with_original_language`.
