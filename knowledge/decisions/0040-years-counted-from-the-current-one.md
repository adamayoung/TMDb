# ADR-0040: One date case for years counted from the current one

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-26
- **Deciders:** Adam Young

## Context

"Tom Hanks movies before this year" lost its date, because `SearchPlan.RelativeDate`
had nothing to hold it (issue #642). `upTo(Int)` takes a calendar year, and a plan
does not know the current one. A plan is public and can be kept, so the executor
works years out from its own clock.

`RelativeDate` is a public enum, so each new case breaks a `switch` with no
`default:`. A general prompt reader is due in 21.1.0, and it must not need another
one.

## Decision

- `RelativeDate` gains `yearsFromNow(start: Int?, end: Int?)`. The current year is
  `0`, last year is `-1`, next year is `1`, and `nil` leaves that end open.
- It is used only where no simpler case fits. "This year" stays `thisYear`, "since
  last year" stays `lastNYears(1)`, and "after last year" is `thisYear`.
- An open end includes titles announced for any later year. `since(Int)` still stops
  at the current year.
- "until last year" includes last year. "until the last few years" stops short of
  them, because that is how the phrase is meant.
- A date after this year asks for films that nobody has voted for. A minimum rating
  beside it is dropped with `.relaxedConstraints`, and "movies like Dune after this
  year" finds films by shared genres and keywords, as "upcoming" does
  ([ADR-0035](0035-similar-titles-across-kinds.md)), because TMDb recommends films
  that are out.

## Consequences

- "next year" and "two years ago" fit the case already. The parser does not read
  them yet.
- Two values can mean the same years: `yearsFromNow(start: 0, end: 0)` and
  `thisYear` are not equal.
- A range that mixes a calendar year with a counted one ("from 2010 to last year")
  still has no case.

## Alternatives considered

- **`upToYearsAgo(Int)`.** Smaller, and enough for the issue. "After this year" and
  "two years ago" would each need another breaking case.
- **Give the parser a clock and use `upTo`.** No new case, but the plan would hold a
  year that is wrong once the year changes.
- **Leave the date out and report `.relaxedConstraints`.** Breaks nothing, and does
  not answer the prompt.
