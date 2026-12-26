# ADR-0039: The people a prompt names for a job have a list of their own

- **Status:** Accepted (in 21.0.0, unreleased; amended in part by
  [ADR-0041](0041-read-every-part-of-a-prompt.md), which replaces the splitting in
  `CreditedPeople`. `SearchPlan.crew` and how it is matched stand)
- **Date:** 2026-12-26
- **Deciders:** Adam Young

## Context

"movies with Tom Hanks directed by Steven Spielberg" names two people with different
jobs. `SearchPlan` had one list of people and one `crewRole` for all of them, so no
plan could say it, and the planner read the prompt as one long name (issue #634).

## Decision

- `SearchPlan` gains `crew`, a list of `CrewCredit` (a name and a role), with a
  default of none. It is used only when a prompt names somebody else as well. A
  prompt with one person keeps `people` and `crewRole`.
- `CreditedPeople` splits a prompt at the phrases that a name follows: "with",
  "starring", "directed by", "music by" and so on. A second "with" counts only when
  what follows is written like a name, so "with good ratings" does not.
- A film has to match everybody. Each job in `crew` is checked against the credits of
  the people named for it, as in
  [ADR-0037](0037-credits-decide-a-film-makers-films.md). Of two people named for the
  same job, one needs it.
- What a person in `people` counts for beside a `crew`:

  | Person | Discover parameter |
  | --- | --- |
  | known for acting | `with_cast` |
  | known for other work | `with_people`, checked against their credits because it matches `Thanks` too |
  | also named in `crew` | `with_cast` |

- "By" before a name suggests a director, but "Tom Hanks movies by Pixar" is weighed
  as a studio first, as in [ADR-0036](0036-weigh-person-title-and-studio.md).
- A prompt with a word such as "not" or "without" is not split. "Movies with Tom Hanks
  not directed by Steven Spielberg" would give the films it rules out.
- The on-device model still writes one list and one role. `PromptGrounder` reads from
  the prompt which of its people have the job.

## Consequences

- "movies with John Huston directed by Roman Polanski" is *Chinatown*, which Huston
  acts in, and "movies with Hans Zimmer directed by Christopher Nolan" works too.
- "Steven Spielberg movies with Tom Hanks" gives no job, so both are in `people`, and
  the films Spielberg directed come before those he produced.
- Beside another name, a word that finds only somebody obscure is reported as
  unresolved. TMDb has a person called "Batman", who would otherwise leave "Batman
  movies with Christian Bale" without a film.
- People with no film in common give an empty result.
- The name before "movies" is taken for a person's here, never a studio's or a
  title's, so "Marvel movies directed by Taika Waititi" finds nothing.
- TV prompts are not split, because TMDb cannot filter series by person.

## Alternatives considered

- **One list of people, each with a job, in place of `people` and `crewRole`.**
  Tidier, but it breaks everybody who reads or builds a plan.
