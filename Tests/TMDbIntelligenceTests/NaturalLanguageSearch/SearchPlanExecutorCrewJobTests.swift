//
//  SearchPlanExecutorCrewJobTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Which of a film-maker's films a "by person" plan returns. TMDb's discover matches
/// a crew member in any job, so "movies directed by Steven Spielberg" had *Back to the
/// Future*, which he produced (issue #609).
///
@Suite("SearchPlanExecutor crew jobs")
struct SearchPlanExecutorCrewJobTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private typealias Credit = (movie: Int, job: String, department: String)

    /// Sets the only person there is, and a discover that finds every film of theirs
    /// in the order given.
    private func stubPerson(knownFor department: String, credits: [Credit]) {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 7, name: "Ann Maker", knownFor: department)]
        dataSource.personMovieCrewCredits = [7: credits.map(credit)]
        dataSource.discoverMoviesResult = credits.map { NLSFixture.movie(id: $0.movie) }
    }

    private func credit(_ credit: Credit) -> MovieCrewCredit {
        NLSFixture.crewCredit(movie: credit.movie, job: credit.job, department: credit.department)
    }

    private func films(crewRole: String? = nil, people: [String] = ["Ann Maker"]) async throws -> [Movie.ID] {
        try await executor.execute(SearchPlan(intent: .byPerson, people: people, crewRole: crewRole))
            .movies.map(\.id)
    }

    // MARK: - A named job

    @Test("films directed by somebody are the ones they directed or co-directed")
    func directedBy() async throws {
        stubPerson(knownFor: "Directing", credits: [
            (1, "Executive Producer", "Production"), (2, "Director", "Directing"),
            (3, "Second Unit Director", "Directing"), (4, "Co-Director", "Directing"),
            (5, "Screenplay", "Writing"), (6, "Thanks", "Crew")
        ])

        #expect(try await films(crewRole: "Director") == [2, 4])
    }

    @Test("a film somebody did several jobs on counts for each of them")
    func severalJobs() async throws {
        stubPerson(knownFor: "Directing", credits: [
            (1, "Producer", "Production"), (1, "Director", "Directing"), (1, "Writer", "Writing")
        ])

        #expect(try await films(crewRole: "Director") == [1])
        #expect(try await films(crewRole: "Writer") == [1])
    }

    @Test("films written by somebody are those with any writing credit, such as their novel")
    func writtenBy() async throws {
        stubPerson(knownFor: "Writing", credits: [
            (1, "Novel", "Writing"), (2, "Producer", "Production"), (3, "Original Story", "Writing"),
            (4, "Screenplay", "Writing"), (5, "Director", "Directing")
        ])

        #expect(try await films(crewRole: "Writer") == [1, 3, 4])
    }

    /// Elton John composed for *The Muse*, and wrote songs for *The Lion King*.
    @Test("music by somebody is what they composed, then the films with their songs")
    func musicBy() async throws {
        stubPerson(knownFor: "Sound", credits: [
            (1, "Original Music Composer", "Sound"), (2, "Executive Music Producer", "Sound"),
            (3, "Music", "Sound"), (4, "Songs", "Sound"), (5, "Thanks", "Crew")
        ])

        #expect(try await films(crewRole: "Original Music Composer") == [1, 3, 4])
    }

    @Test("music by somebody who only wrote songs is the films with those")
    func songsBy() async throws {
        stubPerson(knownFor: "Sound", credits: [(1, "Producer", "Production"), (2, "Songs", "Sound")])

        #expect(try await films(crewRole: "Original Music Composer") == [2])
    }

    @Test("a job the person never had gives the rest of their work, and says so")
    func neverHadJob() async throws {
        stubPerson(knownFor: "Acting", credits: [(1, "Thanks", "Crew"), (2, "Producer", "Production")])

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Ann Maker"], crewRole: "Director")
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.relaxedConstraints])
    }

    /// Discover leaves out some credited films, such as recordings of concerts.
    @Test("when discover has none of the films in that job, the rest of their work stands in")
    func jobOnlyOnUndiscoverableFilm() async throws {
        stubPerson(knownFor: "Acting", credits: [(1, "Director", "Directing"), (2, "Producer", "Production")])
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 2)]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Ann Maker"], crewRole: "Director")
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.relaxedConstraints])
    }

    // MARK: - No job

    @Test("a film-maker's films are led by those in the department they are known for")
    func knownDepartmentFirst() async throws {
        stubPerson(knownFor: "Writing", credits: [
            (1, "Producer", "Production"), (2, "Screenplay", "Writing"), (3, "Director", "Directing"),
            (4, "Novel", "Writing")
        ])

        #expect(try await films() == [2, 4, 1, 3])
    }

    @Test("a director's films are led by those they directed, not second unit work")
    func directorsFilmsFirst() async throws {
        stubPerson(knownFor: "Directing", credits: [
            (1, "Second Unit Director", "Directing"), (2, "Director", "Directing")
        ])

        #expect(try await films() == [2, 1])
    }

    @Test("being thanked is not work", arguments: ["Thanks", "In Memory Of"])
    func thanksIsNotWork(_ job: String) async throws {
        stubPerson(knownFor: "Directing", credits: [(1, job, "Crew"), (2, "Director", "Directing")])

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Ann Maker"]))

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations.isEmpty)
    }

    @Test("an actor's films need no crew credits")
    func actor() async throws {
        dataSource.searchPeopleResult = [NLSFixture.person(id: 7, name: "Ann Maker", knownFor: "Acting")]
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        #expect(try await films() == [1])
        #expect(dataSource.personMovieCrewCreditsIDs.isEmpty)
    }

    // MARK: - "films by"

    /// Stephen King directed one film. "Movies by Stephen King" are the ones he wrote.
    @Test("films by somebody are what they are known for making", arguments: [
        ("Writing", [2]), ("Directing", [1]), ("Acting", [1])
    ])
    func filmsBy(knownFor department: String, expected: [Int]) async throws {
        stubPerson(knownFor: department, credits: [
            (1, "Director", "Directing"), (2, "Novel", "Writing"), (3, "Producer", "Production")
        ])
        var plan = SearchPlan(intent: .byPerson, people: ["Ann Maker"], crewRole: "Director")
        plan.isCrewRoleImplied = true

        #expect(try await executor.execute(plan).movies.map(\.id) == expected)
    }

    // MARK: - Two film-makers

    /// TMDb credits only Joel Coen as the director of *Fargo*, and Ethan as its writer.
    @Test("of two film-makers one needs the job, and both must have worked on the film")
    func twoFilmMakers() async throws {
        dataSource.searchPeopleHandler = {
            [NLSFixture.person(id: $0 == "Joel" ? 1 : 2, name: $0, knownFor: "Directing")]
        }
        dataSource.personMovieCrewCredits = [
            1: [(10, "Director", "Directing"), (11, "Producer", "Production"), (12, "Director", "Directing")]
                .map(credit),
            2: [(10, "Writer", "Writing"), (11, "Producer", "Production"), (12, "Thanks", "Crew")].map(credit)
        ]
        dataSource.discoverMoviesResult = [10, 11, 12].map { NLSFixture.movie(id: $0) }

        #expect(try await films(crewRole: "Director", people: ["Joel", "Ethan"]) == [10])
    }

    // MARK: - Pages

    /// 45 films, the most popular 20 of which the person only produced.
    private func stubPages(directed: ClosedRange<Int>) {
        stubPerson(knownFor: "Directing", credits: (1 ... 45).map {
            directed.contains($0) ? ($0, "Director", "Directing") : ($0, "Producer", "Production")
        })
        dataSource.discoverMoviesPages = [
            1: (1 ... 20).map { NLSFixture.movie(id: $0) },
            2: (21 ... 40).map { NLSFixture.movie(id: $0) },
            3: (41 ... 45).map { NLSFixture.movie(id: $0) }
        ]
    }

    @Test("films past the first page are found")
    func laterPages() async throws {
        stubPages(directed: 39 ... 42)

        #expect(try await films(crewRole: "Director") == [39, 40, 41, 42])
        #expect(dataSource.discoverMoviesPageNumbers == [1, 2, 3])
    }

    @Test("no page is read once every film asked for is found")
    func stopsWhenAllFound() async throws {
        stubPages(directed: 21 ... 23)

        #expect(try await films(crewRole: "Director") == [21, 22, 23])
        #expect(dataSource.discoverMoviesPageNumbers == [1, 2])
    }

    /// Popularity moves between two requests, and a film moves with it.
    @Test("a film on two pages counts once")
    func repeatedFilm() async throws {
        stubPages(directed: 20 ... 21)
        dataSource.discoverMoviesPages?[2] = (20 ... 39).map { $0 == 21 ? 40 : $0 }.map { NLSFixture.movie(id: $0) }
        dataSource.discoverMoviesPages?[3] = [21, 41].map { NLSFixture.movie(id: $0) }

        #expect(try await films(crewRole: "Director") == [20, 21])
    }

    @Test("no page is read once the result is full")
    func stopsWhenFull() async throws {
        stubPages(directed: 1 ... 45)

        #expect(try await films(crewRole: "Director") == Array(1 ... 20))
        #expect(dataSource.discoverMoviesPageNumbers == [1])
    }

    @Test("other work fills the result, but is not worth a page once it is full")
    func otherWorkFills() async throws {
        stubPages(directed: 20 ... 21)

        #expect(try await films() == [20, 21] + Array(1 ... 18))
        #expect(dataSource.discoverMoviesPageNumbers == [1, 2])
    }

    // MARK: - Filters

    @Test("the plan's other filters still apply")
    func filters() async throws {
        stubPerson(knownFor: "Directing", credits: [(1, "Director", "Directing")])
        dataSource.movieRuntimes = [1: .seconds(100 * 60)]

        _ = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Ann Maker"], crewRole: "Director", date: .decade(2000),
            runtimeMaxMinutes: 120, minRating: 7
        ))

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.withCrew == [7])
        #expect(filter.primaryReleaseYear == .between(start: 2000, end: 2009))
        #expect(filter.runtimeMax == .seconds(120 * 60))
        #expect(filter.voteAverageMin == 7)
    }

    /// Each runtime is a request of its own.
    @Test("runtimes are read only for the films that can be in the result")
    func runtimes() async throws {
        stubPages(directed: 20 ... 23)
        dataSource.movieRuntimes = [
            1: .seconds(90 * 60), 19: .seconds(90 * 60), 20: .seconds(90 * 60), 21: .seconds(150 * 60)
        ]

        let directed = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Ann Maker"], crewRole: "Director", runtimeMaxMinutes: 100
        ))
        #expect(directed.movies.map(\.id) == [20])
        #expect(dataSource.movieRuntimeIDs.sorted() == [20, 21, 22, 23])

        let all = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Ann Maker"], runtimeMaxMinutes: 100
        ))
        #expect(all.movies.map(\.id) == [20, 1])
        #expect(dataSource.movieRuntimeIDs.count == 4 + 20)
    }

    @Test("when they directed nothing in those years, the years give way and not the job")
    func datesGiveWayBeforeJob() async throws {
        stubPerson(knownFor: "Directing", credits: [(1, "Producer", "Production"), (2, "Director", "Directing")])
        dataSource.discoverMoviesHandler = {
            $0
                .primaryReleaseYear == nil ? [NLSFixture.movie(id: 1), NLSFixture.movie(id: 2)] :
                [NLSFixture.movie(id: 1)]
        }

        let result = try await executor.execute(SearchPlan(
            intent: .byPerson, people: ["Ann Maker"], crewRole: "Director", date: .decade(1960)
        ))

        #expect(result.movies.map(\.id) == [2])
        #expect(result.degradations == [.relaxedConstraints])
    }

}
