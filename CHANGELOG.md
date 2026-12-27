# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

<!-- Adding a new major-version ([X.0.0]) section? Read
     knowledge/next-major.md first — it lists approved breaking changes
     waiting for exactly this bump. Ship them or consciously re-defer. -->

## [21.0.0] - 2026-12-27

### Added

- `client.v4Account` — reads a TMDb account's favourites, watchlist and rated
  movies and TV series through the v4 API, with the user access token from
  `client.v4Authentication`, so a v4-only app no longer has to convert to a v3
  session first. Also adds TMDb's **personalised recommendations**
  (`movieRecommendations` / `tvSeriesRecommendations`), which have no v3
  equivalent. Rated items come back as `V4RatedMovie` / `V4RatedTVSeries`,
  carrying the user's `V4AccountRating` next to the list item. Adds
  `V4AccountService`, `V4AccountSortBy`, `all…` / `all…Pages` pagination, and
  `MockV4AccountService` plus samples in `TMDbTesting` (#541).

- Guest sessions can now create and delete ratings. `MovieService`,
  `TVSeriesService` and `TVEpisodeService` each gain `addRating` and
  `deleteRating` overloads that take a `GuestSession` in place of a `Session`,
  so an app can offer rating without a TMDb login. Read the ratings back with
  `client.guestSessions`. `MockMovieService`, `MockTVSeriesService` and
  `MockTVEpisodeService` in `TMDbTesting` record and stub the new methods. See
  the *Managing User Accounts* article.

- `DiscoverMovieFilter.country` — sends TMDb's `region` parameter to
  `/discover/movie`, so each result's `releaseDate` is the movie's release
  date in that country instead of its primary release date. Combined with
  `releaseDateMin` or `releaseDateMax`, only that country's releases in the
  date range are matched. It is separate from `watchRegion`, which only
  applies to the watch provider filters (#550).

- `SearchPlan.ListKind.trendingThisWeek` (in `TMDbIntelligence`) — TMDb's
  weekly trending list, which "trending TV shows this week" now asks for.
  `trending` is still the daily one (#607).

- `AggregateCrewMember.department` — the department a TV series or season
  crew member's jobs are in. TMDb lists a person once for each department they
  worked in, so it can differ from `knownForDepartment`: an actor who directed
  an episode is credited in `"Directing"` and known for `"Acting"`. The
  natural-language search now reports this department for a series' crew.

- `SearchPlan.runtimeMinMinutes` (in `TMDbIntelligence`) — the shortest runtime
  a natural-language search asks for. "at least 2 hours" gives `120` and "over 2
  hours" gives `121`. A plan can hold a minimum and a maximum, as in "between 90
  minutes and 2 hours" (#610).

- `SearchPlan.crew` and `SearchPlan.CrewCredit` (in `TMDbIntelligence`) — the
  people a prompt names for a job beside somebody else, with the job of each.
  "movies with Tom Hanks directed by Steven Spielberg" has Tom Hanks in `people`
  and Steven Spielberg in `crew`. It is empty for a prompt that names only one
  person, where `people` and `crewRole` are as before (#634).

- `DiscoverMovieFilter.companiesJoin` and `DiscoverTVSeriesFilter.companiesJoin`
  — match titles by any of the `companies` (`.or`) instead of all of them, as
  `genresJoin` and `keywordsJoin` already do. Also available as
  `withCompanies(_:joinedBy:)` (#606).

- `SearchPlan.originalLanguage` and `SearchPlan.originCountry` (in
  `TMDbIntelligence`) — where a prompt such as "French films" or "British tv
  shows" asks for titles to come from (#606).

- `ImageMetadata.countryCode`, and `languageCode` and `countryCode` on
  `VideoMetadata` — the region TMDb tags an image or video with, so a Brazilian
  Portuguese poster can be told apart from a European Portuguese one (#542).

- `WatchProvider.displayPriorities` and `displayPriority(forCountry:)` — the
  order to show providers in for each country, from the watch provider lists
  (#544).

- `firstCreditAirDate` on `TVSeriesCastCredit` and `TVSeriesCrewCredit` — when
  the person first appeared in a series or worked on it, rather than when the
  series began (#544).

- `fileType` on `ImageMetadata` and `NetworkLogo` — the format of the original
  company or network logo, such as `.svg` (#544).

### Changed

- **Breaking:** `HTTPRequest.Method` is now a struct with static members
  (`.get`, `.post`, `.put`, `.delete`) instead of an enum, so new methods can
  ship in a minor release without breaking a `switch`. This only affects you if
  you supply your own `HTTPClient`:
  - An exhaustive `switch` over a method needs a `default`. Better, translate it
    with `request.method.rawValue`, which is the supported pattern.
  - `HTTPRequest.Method(rawValue:)` no longer returns an optional. It accepts any
    token, so you can construct a method the library does not name, such as
    `PATCH`.
  - Interpolating a method, or passing it to `String(describing:)`, now gives its
    raw value (`"GET"`) rather than the enum case name (`"get"`) (#428).

- **Breaking:** `MovieService.nowPlaying` and `MovieService.upcoming` now return
  `DatedMoviePageableList` instead of `MoviePageableList`. It has the same `page`,
  `results`, `totalResults` and `totalPages`, and adds `dates`, a
  `ReleaseDateRange` with the `minimum` and `maximum` release dates TMDb used to
  choose the movies. If you pass the result on as a `MoviePageableList`, use its
  `pageableList` property. The `allNowPlaying…` and `allUpcoming…` sequences are
  unchanged. In `TMDbTesting`, `nowPlayingResult` and `upcomingResult` on
  `MockMovieService` change type to match, and `DatedMoviePageableList` and
  `ReleaseDateRange` each have a `.sample` (#544).

- **Breaking:** `TVSeasonService.accountStates` now returns `TVSeasonAccountStates`,
  and `TVEpisodeService.accountStates` returns `TVEpisodeAccountStates`. Both
  methods returned `AccountStates` before and threw on every call, because TMDb
  sends neither `favorite` nor `watchlist` for a season or an episode.

  A season gives you the rating of each of its `episodes`, and an episode gives you
  its own `rated`. For favourites and the watchlist, use
  `TVSeriesService.accountStates`. In `TMDbTesting`, the `accountStatesResult` stubs
  on `MockTVSeasonService` and `MockTVEpisodeService` change type to match, and both
  new models have a `.sample` (#553).

- On Apple platforms, a request made while offline now throws
  `TMDbError.network` straight away, as the *Handling Errors* article already
  said. The default `URLSession` used to wait for connectivity, so the call
  neither returned nor threw until the network came back. If you relied on the
  wait, enable `TMDbConfiguration.retry` or supply your own `HTTPClient` (#570).

- **Breaking:** `CollectionTranslation.id` now includes the country, so it reads
  `pt-BR` where it used to read `pt`. TMDb sends one translation per region, and
  *Star Wars* has two Portuguese and three Chinese ones, so entries shared an ID
  and a SwiftUI `ForEach` could not tell them apart. If you read `id` as a
  language code, use `languageCode` instead (#562).

- **Breaking:** `SearchPlan.RelativeDate` (in `TMDbIntelligence`) gains
  `since(Int)` and `upTo(Int)`, for a date with one end open: "since 2015" is
  `since(2015)` and "before 1980" is `upTo(1979)`. It also gains `lastYear`, the
  calendar year before the current one (#619), and `yearsFromNow(start:end:)`, a
  range counted from the current year with either end open: "before this year" is
  `yearsFromNow(start: nil, end: -1)` and "after this year" is
  `yearsFromNow(start: 1, end: nil)` (#642). A `switch` over `RelativeDate` with
  no `default:` needs the four new cases. A lone upper bound from the on-device
  model, which used to become `exactYear`, is now `upTo`.

- **Breaking:** `SearchDegradation` (in `TMDbIntelligence`) gains
  `similarityApproximated`, for a prompt that asks for TV series like a movie,
  movies like a TV series, or titles like another that are upcoming or out now. A
  `switch` over it with no `default:` needs the new
  case. `SearchPlan.mediaType` on a `similar` plan is now always the kind of title
  to return, so "movies like Inception" gives `movie` where it gave `nil` (#608).

### Deprecated

- `KeywordService.movies(forKeyword:page:language:)`, `movies(forKeyword:)`,
  `allMovies(forKeyword:language:)` and `allMoviesPages(forKeyword:language:)` —
  TMDb has deprecated the `/keyword/{keyword_id}/movies` endpoint they wrap. Use
  `DiscoverService.movies(filter:)` (or `allMovies(filter:)`) with a
  `DiscoverMovieFilter(keywords: [keywordID])` instead. They are queued for
  removal in the next major version.

### Fixed

- Models holding a date can be read back after being saved with a plain
  `JSONEncoder`, or a `PropertyListEncoder`. Decoding them used to throw,
  because these encoders do not write a date as the string TMDb sends. This
  affects movies, TV series, seasons, episodes, people, credits, list items,
  release dates, reviews, videos and changes (#559).
- `Show` now encodes its `media_type`, so a saved `Show`, or a `PersonListItem`
  with known-for shows, can be decoded again (#560).
- A person's movie and combined credits decode when one of the films has been
  deleted from TMDb. TMDb still lists such a film, without its genres, and that one
  credit failed the whole response for people such as Peter Jackson and Lana
  Wachowski. Its `genreIDs` is now empty. "Peter Jackson movies" also failed for this
  reason in natural-language search (#639).
- `PersonCombinedCredits.allShows` no longer drops a movie or TV series when the
  two share an ID, such as Steven Spielberg's *The Color Purple* and *Columbo*
  (#556).
- Calling `next()` again after a page fails to load now retries that page in
  `PagedAsyncSequence` and `PagedPagesAsyncSequence`, instead of skipping it
  (#557).
- Iterating every page of a long list, such as `discover.allMovies()`, now
  finishes after the last page TMDb serves instead of throwing. That is page 500
  for most lists, including sequences built with `init(pageFetcher:)`, and page
  20,000 for the change lists (#558).
- `MovieService.accountStates` and `TVSeriesService.accountStates` no longer throw
  for a title the user has not rated. TMDb sends `"rated": false` rather than
  `null`, and `AccountStates` now decodes it as a `nil` rating (#552).

- `ListService.create` now applies its `language`. The request sent the wrong key,
  which TMDb ignored, so every list was created in English (#571).

- `ListService.clear` now clears the list. TMDb only reads the confirmation from
  the query, and it was sent in the body, so every call was rejected (#572).

- Appending `.images` to movie, TV series, TV season or TV episode details now
  also returns images that have no language, which includes most backdrops.
  Previously, setting a language dropped them. Regions are ignored when choosing
  images, so `pt-BR` returns Portuguese images, as the `images(for…)` methods
  already do (#555).
- Natural-language search in `TMDbIntelligence`:
  - Asking the on-device model for a film's composer, screenwriter or
    cinematographer now finds them. The model's names for those roles did not
    match TMDb's job titles, so the search returned nobody (#569).
  - Genre and mood searches keep their genres for TV and for clients set to a
    language other than English. Movie genres that TMDb combines for TV now
    resolve, such as science fiction to *Sci-Fi & Fantasy* (#574).
  - A TV search that cannot be resolved now falls back to popular TV series
    instead of popular movies (#575).
  - Punctuation around a word no longer changes the result, so "Tom Hanks
    movies?" finds his films instead of a title (#568), and "Who’s in Dune" works
    with a curly apostrophe (#565).
  - A title keeps words such as "in" and "from", and a year at its end, so "cast
    of Once Upon a Time in Hollywood" and "movies like Blade Runner 2049" look up
    the full title. If "Dune 2021" matches no title, the year picks the release
    (#564).
  - "Bee Movie" and "The LEGO Movie" are title searches, not people (#563).
  - "movies by Steven Spielberg" returns films he made, not films he appears in.
    The plan's `crewRole` is now `Director` for these prompts (#566).
  - "popular movies from the 90s" and "top rated movies from 2019" apply the date.
    They now produce a `browse` plan instead of a `list` plan (#567).
  - A question about a title, such as "cast of E.T." or "who directed Wall-E",
    now picks the best-known title that matches, judged by TMDb's vote count.
    "E.T." finds *E.T. the Extra-Terrestrial* rather than an obscure film of that
    exact name, "Godfather" finds *The Godfather*, and "Leon", "Wall-E" and
    "Shogun" match *Léon: The Professional*, *WALL·E* and *Shōgun*. Unrelated
    results no longer win for being popular. Where a film and a series share a
    name, the one with more votes now wins, so "cast of It" is the 2017 film and
    "cast of the show It" is the 1990 series (#577).
  - A sequel's number matches in digits or Roman numerals, so "cast of Rocky 2"
    finds *Rocky II* and "cast of Die Hard II" finds *Die Hard 2*. When a title
    with a number in it has no exact match, it is searched for once more with the
    number in the other spelling (#596).
  - A number in a title also matches when it is spelled out, so "cast of Ocean's
    11" finds *Ocean's Eleven*, "Toy Story Two" finds *Toy Story 2* and "Fifty
    First Dates" finds *50 First Dates*. A number word with no exact match is
    searched for in digits and then in Roman numerals. A title that is only a
    number still matches as typed, because *Nine* and *9* are different films
    (#603).
  - A sequel with no number in its own title is found by its number, so "cast of
    Avengers 3" is *Avengers: Infinity War* and "cast of Thor 3" is *Thor:
    Ragnarok*. They found the first film, which has more votes. "cast of Halloween
    3" finds *Halloween III: Season of the Witch* (#614).
  - A question about a title ending in "Movie" now finds that title, such as "cast
    of Bee Movie", "who directed The LEGO Movie" or "movies like Bee Movie". It
    needs the capital, as "Bee Movie" on its own does (#597).
  - "the movie" or "the film" in front of a title is no longer read as part of it,
    and restricts the search to movies, so "cast of the movie Jaws" returns the
    cast of *Jaws*. The plan's `mediaType` is `movie` for these prompts (#597).
  - A question about a TV series now reads its credits from every season. They
    came from the latest season only, so "cast of The Office" had no Steve Carell
    and "who directed Breaking Bad" returned nobody. Cast and crew are ordered by
    the number of episodes they worked on.
  - A date after the title picks the release, so "who directed Dune in 1984" is
    David Lynch and "cast of Ghostbusters (2016)" is the 2016 cast. The plan's
    `date` is now set for cast and crew questions.
  - A title typed in its original language finds the well-known title, so "cast
    of La vita è bella" is *Life Is Beautiful* rather than a 1943 film of that
    name, and "&" matches "and", so "Law and Order" finds *Law & Order*.
  - "show me the cast of Dune" and "show me popular movies" are no longer taken
    to ask for TV series.
  - Longer ways of naming a role are read whole: "who is the director of
    photography of The Revenant", "who wrote the screenplay for Chinatown", "who
    wrote the music for Star Wars", "executive producer of The Dark Knight" and
    "who wrote and directed Pulp Fiction". "screenwriter of" no longer includes
    the author of the novel, and a composer question no longer lists everyone
    with a song on the soundtrack.
  - "music by Hans Zimmer" returns the films he scored, instead of the crew of
    a film called *Hans Zimmer*.
  - More phrasings are understood, such as "who was in Jaws", "who is in the
    cast of Friends", "who made Jaws", "who edited Whiplash" and "writers of
    Seinfeld". Extra spaces in a prompt no longer hide what it asks.
  - A date with one end open is now a range. "Tom Hanks movies since 2015",
    "popular movies before 1980", "movies like Heat after 2010", "2015 or later"
    and "until 1990" were each read as that one year, so "after 2010" returned
    only films from 2010.
  - Two dates make a range however they are joined: "from 2010 to 2015",
    "2010-2015", "1994 through 1999" and "the 80s and 90s". Only "between X and
    Y" did, and the others kept the first year alone.
  - "early", "mid" and "late" narrow a decade, so "the late 90s" is 1997 to 1999.
    Decades can be spelled out or written with an apostrophe ("the eighties",
    "80's"), and a count of years can be a word ("the last five years", "the
    past decade").
  - A popular or top rated list keeps every date and runtime it is given.
    "popular movies from the last 5 years", "popular movies in the eighties" and
    "popular movies under 2 hrs" returned today's popular list unfiltered.
  - "last year" and "the past year" are the previous calendar year, so "horror
    movies from last year" no longer returns every year. "the last few years"
    counts back three years and "the last couple of years" two. "Last Year at
    Marienbad" is still a title (#619).
  - "this year" is read wherever "last year" is. "this year's popular movies"
    returned the popular list with no date, "Tom Hanks movies this year" was not
    understood, and "movies with Zendaya this year" looked for a person called
    "Zendaya this year". "this year's Tom Hanks movies" and "last year's French
    movies" work too, and "This Year's Love" is still a title (#622).
  - The years around a recent one are read: "Tom Hanks movies before this year",
    "popular movies until last year", "horror movies before the last 5 years" and
    "popular movies after this year". The date used to be left out (#642).
  - "no older than 2010" and "no later than last year" were read as the opposite,
    "older than" and "later than" (#642).
  - More ways of giving a maximum runtime are read: "under 2 hrs", "under 90
    mins", "shorter than 2 hours", "under an hour and a half" (which was read as
    an hour), "under 2 hours 30 minutes" (which was read as 2 hours) and "under
    1.5 hours".
  - A maximum runtime no longer lets in titles whose runtime TMDb does not know.
    Films not yet released topped "popular movies under 90 minutes".
  - "popular people" and "popular actors" return TMDb's popular people. Every
    list of people returned the trending ones.
  - "Christopher Nolan movies" returns the films he made. A name followed by
    "movies" always meant the films that person appears in, so a director,
    writer or composer got their cameos and the documentaries about them. A
    person TMDb knows for acting still gets the films they are in.
  - "Vince Gilligan shows" returns the series he made, such as *Breaking Bad*,
    rather than the talk shows he appeared on. TV searches by person read crew
    credits as well as cast.
  - "movies directed by Steve McQueen" finds the director of *12 Years a Slave*.
    Of two people with one name, the first was taken whatever the prompt asked.
  - Two names are two people: "movies with Tom Hanks and Meg Ryan", "Brad Pitt &
    George Clooney movies". They were searched for as one name, found nobody,
    and returned the popular list.
  - "Marvel movies", "Star Wars films" and "Harry Potter movies" no longer return
    the films of an unknown person of that name. The name is looked up as a
    person, a title and a studio, and the best known of them wins, so "Tom Hanks
    movies" and "Cher movies" are still theirs (#606).
  - "James Bond movies", "Narnia movies" and "Jack Ryan movies" return the films of
    that series. Their titles do not start with the name, so an unknown person of
    that name was found instead (#627).
  - "French films", "Korean movies" and "British tv shows" return titles in that
    language or from that country. They were read as a person's name (#606).
  - Both work beside a list word: "popular Marvel movies", "upcoming French
    films" (#606).
  - "tom hanks movies" returns the same films as "Tom Hanks movies" on a device
    without the on-device model. It was searched for as a title (#606).
  - Words around a name are no longer part of it: "Show me Tom Hanks movies",
    "Best Tom Hanks movies", "movies with Tom Hanks that are critically
    acclaimed". "Best movies" and "New movies" no longer search for a person
    called Best or New. A title that starts with such a word is still the
    title: "Get Out movies", "Good Will Hunting movies".
  - When nobody has the name, titles of that name are returned instead of the
    popular list, so "Mission Impossible movies" finds the films.
  - On Apple platforms, a person's name is read from the shape of the prompt
    before Apple's name recognition is used, which cut, padded or split some
    names. "films starring Leonardo DiCaprio" and "Tarantino movies" returned
    the popular list, and "Michael B. Jordan movies" returned Michael Caine's.
    The plan's `people` is now the name as typed, such as "Best Tom Hanks"
    (#616).
  - "movies with Tom Hanks and dogs" finds his films and reports "dogs" as
    unresolved, instead of looking for films he shares with a person called
    Dogs (#616).
  - A closing "please" or "thanks" is no longer searched for as part of the
    title or name, so "cast of Breaking Bad please" finds the cast.
  - The on-device model no longer adds a date, runtime or rating nobody asked
    for. "tom hanks movies" returned only this year's films, and so did "horror
    movies from the 80s". These filters now come from the words in the prompt,
    so in a language other than English only a year such as "1994" is understood
    (#615).
  - "90 minutes or less" and "max 90 minutes" are read as a maximum runtime
    (#615).
  - "shows like Inception" finds the film and returns TV series that share its
    genres and keywords, instead of recommendations for an unrelated series, and
    "movies like Breaking Bad" returns movies. TMDb only recommends titles of the
    same kind, so these results carry the new `similarityApproximated` (#608).
  - "movies like Inception but scarier" no longer looks for a film of that whole
    name, "Die Hard but funnier" is read the same way, and "I loved Arrival, any
    movies like it?" is about *Arrival*. "More movies like that one", with no title
    in it, has no plan (#608).
  - "Something Like Summer", with those capitals, finds the film of that name
    (#608).
  - "popular movies like Inception" and "movies like Inception that are popular"
    find films like *Inception*, the most popular first. "upcoming movies like
    Dune" finds films that share its genres and keywords and are not out yet, and
    "in cinemas" and "airing today" work the same way. A list word in the title
    belongs to it: "shows like Popular Mechanics for Kids" (#630).
  - A date on "movies like X" is applied to up to three pages of recommendations.
    "movies like Heat from the 80s" returned one film (#608).
  - A list word such as "popular" or "highly rated" no longer hides the rest of
    the prompt. "popular movies with Tom Hanks" and "highly rated Tom Hanks
    movies" return his films, "upcoming Tom Hanks movies" those not released yet,
    and "Popular Mechanics for Kids" finds that series. These used to return the
    general list. The plan's `list` is now also set for a person's films, to say
    which list word was used (#607).
  - "upcoming TV shows" returns series that have not started, instead of those
    on the air now (#607).
  - "popular movies people love" returns movies instead of people (#607).
  - A minimum rating now applies to a person's TV series, as it does to their
    films (#607).
  - "over 2 hours", "longer than", "at least" and "between 90 minutes and 2
    hours" are read as a minimum runtime. "Tom Hanks movies over 2 hours" used to
    return all his films, and the on-device model took "over 2 hours" for a
    maximum (#610).
  - "rated over 8", "rated 7 or higher" and "with a rating above 7.5" set that
    minimum rating (#610).
  - A movie search with a runtime returns only movies of that length. TMDb also
    matches the runtime of a movie's translations, so films well outside it were
    returned. The check takes one request for each movie found (#610).
  - A minimum rating, "highly rated" included, leaves out titles with fewer than
    200 votes, as TMDb's own top rated lists do. If that finds nothing, 20 votes
    are enough (#610).
  - Films in cinemas or coming soon are narrowed by a runtime or a rating
    ("movies now playing rated over 7") and keep to those release dates (#610).
  - Words that describe a title rather than name it no longer hide it: "who
    directed the 1984 Dune", "the original Suspiria", "the new Nosferatu", "the
    Netflix show Dark", "cast of Fargo the series", "who directed Alien again?".
    TMDb is searched for the title as typed first, so "The New Mutants" is still
    that film. "The original" is the earliest release of the name that is known
    well enough, and "the new" or "the remake of" the latest (#611).
  - "cast of the office tv show" and "who directed the Chernobyl series" get a
    plan, and "cast of I Love the 80s" finds that series (#611).
  - On Apple platforms, an English prompt with a foreign title or name is no
    longer taken for another language. "cast of La vita è bella", "movies like
    Cidade de Deus" and "Meg Ryan films" found nothing without the on-device
    model (#617).
  - A question can come after the title: "Jaws cast", "Inception's cast",
    "Succession cast list", "Jaws director" and "Interstellar composer" were
    searched for word for word and found nothing. When the whole prompt is a
    title, such as *The Ghost Writer*, the search still finds that title, though
    its plan is now the question (#605).
  - "who created Breaking Bad" and "creator of Fleabag" return a series'
    creators. For a film they return the director. The plan's `crewRole` is
    `Creator` (#605).
  - "which director made Vertigo", "who shot Blade Runner 2049" and "more like
    The Office" are understood (#605).
  - "movies directed by Steven Spielberg" returns the films he directed, "movies
    written by Aaron Sorkin" those with a writing credit and "music by Hans Zimmer"
    those he composed for, before any that only have a song of his. Any crew job
    counted, so films Spielberg had only produced came first. "Hayao Miyazaki
    movies" starts with the films he directed and leaves out those that only thank
    him. "movies by" somebody known for another job behind the camera, such as
    Stephen King, returns their work in that job. A job the person never did gives
    their other films, with `relaxedConstraints` (#609).
  - A genre or mood in a prompt no longer needs the on-device language model.
    "horror movies from the 80s", "sci-fi movies under 2 hours", "best thrillers
    of 2020", "popular animated shows", "Korean horror movies" and "funny movies"
    were searched for as titles and found nothing. A genre also narrows a
    person's titles ("Tom Hanks comedies", "action movies starring Tom Cruise")
    and similar ones ("comedies like Superbad"). Where the model is available,
    these prompts are now planned by rule and not by the model, which often
    dropped the genre, the date or the person. A prompt with a word the rules do
    not know still goes to the model. "highly rated movies like Inception" keeps
    to the highly rated ones (#612).
  - "movies with Tom Hanks directed by Steven Spielberg" returns the films with
    the one in them that the other directed. It was read as one name, and
    returned the popular list. "written by", "music by" and "starring" work too,
    in either order, as do "Tom Hanks movies directed by Steven Spielberg" and
    "Steven Spielberg movies with Tom Hanks". When one name is nobody's, it is
    reported as unresolved and the other person's films are returned (#634).
- With `TMDbConfiguration.cache` enabled, creating a v3 request token is no
  longer cached. Two people signing in through one `TMDbClient` could be given
  the same token, letting one of them create a session on the other's account.
  `HTTPRequest.isUserSpecific` is now `true` for these requests, so a custom
  caching `HTTPClient` that honours it is covered too (#554).
- With `TMDbConfiguration.cache` enabled, a successful response whose body is
  empty or not JSON, such as an HTML error page a proxy sent with a 200 status,
  is no longer cached. It used to make every later call to that endpoint throw
  until the entry expired (#561).
- `images.refresh()` now always asks TMDb. It could be answered by the in-memory
  cache, or by the on-disk `URLCache` on Apple platforms, and return the old
  configuration as if it were new. Adds `HTTPRequest.ignoresCachedResponse`,
  which a custom caching `HTTPClient` should honour (#573).
- On Linux, cancelling a request just after it starts no longer crashes the
  process. The crash was in Foundation's `URLSession`, when it looked the request
  up in its cache, so the default session on Linux no longer has a `URLCache`. It
  never stored TMDb's responses there, so nothing is fetched more often (#537).

## [20.0.0] - 2026-12-03

### Added

- `TMDbError.cancelled` — task cancellation is now its own error case instead of
  being reported as a network failure. See the *Handling Errors* article.

- `client.v4Lists` — TMDb v4 lists. Unlike the v3 `client.lists`, a v4 list
  holds **movies and TV series together**, can be private, and can carry a
  comment on each item. All eleven operations are covered: reading a list and
  its items, checking whether an item is present, listing an account's lists,
  creating, updating, adding, commenting, removing, clearing and deleting.

  Reading a public list needs no user credential; everything else takes an
  access token from `client.v4Authentication`. Adds `V4ListService` and its
  models, plus `MockV4ListService` and samples in `TMDbTesting`. See the
  *Authenticating with the v4 API* article.

- `NaturalLanguageSearchError.searchFailed(TMDbError)` (in `TMDbIntelligence`) —
  a TMDb request that fails while a natural-language search is being carried out
  now reports as itself, carrying the underlying `TMDbError`. Unlike
  `.planningFailed`, it compares by cause, so a rate limit can be told from a
  network drop.

- **Breaking:** `SearchDegradation` (in `TMDbIntelligence`) gains an
  `.other(String)` case. This only affects you if you switch **exhaustively** over
  it — add an `.other` branch, or a `default`.

  It is a reserved growth slot carrying a stable identifier. From here on, new
  kinds of degradation ship as `.other` in a **minor** release rather than as new
  cases, so a `switch` written against 20.0.0 keeps compiling. Render `.other` the
  way you would render a degradation you do not recognise.

- `NaturalLanguageSearchAvailability.Reason.unknown` (in `TMDbIntelligence`) — an
  availability reason or state added by a future OS now surfaces here. It was
  previously reported as `.modelNotReady` (an unrecognised unavailability reason)
  or `.unsupportedOS` (an unrecognised availability state), so a caller would
  either wait for a model download that was never pending, or tell the user to
  upgrade an OS that is already current.

- `TVSeason.showID` — the identifier of the season's parent TV series, where
  TMDb sends one. It appears on every surface carrying a `TVSeason`:
  `TVSeasonDetailsResponse.season`, `TVSeries.seasons`,
  `FindResults.tvSeasonResults`, and the new `TaggedImageMedia.tvSeason`.

  It is `nil` wherever the endpoint omits it, which is most of them — a season
  fetched as `tvSeasons.details(forSeason:inTVSeries:)` or read off a series
  already knows its parent, so TMDb does not repeat it. The two endpoints that
  do send it are `/find` and `/person/{id}/tagged_images`, where a season
  arrives with no surrounding context.

- `client.v4Authentication` — TMDb v4 user authentication. Create a request
  token, send the user to the approval URL, then exchange the approved token
  for a long-lived user access token; revoke it with `deleteAccessToken(_:)`.
  Adds `V4AuthenticationService`, `V4RequestToken` and `V4AccessToken`, plus
  `MockV4AuthenticationService` and samples in `TMDbTesting`.

  These endpoints authenticate with a bearer credential and reject a v3 API
  key, so they require a client created with `TMDbClient(bearerToken:)` using
  your API Read Access Token. See the *Authenticating with the v4 API* article.

### Fixed

- A `TMDbClient` no longer leaks a `URLSession` when it is released. The client
  creates a private, cache-free session for user-specific requests and never
  invalidated it, so an app or test suite that built clients repeatedly
  accumulated sessions and their connection pools. Your own injected session is
  left untouched (#430).

- `TMDbConfiguration.system` — the default for every `TMDbClient` initializer —
  no longer sends `language=und` when the system locale's language is
  undetermined, as it often is in a Linux container with no locale configured.
  The default language is left unset instead. Server deployments should pass an
  explicit configuration (#430).

- A list item (`lists.details(forList:)`, `lists.items(forList:)`) with a
  malformed, non-empty `release_date` or `first_air_date` now throws a
  `DecodingError`, as every other model's dates do, instead of quietly decoding
  as `nil`. An empty date still decodes as `nil` (#430).

- `Person.birthday` and `Person.deathday` now decode an empty string as `nil`,
  matching `Person.homepageURL`, instead of failing the whole person (#430).

- With a custom `HTTPClient`, a successful response with no body now throws
  `TMDbError.decode` rather than a context-free `.unknown`; and a response that
  is not an HTTP response now throws `.network` (#430).

- `VideoSize.unknown` now encodes as `0` instead of `2161`, a fake size one past
  `.s2160` (#430).

- A malformed day-precision date now fails to decode instead of quietly becoming
  a different, plausible-looking date. The parser rolled impossible components
  over, so `"release_date": "2025-13-45"` decoded as 14 February 2026 and
  `"0000-00-00"` as a date before year 1, with no error and no `nil` for a caller
  sorting or filtering by date to notice. Such a value now throws a
  `DecodingError`, the same as any other unparseable date. This covers every
  day-precision `Date` — release and air dates, birthdays and deathdays — on
  both the v3 and v4 APIs. Valid dates, including leap days, are unaffected (#491).

- `tvSeasons.details(forSeason:inTVSeries:)` no longer throws for a season in
  which one guest star's person no longer resolves (Game of Thrones season 3, for
  one). TMDb sends such a credit with no `id` or `name`, only an internal
  `person_id`, and that single entry used to fail the whole season. An episode's
  guest star or crew credit with no person `id` is now skipped, as TMDb's own
  episode endpoints do; anything else malformed still throws (#520).

- On Linux, TMDb no longer declares `URLSession` and `URL` `Sendable` on behalf
  of every module in your binary. The package added its own `@unchecked
  Sendable` conformances for both, which silenced the compiler's checks on
  *your* code too, and would have become a duplicate-conformance error once the
  toolchain declared them itself. swift-corelibs-foundation and swift-foundation
  already make both types `Sendable` on Swift 6.1, the minimum this release
  supports, so your code compiles exactly as before (#424).

- A page that decodes to no results only because every row on it was skipped
  (an unmodelled `media_type`) no longer ends auto-pagination. `PagedAsyncSequence`
  carries on to the next page, and `PagedPagesAsyncSequence` yields the empty
  page and carries on, instead of silently discarding every remaining page. The
  walk is still bounded by the endpoint's `totalPages`; where an endpoint
  reports no total, such a page still ends the sequence. A genuinely empty page
  ends it as before.

- `allTaggedImages(forPerson:)` no longer yields each image once per page.
  TMDb ignores `page` on `/person/{id}/tagged_images` — every page returns the
  same images while `total_pages` reports more than one — so walking the
  sequence repeated every image. It now skips images it has already yielded and
  ends at the first page that adds nothing new; `allTaggedImagesPages(forPerson:)`
  likewise stops at that page instead of yielding it again. `taggedImages(forPerson:page:)`
  now documents that its `page` argument has no effect (#488).

- `authenticateURL(for:redirectURL:)` now percent-encodes the request token as a
  single path segment. A token containing `/`, `?` or `#` could previously add
  path components to the approval URL on `themoviedb.org` rather than staying in
  its own segment. Real TMDb request tokens are hex, so the URL you get for one is
  unchanged (#454).

- **Breaking:** `TaggedImageMedia` gains a `tvSeries(TVSeriesListItem)` case, and
  tagged images attached to a whole TV series stop being thrown away. TMDb sets a
  tagged image's nested `media_type` to `"tv"` when the image belongs to a series
  rather than to a movie or a single episode; the library modelled only the
  latter two, so every such image was silently discarded while decoding the page.
  It is not a rare shape — 56 of 219 rows across a live sample of 30 people, and
  for a TV-heavy person it is most of the page (18 of 20 for person 17419).

  It was worse than a short page. Because the rows were dropped *before* the
  results array was assembled, a page whose images were all TV series decoded to
  **no results at all** — and an empty page ends a `PagedAsyncSequence`. So
  `allTaggedImages(forPerson:)` and `allTaggedImagesPages(forPerson:)` stopped
  there and discarded every remaining page, rather than merely skipping rows.

  This affects you at compile time only if you switch **exhaustively** over
  `TaggedImageMedia` — add a `.tvSeries` branch, or a `default`. It is also
  breaking *silently*: pages that were quietly short now return the missing rows,
  so result counts grow, and code that treated "not `.movie`" as "must be an
  episode", or that funnels the unexpected through a `default:` arm, changes
  behaviour with nothing to stop it compiling.

  The two nested `media_type` values still unmodelled when this landed —
  `tv_season` and `collection` — are modelled by the entry below, in the same
  release.

- **Breaking:** `TaggedImageMedia` gains `tvSeason(TVSeason)` and
  `collection(CollectionListItem)` cases, and tagged images attached to a single
  season or to a movie collection stop being thrown away. This closes the same
  gap as the entry above for the last two media types TMDb is known to send on
  `/person/{id}/tagged_images`; the endpoint's observed vocabulary is now fully
  modelled.

  Both are rarer than `tv`: across a live sweep of 900 people and 3,386 tagged
  images, `tv_season` accounted for 29 rows (0.86%) and `collection` for 1
  (0.03%). Rarity is the point — the loss was silent, so it never surfaced as a
  complaint.

  It was worse than a short page, for the same reason as above: rows are dropped
  *before* the results array is assembled, so a page whose images were all of one
  unmodelled type decoded to **no results at all**, and an empty page ends a
  `PagedAsyncSequence` — truncating `allTaggedImages(forPerson:)` rather than
  merely shortening it.

  This affects you at compile time only if you switch **exhaustively** over
  `TaggedImageMedia` — add `.tvSeason` and `.collection` branches, or a
  `default`. Two silent changes to watch for as well. Pages that were quietly
  short now return the missing rows, so result counts grow. And
  `TaggedImageMedia.id` for a `.tvSeason` is the **season's** identifier, not its
  parent series' — code that learned from the `.tvSeries` case above to read a
  series id off `media.id` will now sometimes get a season id instead. Use
  `TVSeason.showID` to reach the series.

  A nested `media_type` this library does not model is still skipped while
  decoding rather than failing the page, exactly as before. Nothing here proves
  TMDb will not add a sixth: a 12-person sweep once found three types, 30 found
  four, and 900 found five.

- **Breaking:** Day-precision dates are now interpreted at **GMT** instead of
  the machine's current time zone, in both directions.

  A TMDb day-precision value like `"1999-10-15"` carries no time zone, and the
  library used to resolve it against whatever zone the machine happened to be
  in. The same release therefore became a *different* `Date` instant on every
  machine — a server on UTC and a device on UTC+13 disagreed by up to 26 hours,
  so the "same" date compared unequal across platforms and any UTC-based
  re-formatting could display the previous day.

  The outbound direction was a live wrong-results bug, not just a
  representational one. The same formatter renders `Date` query parameters for
  the `discover` and `changes` endpoints, so a caller west of Greenwich asked
  TMDb for the **wrong calendar day**: passing `2024-01-01T00:00:00Z` as
  `startDate` sent `start_date=2023-12-31` at UTC-8, and the results came back
  accordingly.

  Separately, the movie `changes` methods — `movies.changes(forMovie:…)`,
  `movies.changes(startDate:endDate:page:)`, `changes.movieDetails(forMovie:…)`
  and `changes.movieChanges(…)` — never used that formatter at all. They sent a
  `Date`'s raw description, e.g. `start_date=2024-01-01 00:00:00 +0000`. They
  now send `2024-01-01` like every other `changes` method. TMDb accepted both
  forms, so results are unchanged, and because the raw description is always UTC
  this was never zone-dependent — unlike the rest of this entry, it affects the
  request sent from **every** zone, including UTC.

  Breaking, and silently so — nothing stops compiling, and **code that was
  correct before is wrong after**. Three things to check:

  1. **Displaying a date.** `releaseDate.formatted()` and friends use the
     device's time zone. Previously the instant was local midnight, so that
     rendered the right day; now it is GMT midnight, so it renders the
     **previous day** anywhere west of Greenwich — and the previous *year* for
     a 1 January release formatted with `.year()`. Format with an explicit
     zone instead:

     ```swift
     let dayStyle = Date.FormatStyle(date: .abbreviated, timeZone: .gmt)
     print(releaseDate.formatted(dayStyle))
     ```

     The same applies to reading components: use a `Calendar` with
     `timeZone = .gmt`, not `Calendar.current`.

  2. **Supplying a filter date.** `startDate:` / `endDate:` on the `changes`
     methods and `releaseDateMin:` / `releaseDateMax:` /
     `firstAirDateMin:` / `airDateMin:` (and their `Max` forms) on the discover
     filters are now read as their **GMT** calendar day. A value built from a
     local calendar may now query a different day than it did before — rebuild
     those at GMT.

  3. **Persisted or cached values.** The same TMDb date now resolves to a
     different instant by the size of your local UTC offset, so equality checks
     against previously stored dates will not match.

  The affected properties are the day-precision ones: movie release dates, TV
  first/last air dates, season and episode air dates, and person birthdays and
  deathdays. Timestamp-precision values (review and video timestamps, change
  dates, session expiries) were already GMT and are unaffected.

  `TMDbTesting`'s sample values were already absolute GMT-midnight instants, so
  they now agree exactly with what the decoder produces.

- **Breaking:** `TMDbError.network(_:)` no longer hands your API key to whatever
  you log the error to. A `URLSession` failure carries the whole URL of the
  request that failed in its `NSError` `userInfo`, and for a client created with
  `TMDbClient(apiKey:)` that URL contains the `api_key` query item — so an
  ordinary timeout, DNS failure or dropped connection put the credential into
  consumer logs, crash reports and analytics breadcrumbs. The library already
  scrubbed token-bearing *path* segments from `TMDbErrorContext.endpointPath`;
  it now covers the failing URL too.

  The value of any credential-bearing query item (`api_key`, `session_id`,
  `request_token`, `guest_session_id`), and any guest session id or account id
  in the path, is replaced with `REDACTED`. The attached error keeps its
  `domain`, `code` and `localizedDescription`, so branching on those is
  unaffected, and on Apple platforms it still bridges to `URLError`.

  Breaking, and silently so — nothing stops compiling. The other diagnostic
  `userInfo` entries (`NSUnderlyingError` and the related-task keys) are
  **dropped** rather than scrubbed, because they can nest a second copy of the
  same URL, so code reading them will now find them absent. An error with
  nothing to redact — including one thrown by your own `HTTPClient` — is
  attached exactly as raised, so its concrete type still matches in a `catch`.

  The v4 bearer token itself was never at risk — it travels as a header, never
  in a URL. A `session_id` was: a user-scoped v3 call carries it as a query item
  whichever way the client was created, so `TMDbClient(bearerToken:)` leaked one
  too wherever you passed a session id.

- A type conforming to one of the service protocols itself, rather than using
  `TMDbTesting`'s mocks, no longer risks an infinite recursion. 54 protocol
  conveniences shared their requirement's signature, differing only by default
  argument values — which are not part of a signature for witness matching, so
  each convenience *was* that requirement's default implementation. A conformer
  that omitted the requirement compiled, then recursed until the stack
  overflowed, where a compile error was intended. Each is replaced by explicit
  overloads covering every combination of the parameters it can drop (306 in
  all), so **no call site needs to change**. This completes the sweep begun
  earlier in this release, which fixed the 37 single-default sites (see below).

  One caveat, and it is not a call-site one: an *unapplied* reference to these
  methods — `let fetch = client.movies.popular` — now has several candidates
  where it had one, so it may need an explicit function-type annotation.

  Also removes a `MovieService.releaseDates(forMovie:)` convenience that
  duplicated its own requirement exactly and called itself. Its signature was
  identical, so callers are unaffected and now reach the requirement.

- **Breaking:** cancelling a task no longer surfaces as `TMDbError.network`. A dismissed
  SwiftUI `.task {}` looked like an outage, `withThrowingTaskGroup` sibling
  cancellation produced N phantom network errors, "retry on network error" logic
  re-ran work the user had cancelled, and telemetry counted cancellations as
  outages. Cancellation the library observes now throws `TMDbError.cancelled`,
  and is never retried.

  `URLSession.invalidateAndCancel()` and app teardown raise the same underlying
  code while the caller's task is alive; those remain `TMDbError.network`, since
  they are real failures rather than the caller changing their mind.

- **Breaking:** `client.images` no longer blocks a cancelled caller. A caller
  waiting on the shared configuration fetch was dragged along to the end of it —
  up to ~30s, or minutes with retry enabled. It now abandons its wait and throws
  `TMDbError.cancelled` where it previously returned the fetched value; the
  shared fetch still runs on and delivers to every other caller. A caller served
  from the cache never suspends and is unaffected.

- **Breaking:** a cancelled natural-language search (`TMDbIntelligence`) no
  longer issues three fresh searches, and throws
  `NaturalLanguageSearchError.cancelled` where it previously returned those
  fallback results. Cancellation was wrapped as
  `NaturalLanguageSearchError.planningFailed`, which is eligible for the
  literal-search fallback, so the library did the very work the caller had
  cancelled.

- **Breaking:** a TMDb request failure during a natural-language search
  (`TMDbIntelligence`) no longer reports as
  `NaturalLanguageSearchError.planningFailed`, whose description claims the prompt
  could not be interpreted. A rate limit or network drop — during plan execution
  **or** during the literal-search fallback — now throws
  `NaturalLanguageSearchError.searchFailed` carrying the real `TMDbError`, so a
  caller branching on TMDb's 429 can see it. If you branch on `.planningFailed`
  to show "couldn't interpret that", add a `.searchFailed` branch. A
  `.searchFailed` is never rescued by the literal-search fallback, which would
  otherwise retry against the API that just failed.

- `lists.details(forList:)` and `lists.items(forList:)` no longer throw for a
  list containing a TV series — which is most real lists. TMDb sends a list's TV
  rows with `name`, `original_name` and `first_air_date` and **no** `title`,
  `original_title` or `release_date`, while `MediaListItem` required the
  movie-shaped keys. Both key pairs now decode into `title`, `originalTitle` and
  `releaseDate`, as `CollectionListItem` already did, so callers never branch on
  `mediaType`.

- `PersonListItem.knownFor` no longer removes the whole person from a page when
  one `known_for` entry has a `media_type` this library does not model. Only the
  entry is skipped.

- `credits.details(forCredit:)` no longer fails for a credit attached to an
  unreleased movie or an unaired TV series. TMDb reports an absent date as an
  empty string, which the day-precision date parser rejected, so the whole call
  threw `TMDbError.decode`. `CreditMovie.releaseDate` and
  `CreditTVSeries.firstAirDate` now decode an empty string as `nil`, matching
  every sibling model.

- 37 convenience methods on the public service protocols no longer share a
  signature with the requirement they forward to. A default argument value is
  not part of a signature for witness matching, so each of these *was* its
  requirement's default implementation — a type conforming to, say,
  `MovieService` without implementing `details(forMovie:language:)` compiled,
  then recursed until the stack overflowed. Each convenience now drops the
  parameter instead of defaulting it (`details(forMovie:)` forwarding to
  `details(forMovie:language:)`), so omitting a requirement is a compile error
  again.

  **Calling code is unaffected** — `details(forMovie: 550)` and
  `details(forMovie: 550, language: "en")` both still compile. The break is
  narrow and deliberate: a conformer that relied on the accidental default now
  fails to build, which is the point.

  Affected: `AccountService`, `AuthenticationService`, `ConfigurationService`,
  `FindService`, `GenreService`, `MovieService`, `PersonService`,
  `SearchService`, `TVEpisodeService`, `TVSeasonService`, `TVSeriesService`,
  `WatchProviderService`. The remaining 54 conveniences, which defaulted two or
  more parameters each, are fixed by the entry above — in this same release, and
  without any call-site change.

- Code built against `TMDbIntelligence` for **tvOS or watchOS** with Xcode 27
  compiles again. Xcode 27's tvOS SDK ships `FoundationModels` with every symbol
  marked unavailable, so `#if canImport(FoundationModels)` became true there and
  the target failed with 149 errors; watchOS broke the same way. Natural-language
  search stays available on both platforms and uses the deterministic planner,
  as it did before (#416).

- With the opt-in in-memory response cache enabled, a GET that was still in
  flight when a mutation succeeded no longer writes its pre-mutation response
  back into the cache afterwards. The mutation clears the cache, but the late
  response used to repopulate it and be served for up to the cache's TTL, which
  defeated the "any successful mutation invalidates the whole cache" rule in the
  very read-alongside-write case it exists for (#423).

- A caller-supplied identifier that could break out of its own URL path segment
  is now rejected before the request is sent, and throws
  `TMDbError.invalidURL`. A `/`, `?`, `#` or dot-segment in an id (a pasted URL,
  say) previously reached TMDb and came back as `.notFound`; in a guest session
  id it could also add query items to the request ahead of `api_key`.
  Legitimate identifiers are sent byte for byte as before (#421).

### Changed

- **Breaking:** `TVSeries.status` changes from `String?` to `TVSeriesStatus?`,
  so a series' status can be switched over rather than string-matched against
  `"Returning Series"`. `TVSeriesStatus` — previously only the discover filter's
  `withStatus` type — now models both: its raw values are the strings `/tv/{id}`
  sends, and the filter still sends the numeric `with_status` codes. It gains an
  `.unknown` case, which a status this library does not model decodes to.
  `.unknown` is **decode-only**: putting it in
  `DiscoverTVSeriesFilter.withStatus` makes `discover.tvSeries` throw
  `TMDbError.badRequest`. If you read `TVSeriesStatus.rawValue`, it is now the
  status string rather than the filter code.

- **Breaking:** `TVSeries.type` changes from `String?` to `TVSeriesType?`, the
  same change `TVSeries.status` gets. `TVSeriesType`'s raw values are now the
  strings `/tv/{id}` sends (`"Scripted"`, `"Talk Show"`…) rather than the
  numeric `with_type` codes, which the discover filter still sends. It gains an
  `.unknown` case, which a type this library does not model decodes to.
  `.unknown` is **decode-only**: putting it in `DiscoverTVSeriesFilter.withType`
  makes `discover.tvSeries` throw `TMDbError.badRequest`. If you read
  `TVSeriesType.rawValue`, it is now the type string rather than the filter
  code.

- **Breaking:** `MovieReleaseType` is removed. `DiscoverMovieFilter.releaseTypes`
  now takes `[ReleaseType]` — the type `ReleaseDate.type` already used for the
  same TMDb vocabulary. Every case name carries over except
  `.theatricalLimited`, which is `.limited`. `ReleaseType.unknown` is
  **decode-only**: putting it in the filter makes `discover.movies` throw
  `TMDbError.badRequest` rather than sending `with_release_type=7`, a code TMDb
  does not define.

- **Breaking:** `FindResults` returns list items, under renamed properties:

  | Was | Now |
  | --- | --- |
  | `movieResults: [Movie]` | `movies: [MovieListItem]` |
  | `tvResults: [TVSeries]` | `tvSeries: [TVSeriesListItem]` |
  | `personResults: [Person]` | `people: [PersonListItem]` |
  | `tvSeasonResults: [TVSeason]` | `tvSeasons: [TVSeason]` |
  | `tvEpisodeResults: [TVEpisode]` | `tvEpisodes: [TVEpisode]` |

  `/find` sends list-item-shaped rows, and the full detail types threw data
  away: a movie or series came back with `genres` always `nil` (the endpoint
  sends `genre_ids`, which `MovieListItem.genreIDs` and
  `TVSeriesListItem.genreIDs` keep), and a person lost `original_name` and the
  whole `known_for` array. Meanwhile the detail-only properties — `budget`,
  `revenue`, `imdbID`, `biography`, `birthday` and the rest — were always `nil`.
  Fetch the details by identifier when you need them. Seasons and episodes keep
  their element types; only their property names change.

- **Breaking:** `MediaListSummary.iso6391` and `iso31661`, `MediaList.iso6391`
  and `Timezone.iso31661` are renamed `languageCode` and `countryCode`, matching
  the other sixteen models that carry these codes. Their initialiser labels
  change to match. The JSON keys are unchanged.

- **Breaking:** `MediaListItemStatus.id` changes from `String` to `Int`, the type
  `MediaList.id`, `MediaListSummary.id` and every `listID` parameter of
  `ListService` already use. TMDb sends this one identifier as a JSON string; it
  is now converted on decode, so `lists.itemStatus(forMedia:inList:)` returns the
  same identifier you passed it.

- **Breaking (policy):** conforming to a TMDb **service protocol** outside the
  package's own testing libraries is no longer supported. This covers the 28
  services reached from `TMDbClient` (`MovieService`, `TVSeriesService`, …) and
  `TMDbIntelligence`'s `NaturalLanguageSearchService`. From 20.0.0 on, new
  requirements may be added to these protocols in a **minor** release, so a new
  TMDb endpoint no longer has to wait for a major.

  Nothing changes if you only *call* the services. If your own type conforms to
  one — usually a hand-rolled test double — switch to the matching
  `Mock<Name>Service` from `TMDbTesting` (or `MockNaturalLanguageSearchService`
  from `TMDbIntelligenceTesting`), or expect a minor release to break it. Each
  protocol's documentation now says so.

  `HTTPClient` and `ExternalLink` are **not** affected: they remain supported
  extension points (#427).

- **Breaking:** the minimum Swift toolchain is now **6.1** (Xcode 16.3), raised
  from 6.0. `Package.swift` declares `// swift-tools-version:6.1`, so SwiftPM
  running an older toolchain will not resolve this version — rather than
  failing, it silently falls back to the newest release still on tools-version
  6.0, so a dependency on `from: "19.0.0"` stays pinned to 19.x with no
  diagnostic. Upgrade to Xcode 16.3+, or a Swift 6.1+ toolchain on Linux, to
  take 20.0.0.

- **Breaking:** `TMDbError` gains a `.cancelled` case, and
  `NaturalLanguageSearchError` (in `TMDbIntelligence`) gains one too. This only
  affects you if you switch **exhaustively** over either — add a `.cancelled`
  branch, or a `default`.

- **Breaking:** `SearchPlan.Intent`, `SearchPlan.ListKind` and
  `NaturalLanguageSearchAvailability.Reason` (all in `TMDbIntelligence`) change
  from enums to structs with static members. These vocabularies grow as the
  planner learns new requests and as Apple and TMDb add their own, and as public
  enums each addition broke every exhaustive `switch` downstream. As structs they
  can grow in a **minor** release instead.

  Almost nothing changes at the call site: construction (`SearchPlan(intent:
  .find)`), `==`, `if case .find = plan.intent`, and a `switch` with a `default:`
  all compile unchanged, and `Hashable` is **retained** so `Set` and dictionary
  use is unaffected. What no longer compiles is an **exhaustive** `switch` — add
  a `default:`. Should you have written your own `Hashable` or
  `CustomStringConvertible` conformance for one of these, remove it: they now
  conform themselves.

  `SearchPlan.MediaType` and `SearchPlan.RelativeDate` are deliberately unchanged.
  `MediaType` is bounded by this feature's **result surface** rather than by TMDb's
  media taxonomy — `NaturalLanguageSearchResult` exposes exactly `movies`,
  `tvSeries` and `people`, so a fourth media type could not be returned without a
  larger change than adding a member. (TMDb itself models more, including
  collections and TV episodes; should the result surface ever grow, `MediaType`
  should be converted too.) `RelativeDate` carries payloads the executor computes
  year bounds from, where a catch-all member would mean nothing.

- **Breaking:** a cancelled auto-pagination scan now throws `TMDbError.cancelled`
  rather than `CancellationError`, and stops at the next element even while
  items from the current page are still buffered. Replace
  `catch is CancellationError` with `catch TMDbError.cancelled`. This applies
  however the sequence was built: errors *from* a `pageFetcher` you supplied
  keep that fetcher's own error type, but cancellation the sequence itself
  observes always throws `TMDbError.cancelled`.
- **Breaking:** `ShowType` gains an `.unknown` case, and a `media_type` this
  library does not model now decodes to it instead of throwing — matching
  `CreditType`, `Status`, `VideoType`, `ReleaseType`, `VideoSize`, `Gender` and
  `TMDbStatusCode`. This only affects you if you switch exhaustively over a
  `ShowType` — add an `.unknown` branch, or a `default`. `.unknown` is
  **decode-only**: passing it to `v4Lists.itemStatus`, `addItems`,
  `updateItems` or `removeItems` throws `TMDbError.badRequest` rather than
  sending a media type TMDb cannot interpret.

- **Breaking:** `TVSeriesDetailsResponse.lists` changes from
  `MediaPageableList` to `MediaListSummaryPageableList`. `/tv/{id}/lists`
  returns list summaries, not media rows, so every row failed to decode and was
  silently dropped — `tvSeries.details(appending: .lists)` has always returned
  an empty array. Any code reading it was reading nothing. `MovieDetailsResponse`
  and the standalone `tvSeries.lists(forTVSeries:)` already used the correct
  type.

- Decode tolerance is now one policy: an element whose `media_type` this library
  does not model is skipped from its containing array and counted, and **every
  other decode failure throws**. Previously `PageableListResult` and `V4List`
  swallowed *any* undecodable element, unbounded and unreported, so a decoder
  regression showed up as a quietly short page with no signal at all — while
  `MediaList`, `PersonCombinedCredits` and `PersonListItem.knownFor` did the
  opposite and failed wholesale on one foreign entry. Those three are now
  tolerant too. **This is behavioural, not source-breaking** — but a response
  that previously came back quietly short may now throw `TMDbError.decode`. See
  ADR-0019.

- **Breaking:** `CreditType` gains `.creator` and `.unknown` cases, and an
  unrecognised `credit_type` now decodes to `.unknown` instead of throwing.
  TMDb returns `"creator"` for a TV series creator — so
  `credits.details(forCredit:)` failed outright with `TMDbError.decode` for
  every such credit, including Steven Spielberg's on *Invasion America*. This
  only affects you if you switch exhaustively over `CreditType` — add
  `.creator` and `.unknown` branches, or a `default`. `CreditType` now matches
  the tolerance every other decoded enum in the library already has
  (`Status`, `VideoType`, `ReleaseType`, `VideoSize`, `Gender`,
  `TMDbStatusCode`).

- **Breaking:** `HTTPRequest.Method` gains a `.put` case. v4 list update is a
  PUT and there is no other way to express it. This only affects you if you
  supply your own `HTTPClient` **and** switch exhaustively over the method — add
  a `.put` branch, or a `default`.

- **Breaking:** `Network.homepage` is renamed to `homepageURL`, matching
  `Company.homepageURL`. The two models describe the same kind of thing and
  disagreed only by accident. The JSON key is unchanged, so only Swift call
  sites need updating: `network.homepage` becomes `network.homepageURL`.

- `HTTPRequest` gains `isUserSpecific`. It is `true` when a request required a
  specific user's credential — a v4 access token, a v3 `session_id`, or a guest
  session. **A custom `HTTPClient` must not cache, store or log such a
  response.** This is source-compatible: it is a new property with a defaulted
  trailing initialiser parameter, so nothing needs changing to compile — but a
  custom `HTTPClient` should be updated to honour it.

- A request that carries its own `Authorization` header now suppresses the
  client credential entirely, rather than having it overwritten. Without this a
  per-call user token never reached the wire, and a user-scoped v4 read returned
  the *application owner's* data.

- Responses requiring a user's credential are no longer written to, or served
  from, either cache — the opt-in in-memory cache or the always-on on-disk
  `URLCache`. This changes behaviour for v3 session and guest-session requests,
  which were previously stored on disk. Responses authenticated with an
  application bearer token are unaffected and remain cached.

## [19.0.0] - 2026-07-29

### Added

- `Company` and `Company.Parent` now conform to `LogoImageProviding`, so
  `logoURL(using:size:)` works on them as it already does on `Network`,
  `ProductionCompany` and `WatchProvider`. Previously blocked only by
  `logoPath` being non-optional.

- `ImageService`, exposed as `TMDbClient.images`, resolving a model's image
  path to a fully qualified URL in one call:
  `try await client.images.posterURL(for: movie.posterPath, size: .width(500))`.
  It fetches TMDb's image configuration on first use and caches it for the
  client's lifetime, so callers no longer have to fetch `APIConfiguration` and
  manage that object themselves. The configuration is fetched at most once
  however many callers ask concurrently; `preload()` warms it at launch and
  `refresh()` re-fetches it, replacing the cached value only once a fresh one
  arrives (so a failed refresh keeps the previous one). A `nil` image path
  returns `nil` without making a request. `MockImageService` and
  `ImagesConfiguration.sample` ship in `TMDbTesting`.
- `TMDbStatusCode`, an enum modelling TMDb's documented numeric `status_code`
  values (with an `.unknown(Int)` fallback for codes not yet modelled).
- `TMDbErrorContext`, carrying the HTTP status code, TMDb `TMDbStatusCode`,
  server-supplied message, redacted endpoint path, and `Retry-After` delay of a
  failed request.
- `TMDbError.invalidURL(_:)` and `TMDbError.encode(_:)` cases, giving honest
  representation to failures that previously collapsed into `.badRequest` /
  `.unknown`.

### Changed

- **Breaking:** `Company.logoPath` is now `URL?` and `Company.originCountry` is
  now `String?`, and `Company.Parent.logoPath` is now `URL?`. TMDb returns
  `null` for these fields on many production companies (roughly 1 in 6 sampled
  for `logo_path`), which previously made the **entire `Company` decode throw** —
  `details(forCompany:)` failed outright for companies such as Time Warner
  (id 128) and Paramount Pictures (id 4, whose parent company has no logo).
  Migration: unwrap before use, e.g. `company.logoPath.map { ... }` or
  `if let logoPath = company.logoPath`. Note the encoded JSON now omits
  `logo_path` / `origin_country` when they are `nil`, rather than always
  emitting them.

- **Breaking:** `TMDbError`'s `badRequest`, `unauthorised`, `forbidden`,
  `notFound`, `tooManyRequests` and `serverError` cases now carry a
  `TMDbErrorContext` instead of an optional message `String`. Migration: replace
  `catch .notFound(let message)` with `catch .notFound(let context)` and read
  `context.statusMessage`; the context also exposes the HTTP status, TMDb status
  code, endpoint, and `Retry-After`.
- **Breaking:** On-device intelligence moved into a new `TMDbIntelligence`
  library product. Natural-language search
  (`TMDbClient.naturalLanguageSearch`, `NaturalLanguageSearchService`,
  `SearchPlan`, `NaturalLanguageSearchResult`,
  `NaturalLanguageSearchAvailability`, `NaturalLanguageSearchError`,
  `SearchDegradation`) and the Foundation Models tools
  (`TMDbClient.languageModelTools`, `TMDbToolbox` and the individual
  `*Tool` accessors) are no longer part of the core `TMDb` module.

  **Migrating:** add the `TMDbIntelligence` product to your target's
  dependencies and `import TMDbIntelligence` alongside `import TMDb`. No
  other code changes are required — the API is unchanged. The mock and
  samples move correspondingly from `TMDbTesting` to a new
  `TMDbIntelligenceTesting` product.

  This keeps the core `TMDb` product exactly cross-platform: every public
  symbol it vends now functions on Linux and Windows as well as Apple
  platforms. See
  [ADR-0010](knowledge/decisions/0010-tmdb-intelligence-product.md).
- **Breaking:** Model runtimes are now Swift `Duration` values instead of
  `Int` minutes — `Movie.runtime`, `TVEpisode.runtime`,
  `TVEpisodeAirDate.runtime` (`Duration?`) and `TVSeries.episodeRunTime`
  (`[Duration]?`). The JSON wire format is unchanged (integer minutes).
- **Breaking:** `DiscoverMovieFilter` and `DiscoverTVSeriesFilter`
  `runtimeMin` / `runtimeMax`, and the fluent `runtime(in:)`, now take
  `Duration` (a `ClosedRange<Duration>`) rather than `Int` minutes.
- **Breaking:** `RuntimeFormatStyle` now formats a `Duration` rather than an
  `Int`; `.runtimeStyle(...)` composes on `Duration.formatted(_:)`.

## [18.1.0] - 2026-06-18

### Added

- `AuthenticatedSession` wrapper for `AccountService`, simplifying calls
  that operate on an authenticated user session.
- Auto-pagination for the Account, GuestSession, Keyword, and Changes
  services.
- Opt-in next-page prefetch for auto-pagination.

### Changed

- `URLSessionHTTPClientAdapter` now declares explicit `Sendable`
  conformance.
- Standardised `details(...)` parameter labels to `<entity>ID` across
  services for consistency.

### Fixed

- `Retry-After` sleep is now capped to `maxDelay`.
- `RetryHTTPClient` now retries transient transport errors.
- Search queries and degenerate `Discover` filter inputs are now
  validated.
- Query items are sorted by name to produce a canonical cache key.
- Unknown `Status` and `media_type` values now decode resiliently
  instead of failing.

## [18.0.1] - 2026-06-11

### Fixed

- Missing `genre_ids` in search list items now decode as an empty array
  instead of failing.

## [18.0.0] - 2026-06-10

### Breaking

- Service protocol methods now use typed throws (`throws(TMDbError)`)
  instead of untyped `throws`. Callers that catch a generic `Error` should
  continue to work, but `do`/`catch` blocks can now bind the concrete
  `TMDbError` directly.
- `PageableListResult.page`, `PageableListResult.totalResults`, and
  `PageableListResult.totalPages` are now non-optional `Int` (previously
  `Int?`). Code that used `?? 0` or other optional handling on these
  properties can be simplified.

### Added

- `PersonService.latest()` — returns the latest person added to TMDb,
  replacing the deprecated `latestPerson()`.
- `PersonService.changes(startDate:endDate:page:)` — returns a list of
  person IDs that have changed, replacing the deprecated
  `personChanges(startDate:endDate:page:)`.

### Changed

- Internal error mapping is centralised in a new `ErrorMappingAPIClient`
  decorator that wraps the API client and maps `TMDbAPIError` values into
  the public `TMDbError` type.
- Date parsing has been modernised to use `Date.ISO8601FormatStyle` and
  `Date.ParseStrategy` in place of `DateFormatter`.

### Fixed

- Request body `.encode` failures are no longer misreported as `.network`
  errors; they now surface as the correct encoding error.
- `RetryHTTPClient` no longer retries non-idempotent (`POST`) requests,
  avoiding duplicate writes when a request times out or fails transiently.
- `NaturalLanguageSearch` now throws the documented
  `NaturalLanguageSearchError` on failure.

### Deprecated

- `PersonService.latestPerson()` — use `PersonService.latest()` instead.
- `PersonService.personChanges(startDate:endDate:page:)` — use
  `PersonService.changes(startDate:endDate:page:)` instead.

[21.0.0]: https://github.com/adamayoung/TMDb/releases/tag/21.0.0
[20.0.0]: https://github.com/adamayoung/TMDb/releases/tag/20.0.0
[19.0.0]: https://github.com/adamayoung/TMDb/releases/tag/19.0.0
[18.1.0]: https://github.com/adamayoung/TMDb/releases/tag/18.1.0
[18.0.1]: https://github.com/adamayoung/TMDb/releases/tag/18.0.1
[18.0.0]: https://github.com/adamayoung/TMDb/releases/tag/18.0.0
