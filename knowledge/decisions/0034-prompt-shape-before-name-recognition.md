# ADR-0034: Read a name from the prompt's shape before using name recognition

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-25
- **Deciders:** Adam Young

## Context

"Tom Hanks movies" and "movies with Tom Hanks" say by their shape where the name
is. On Apple platforms the planner asked `NLTagger` first and read the shape only
when the tagger found nothing, so a wrong name from the tagger replaced a right
one. "movies with Michael B. Jordan" returned Michael Caine's films and
"Tarantino movies" the popular list. Linux has no tagger and got both right.

Measured on macOS 27.3 against the live API, over 918 prompts built from
well-known names: the tagger changed 64 plans, made the films worse in 42 of
them and better in none. It does help where the shape finds nothing ("films Bruce
Willis has been in") or too much ("Sean Connery Bond movies").

## Decision

- The planner reads the shape first and uses the tagger only when the shape gives
  no name.
- The executor runs the tagger on a name that TMDb has nobody for, when no title
  begins with that name. It uses the result only if that finds more people.
- The tagger is an optional dependency of the executor, `nil` on Linux.

## Consequences

- "X movies" and "movies with X" find the same person on every platform whenever
  TMDb knows X.
- `plan(for:)` on Apple platforms returns the name as typed ("Best Tom Hanks"),
  and the executor drops the words in front, as on Linux.
- A name nobody has costs two more requests or so on Apple platforms.
- The tagger can still cut a name in the last resort: "Daniel Craig James Bond
  films" finds Ward Bond, as it did before.

## Alternatives considered

- **Keep the tagger first and reject bad names.** Text alone cannot separate
  "Michael" in "Michael B. Jordan" from "Sean Connery" in "Sean Connery Bond".
  Only a TMDb search can.
- **Carry the recognised names in `SearchPlan`.** That puts a second list of
  names in a public type. The tagger gives the same names for the fragment as
  for the whole prompt on every prompt compared, so the executor can ask itself.
- **Ignore a one-word recognised name.** That stops "Bond" and "John", but loses
  Zendaya in "movies with both Zendaya and Tom Holland".
