# ADR-0038: Plan genre prompts by rule when every word is understood

- **Status:** Accepted (in 21.0.0, unreleased; amended in part by
  [ADR-0041](0041-read-every-part-of-a-prompt.md), which replaces `GenreRequest`)
- **Date:** 2026-12-26
- **Deciders:** Adam Young

## Context

The rule-based planner gave up on any prompt with a genre or mood in it and left
it to the on-device language model. Without one, "horror movies from the 80s" was
searched for as a title and found nothing (issue #612). With one, on a Mac with
macOS 27.3, the model repeated the word as typed ("comedies"), read "best horror
movies of all time" as the popular list and left the person out of "Will Ferrell
comedies".

A genre word is no proof of a request: "American Horror Story", "Family Guy" and
"Scary Movie" have one.

## Decision

- `GenreRequest` reads a prompt only when it understands every word in front of a
  name or title. It must also ask for titles, with "movies", "shows" or a plural
  such as "comedies". Then its plan wins over the language model.
- The genre is taken out and the rest is planned as it would be without one, so
  "Tom Hanks comedies" is read as "Tom Hanks movies". Dates, runtimes, ratings,
  list words, people and nationalities have one implementation.
- A date or number the parsers cannot read ("before last year") leaves the whole
  prompt to the model, so that no filter is dropped without a word. A runtime
  after "like X" is still ignored, as it is without a genre.
- "Korean War movies" and "Adventure Time series" are left to the model too: there
  the genre word is part of a name.
- A singular ("horror movie") counts only without a capital and after a word such
  as "a" or "good".
- A name without capitals ("tom hanks comedies") gives a tentative plan, which is
  used where there is no model, as for "tom hanks movies"
  ([ADR-0036](0036-weigh-person-title-and-studio.md)).
- Beside a genre, a name has to be somebody known. Otherwise the answer is the
  genre, with `.unresolvedPerson`. A job ("directed by Fulci") needs no such proof.
- "by X" can also name a studio ("animated movies by Studio Ghibli"), weighed as
  in ADR-0036.
- "best" and "top" mean a rating of 7 or more, like "best rated". "new" and
  "latest" mean this year and last.
- Beside "like X" the genre filters TMDb's recommendations. It is dropped, with
  `.relaxedConstraints`, when none of them has it. The model's plan is filtered by
  a genre only when the prompt has one, because the model fills one in unasked.
- A mood stands for genres nobody typed, so beside a named genre those go first
  when nothing matches: few documentaries are dramas for the family.

## Consequences

- Of 1,106 prompts run against the live API, only those with a genre, a mood or a
  rating beside "like X" changed. None of those found nothing any more.
- Every word added to the vocabulary widens what the rules answer instead of the
  model, so a word goes in only when its meaning reaches the plan.
- One word in front of a genre gives no plan, because "Dark comedies" looks like
  "A24 comedies".
- TMDb has no horror, thriller or romance genre for TV, so "horror shows" gives
  the popular series with `.unresolvedGenre` and `.underspecified`.

## Alternatives considered

- **Use the rules only where there is no model.** Nothing would change for those
  who have it, but they would get worse results than those who do not.
- **Look for a genre anywhere and ignore the rest.** It answers more prompts, and
  turns "horror movies without gore" into "horror movies".
- **Map "zombie", "heist" and "superhero" to keywords.** Possible later. TMDb's
  keywords are applied unevenly, and the issue left them out.
