# ADR-0033: Rank a typed title's search results by title match and vote count

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-25
- **Deciders:** Adam Young

## Context

Natural-language search in `TMDbIntelligence` turns "cast of E.T.", "who
directed Wall-E" and "movies like Jaws" into a title, searches TMDb for it, and
has to pick one result. Until issue #577 was fixed the pick was "an exact name match first,
then the highest `popularity`", over the top 8 movie and top 8 TV results.

Issue #577 showed three faults in that rule, all reproduced against the live
API on 2026-12-25:

- **An exact name always won.** TMDb holds an obscure title named after almost
  every short one, so "E.T." resolved to a 2015 film with one vote, not *E.T.
  the Extra-Terrestrial*, which TMDb itself returns first.
- **Everything else was ranked on `popularity`**, which follows current
  interest and runs far higher for TV than for movies
  ([`tmdb-api-notes.md`](../tmdb-api-notes.md#search)). "Alien 3" resolved to
  an unrelated anime series.
- **Titles were compared too literally**, so *Léon*, *WALL·E* and *Shōgun* never
  matched "Leon", "Wall-E" and "Shogun".

Of 147 titles probed, 43 resolved differently once these were fixed, and none
of the 104 others moved.

## Decision

We will score each candidate as `weight × (vote count + 20)` and take the
highest, where the weight comes from how its title matches the typed one after
folding case, accents, punctuation and spacing (`TitleMatch`):

| Match | Example, typed and found | Weight |
| --- | --- | --- |
| `exact` | "Leon the Professional", *Léon: The Professional* | 10,000 |
| `exactIgnoringArticles` | "Godfather", *The Godfather* | 3,000 |
| `startsWith` | "E.T.", *E.T. the Extra-Terrestrial* | 100 |
| `other` | "X-Men 2", *X2* | 1 |

Equal scores keep TMDb's order, and a movie wins a tie with a series.

A number from 1 to 39 matches in digits or Roman numerals ("Rocky 2" is *Rocky
II*), except as the first word, and a title also still matches as written. When a
title with such a number has no exact match, it is searched for again in the other
spelling (issue #596). The best result of that search wins only with over 100 times
the score of the first, which takes a closer match that is not obscure: *Die Hard
2* replaces *Die Hard: With a Vengeance* for "Die Hard II", but *Matrix II* (0
votes) does not replace *The Matrix Reloaded* for "Matrix 2".

The numbers were chosen so that:

- A longer title beats an exact one only when it has about 100 times the votes
  plus 2,000. *E.T. the Extra-Terrestrial* (12,557) beats *E.T.* (1); *Mad Max:
  Fury Road* (25,191) does not beat *Mad Max* (5,284).
- The 20 baseline votes stop a longer title with a few hundred votes from
  beating an exact one that nobody has voted on yet.
- An exact title beats one that differs by an article unless that one has over
  three times the votes: "Batman" stays the 1989 film, not *The Batman*, while
  "Godfather" becomes *The Godfather*, not *GodFather* (22 votes).
- An `other` result can still win when nothing related is well known, because
  TMDb matches alternative titles the result does not carry: "X-Men 2" finds
  *X2*.

## Consequences

- Between a movie and a series of the same name, the one with more votes wins.
  Votes run lower for TV, so this leans towards the movie where popularity
  leaned towards the series: "It" is now the 2017 film, "Fargo" the 1996 film
  and "The Man from U.N.C.L.E." the 2015 film. A prompt that says "the show"
  still picks the series.
- "Lord of the Rings" resolves to the 1978 animated film, which has that exact
  title and 1,116 votes, not *The Fellowship of the Ring*. A known exact title
  is taken at its word.
- Still not resolved, because the right title is absent from TMDb's top 8 or
  only matches on a title the result does not carry: "Precious" (the 2009
  film) and "Seven" (*Se7en*).
- A numbered title with no exact match costs one more search per media type. The
  comparison alone was not enough: TMDb's search for "Die Hard II" does not
  return *Die Hard 2*.
- The weights are tuned on one day's data. `SearchPlanExecutorTitleRankingTests`
  pins each boundary with the live vote counts that set it, so a change that
  moves one fails a named test.

## Amendment, 2026-12-25: a result is scored on its original title too

A search result carries its original title as well as its title in the client's
language, and TMDb matches a query against both. Scoring only the localised
one made the well-known film an "other" match whenever the user typed the
original: "La vita è bella" went to a 1943 film of that exact name (4 votes)
over *Life Is Beautiful* (14,541), and "La Casa de Papel" to a 2-vote series
over *Money Heist*. Each result now takes the better of its two matches. Of 63
original-language titles tried against the live API, 10 resolved to the wrong
title before and none after, and the other 53 did not move.

An ampersand on its own is read as "and", so "Law and Order" is an exact match
for *Law & Order*. "+" is left alone: *Romeo + Juliet* (1996) and *Romeo and
Juliet* (1968) stay different titles.

## Amendment, 2026-12-25: a number can be spelled out

"Ocean's 11" resolved to a 2013 film of that name with no votes, because *Ocean's
Eleven* (13,284) was only an `other` match (issue #603). Titles are now compared
with every number in digits, whether typed as a digit, a Roman numeral or a word
from "one" to "ninety-nine". Words have no reason to stop at 39 as numerals do.

- **The first word counts, unless the number is the whole title.** *Seven
  Samurai* is "7 Samurai", but *Nine* and *9* (both 2009) are different films, as
  are *Ten* and *10*, so those match only as written. That holds for longer titles
  too: "7" does not begin *Seven Pounds*.
- **A title with no exact match is searched for again in digits, then in Roman
  numerals.** "Halloween Two" needs the second of those. Digits are not respelled
  as words, because TMDb's search already returns the word from the digit
  ([`tmdb-api-notes.md`](../tmdb-api-notes.md#search)).
- **The 100-times rule guards only the typed spelling's result.** The respelled
  results are compared with each other on score alone. With the rule between them
  too, "Halloween Three" kept *The Nightmare Before Christmas* from the "Halloween
  3" search over *Halloween III*. Of 595 sequel titles tried both ways, that and
  "Highlander Six", which does not exist, were the only two that differed.
- Spelling no longer separates namesakes, so votes do: "12 Monkeys" is now the
  1995 film *Twelve Monkeys* (9,692), not the series *12 Monkeys* (1,265), "9 to 5"
  is *Nine to Five*, and "The Fantastic 4" is the 2005 *Fantastic Four*. "The show
  12 Monkeys" still picks the series.

Of 313 titles tried live, 65 changed. The one that arguably got worse is
"Thirteen Ghosts", now the 1960 *13 Ghosts* (176) rather than the 2001 *Thir13en
Ghosts*. Of the 1,106 prompts used to verify the search in December 2026, only
"movies like Ocean's 11" resolved differently.

## Amendment, 2026-12-26: a numbered sequel whose title has no number

"Avengers 3" resolved to *The Avengers* (issue #614). Nothing in *Avengers:
Infinity War* says it is the third film, so all the results were `other` matches and
the first film had the most votes. Two rules now apply to a title that ends in a
number from 2 to 99:

- **A film that is plainly not the one asked for gives way to a likelier one.** This
  applies when the best movie is an `other` match that is the series' title alone
  (*Thor* for "Thor 3") or carries another number (*Shrek 2* for "Shrek 3"). TMDb's
  first result takes its place, or else the best result that begins with the series'
  title. Neither can be such a film itself, and either needs at least a tenth of the
  score: *Avatar: Fire and Ash* (4,880) replaces *Avatar* (35,296), but *The Thing
  with Two Heads* (49) does not replace *The Thing* (3,438).
- **The 100-times rule does not hold back a respelled result that is known by the
  respelled title**: any match but `other`, with 100 votes or more. "Halloween 3"
  finds *Halloween III: Season of the Witch* (1,652) over *The Nightmare Before
  Christmas* (11,082), and "Matrix 2" still does not find *Matrix II* (0).

A TV series keeps its place, because a number after its name is usually a season.
"Thor 1" is the first film, so it is left alone too.

Tried on 669 sequels typed as "cast of" the name of their TMDb collection and their
place in it, 547 resolved to the right film before and 559 after, and none of the 547
moved. None of the 1,106 prompts used to verify the search in December 2026 resolved
differently.

- Ranking the first film below every other loose match was tried, and sends "The
  Thing 2" to *The Thing with Two Heads* and "Ocean's 2" to *The Little Mermaid II*.
- Considering only films that TMDb ranks above the first one was tried too, and
  loses "How to Train Your Dragon 3" and "Aladdin 3".
- Between two sequels with no number, the one with more votes can still win,
  whichever was asked for: "Alvin and the Chipmunks 3" finds the second film.
- "Blade 3" still finds *Blade Runner 2049*, which begins with "Blade" as much as
  *Blade: Trinity* does.

## Amendment, 2026-12-26: words that describe a title

"the 1984 Dune", "the original Suspiria", "the Netflix show Dark" and "Alien again"
found nothing or an unrelated title, because the describing words were searched
for as part of the name (issue #611). `DescribedTitle` reads them, and the executor
uses that reading only when TMDb has no known title of the name as typed. So "The
New Mutants", "the truman show" and "I Love the 80s" stay whole with no list of
exceptions. It runs in the executor, not the planner, because titles from the
on-device model carry the same words.

- **A word that may be the title's own is taken out last.** "New Girl tv show" is
  looked up as "New Girl" before "Girl", and "the Netflix series New Amsterdam" as
  "New Amsterdam" before "Amsterdam". Each step can cost another search.
- **An exact described title needs a fiftieth of the typed one's votes.** Otherwise
  "the Mario movie" goes from *The Super Mario Bros. Movie* (11,451) to a 2018 film
  called *Mario* (160).
- **"Original", "new" and "remake of" pick by date, but only among namesakes with a
  fiftieth of the votes of the best known.** Strict date order picks a 1914
  *Cinderella* (27 votes) and a 2025 *Nosferatu* (1). A fiftieth is as high as the
  floor can go: the 1937 *A Star Is Born* has 252 votes against 12,588, or 2.0%.
  *Aladdin* (1986) has 1.9% of the 1992 film's, so a lower one picks that. Only the
  top 8 results count, which leaves out the 1941 *Superman* short (133).
- **An exact title with fewer than 10 votes can lose to the described one.** TMDb
  has a 2025 "The Barbie Movie" with one vote. It takes 100 times the score, and
  "The New Avengers" (1976, 53 votes) is not up for it.
- **"Series" needs a "the" or "tv" to get a plan**, because it is plural too. "Cast
  of Pedro Pascal series" still gets none. "Cast of the new Pedro Pascal series"
  does, and finds nothing, because it has the shape of "the new Shogun series".
- **Known limits.** "The new Little Women" is the 2022 series, not the 2019 film. A
  remake in its first days has too few votes to be "the new" one. "The new Fantastic
  Four" is the 2015 film, because the 2025 one has a longer title.

Of the 1,106 prompts used to verify the search in December 2026, 22 resolved
differently, all of them described titles that were wrong or had no plan before.

## Alternatives considered

- **Take TMDb's first result.** Right for "E.T." but wrong for "Alien 3",
  "X-Men 2" and "Evil Dead 2", where the right film is third to seventh.
- **Keep exact-match-first and only swap `popularity` for votes.** Leaves the
  reported bug: the one-vote *E.T.* still wins.
- **Strict tiers with a single "obscure" threshold.** Needs two thresholds, one
  for the exact title and one for its challenger, and still needs an ordering
  inside a tier. One weighted score says the same thing with fewer rules.
- **Weight TV votes up** to offset their lower counts. Nothing measured says by
  how much, so it would be a guess presented as a correction.
- **Read Roman numerals from II up, leaving out I, V and X.** Loses *Rocky V*,
  *Saw X* and *Fast X*. Skipping the first word instead keeps *X* and *10*, or
  *V for Vendetta* and its letters, apart just as well.
- **Always search both spellings and pool the results.** Doubles the requests
  for every numbered title, and lets an unrelated well-known film from the
  second search win: "Star Wars 5" becomes the 1977 film.
