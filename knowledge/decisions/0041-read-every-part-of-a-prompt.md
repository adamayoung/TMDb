# ADR-0041: Read every part of a search prompt with one reader

- **Status:** Accepted (in 21.1.0, unreleased)
- **Date:** 2026-12-26
- **Deciders:** Adam Young

## Context

Natural-language search kept getting issues of the same kind. "Movies from last year", "Tom Hanks comedies", "popular Marvel movies" and
"James Bond movies directed by Sam Mendes" were each fixed, or filed, by themselves.

Fifteen of 30 issues had one cause. The planner chose an intent first, and each intent
had a reader and an executor path of its own that knew only some of the other parts.
A prompt has about eight kinds of part (person, studio, title, genre, nationality,
date, rating or runtime, list word), so every combination needed a rule. Seven more
came from weighing names ([ADR-0036](0036-weigh-person-title-and-studio.md)) only
when a prompt had one name and nothing else.

Of 1,200 generated combinations of parts, the rules read 42% in full.

## Decision

- `LabelledPrompt` gives each word of a prompt one label: a genre, a date, a list
  word, a request word and so on. What a word means does not depend on the intent.
- Words left without a label are names. The phrase in front says how a name relates
  to the titles: "with", "by", "directed by", or nothing.
- `TitleRequest` holds the parts and makes the plan. The intent follows from the
  parts and is chosen last. When a word can be neither a name nor a label ("not",
  "without"), nothing is planned by this reader, so that no filter is dropped
  without a word.
- `isCertain` says whether the plan wins over the on-device model. "time travel
  movies" is written like "tom hanks movies", so a name without capitals is not
  certain and is used only where there is no model.
- The executor weighs every name by itself (`weighNames`) and then applies all the
  filters in one place, whatever the names turned out to be. A name that is nobody's
  is reported with `.unresolvedPerson`.
- "movies like X" with a person, a studio or a nationality comes from discover, by
  the genres of X, because TMDb's recommendations carry no credits.
- A plan from the model that says "list" and also has a date, a genre or another
  filter is answered with discover, since TMDb's lists take no filters.
- `SearchPlan` keeps its public shape.

This replaces `GenreRequest` of [ADR-0038](0038-genre-prompts-without-a-model.md) and
the splitting in `CreditedPeople` of [ADR-0039](0039-a-job-for-each-person.md). The
weighing of ADR-0036 is kept, with the same numbers.

## Consequences

- 97% of those combinations are read in full. They use names and words that were not
  used while building the reader.
- On 1,106 prompts against the live API, one lost its answer: "popular movies not
  from the 90s", which used to give films from the 90s. 29 gained one.
- A new kind of part needs a label and a filter, not a rule for each combination.
- A range from a named year to last year ("from 2010 to last year") has no case in
  `RelativeDate`. It is read as "since 2010", with `.relaxedConstraints`.
- "trending" beside a date or a runtime sorts by popularity, because discover has no
  trending order.
- "like X from Y" takes "from Y" as a part of the title, as in *Escape from New
  York*. So "movies like Heat from Warner Bros" looks for a longer title.
- A word that nobody is called ("popular movies with a twist") is looked up as a
  name, and reported. The answer is still the list.
- Whether a prompt without capitals has a name or a topic cannot be told from its
  words. That is still left to the model where there is one.

## Alternatives considered

- **A rule for each new combination.** Each fix is small, but the number of
  combinations grows with every part, and each rule can break another.
- **Ask the on-device model first.** It understands more, but it is missing on
  tvOS, watchOS, Linux and older devices, and it leaves parts out: "Will Ferrell
  comedies" lost its person (ADR-0038).
- **A public list of filters on `SearchPlan`.** Tidier than an intent with optional
  properties, but it breaks everybody who reads or builds a plan, for no better
  result.
