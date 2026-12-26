# ADR-0037: A film-maker's credits decide which of their films count

- **Status:** Accepted (in 21.0.0, unreleased)
- **Date:** 2026-12-26
- **Deciders:** Adam Young

## Context

"movies directed by Steven Spielberg" used `/discover/movie?with_crew=488`, which
matches a crew member in any job and has no parameter for one. The most popular
films he produced came first, *Back to the Future* among them, and "Hayao Miyazaki
movies" had *Avengers: Age of Ultron*, which thanks him (issue #609).
`/person/{id}/movie_credits` gives the job and department of every crew credit.

## Decision

- The person's own film credits say which films count. Discover still finds and
  sorts them, and its results are checked against those credits.
- Discover is read page by page until the result is full, every film asked for is
  found, or it has read as many pages as the person has credited films.
- What counts:

  | Prompt | Films |
  | --- | --- |
  | "directed by X" | a `Director` or `Co-Director` credit |
  | "written by X" | any credit in the Writing department, so novels count |
  | "music by X" | composed by X, then those with X's songs |
  | "X movies" | X's known department first, then X's other work |
  | "movies by X" | directed by X, or X's known department if X is known for another job behind the camera |

- `Thanks` and `In Memory Of` are never work.
- Of two film-makers, one needs the job and both must have worked on the film. TMDb
  credits *Fargo* to Joel Coen as director and to Ethan as writer.
- When nobody named has done the job, or only on films discover does not have,
  their other work is returned with `relaxedConstraints`. The job is the last thing
  to give way, after dates and genres.

## Consequences

- One request more for each film-maker, and one for every 20 films read. "movies
  written by Steven Spielberg" reads nine pages. Of the 13 film-makers measured,
  Roger Corman's writing credits need the most, at 14.
- Date, genre, company, runtime and rating filters work as they do for any other
  search, because discover still applies them.
- "movies by Tom Hanks" is the two films he directed.
- TV series are still a person's in any job, since they are answered from their TV
  credits.
- `crewRole` is one job for everybody in `people`. A prompt that gives two people
  different jobs uses `SearchPlan.crew`, see
  [ADR-0039](0039-a-job-for-each-person.md).

## Alternatives considered

- **Answer from the credits alone.** One request, but credits carry no company,
  runtime or country, so those filters would need a second path that has to agree
  with discover's.
- **Read the credits of each film discover finds.** A request for each film.
