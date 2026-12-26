//
//  SearchPlanExecutorCreditedPeopleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Films with one person in them and another in a job: "movies with Tom Hanks directed
/// by Steven Spielberg" (issue #634).
///
@Suite("SearchPlanExecutor people with jobs")
struct SearchPlanExecutorCreditedPeopleTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    /// Ann Actor is 1, and Dee Rector 2. Of the films of both, Dee directed 10 and 11,
    /// wrote 11 and 12, and produced 13.
    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
        dataSource.searchPeopleHandler = { name in
            Self.people.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        }
        dataSource.personMovieCrewCredits = [2: [
            Self.credit(10, "Director", "Directing"), Self.credit(11, "Director", "Directing"),
            Self.credit(11, "Writer", "Writing"), Self.credit(12, "Screenplay", "Writing"),
            Self.credit(13, "Producer", "Production")
        ]]
        dataSource.discoverMoviesResult = [13, 12, 11, 10].map { NLSFixture.movie(id: $0) }
    }

    private static let people = [
        NLSFixture.person(id: 1, name: "Ann Actor", knownFor: "Acting", popularity: 9),
        NLSFixture.person(id: 2, name: "Dee Rector", knownFor: "Directing", popularity: 9),
        NLSFixture.person(id: 3, name: "Cam Poser", knownFor: "Sound", popularity: 9),
        NLSFixture.person(id: 4, name: "dinosaurs", knownFor: "Acting", popularity: 0.1)
    ]

    private static func credit(_ movie: Int, _ job: String, _ department: String) -> MovieCrewCredit {
        NLSFixture.crewCredit(movie: movie, job: job, department: department)
    }

    private func search(
        people: [String] = [],
        crew: [SearchPlan.CrewCredit],
        date: SearchPlan.RelativeDate? = nil
    ) async throws -> NaturalLanguageSearchResult {
        try await executor.execute(SearchPlan(intent: .byPerson, people: people, crew: crew, date: date))
    }

    // MARK: - Both people

    @Test("films have the actor in the cast and the other person in the job", arguments: [
        ("Director", [11, 10]), ("Writer", [12, 11])
    ])
    func castAndCrew(role: String, films: [Int]) async throws {
        let result = try await search(people: ["Ann Actor"], crew: [.init(name: "Dee Rector", role: role)])

        #expect(result.movies.map(\.id) == films)
        #expect(result.degradations.isEmpty)
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.withCast == [1])
        #expect(filter.withCrew == [2])
        #expect(filter.people == nil)
    }

    /// John Huston, a director, acts in *Chinatown*, which Roman Polanski directed.
    @Test("a film-maker beside a director counts in the cast and the crew")
    func filmMakerBesideDirector() async throws {
        dataSource.personMovieCrewCredits[3] = [Self.credit(10, "Original Music Composer", "Sound")]
        dataSource.personMovieCast = [3: [11]]

        let result = try await search(people: ["Cam Poser"], crew: [.init(name: "Dee Rector", role: "Director")])

        #expect(result.movies.map(\.id) == [11, 10])
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.people == [3])
        #expect(filter.withCast == nil)
        #expect(filter.withCrew == [2])
    }

    /// *Avengers: Age of Ultron* thanks Hayao Miyazaki, and discover matches that.
    @Test("a film that only thanks a film-maker is not theirs")
    func thanksIsNotWork() async throws {
        dataSource.personMovieCrewCredits[3] = [
            Self.credit(10, "Thanks", "Crew"), Self.credit(11, "Original Music Composer", "Sound")
        ]

        let result = try await search(people: ["Cam Poser"], crew: [.init(name: "Dee Rector", role: "Director")])

        #expect(result.movies.map(\.id) == [11])
        #expect(result.degradations.isEmpty)
    }

    @Test("somebody named twice is in the cast of the films they made")
    func samePerson() async throws {
        _ = try await search(people: ["Dee Rector"], crew: [.init(name: "Dee Rector", role: "Director")])

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.withCast == [2])
        #expect(filter.withCrew == [2])
        #expect(filter.people == nil)
    }

    @Test("two people with different jobs must each have done theirs")
    func twoJobs() async throws {
        dataSource.personMovieCrewCredits[3] = [
            Self.credit(10, "Thanks", "Crew"), Self.credit(11, "Original Music Composer", "Sound"),
            Self.credit(12, "Original Music Composer", "Sound"), Self.credit(13, "Original Music Composer", "Sound")
        ]

        let result = try await search(crew: [
            .init(name: "Dee Rector", role: "Director"), .init(name: "Cam Poser", role: "Original Music Composer")
        ])

        #expect(result.movies.map(\.id) == [11])
        #expect(result.degradations.isEmpty)
        #expect(dataSource.lastMovieFilter?.withCrew == [2, 3])
    }

    /// TMDb credits only Joel Coen as the director of *Fargo*, and Ethan as its writer.
    @Test("of two people named for one job, one needs it", arguments: [
        [SearchPlan.CrewCredit(name: "Dee Rector and Cam Poser", role: "Director")],
        [.init(name: "Dee Rector", role: "Director"), .init(name: "Cam Poser", role: "Director")]
    ])
    func sameJob(crew: [SearchPlan.CrewCredit]) async throws {
        dataSource.personMovieCrewCredits[3] = [Self.credit(10, "Writer", "Writing")]

        let result = try await search(people: ["Ann Actor"], crew: crew)

        #expect(result.movies.map(\.id) == [10])
    }

    @Test("a film-maker known for another job has their own films when \"by\" only suggests directing")
    func impliedRole() async throws {
        dataSource.personMovieCrewCredits[3] = [
            Self.credit(12, "Director", "Directing"), Self.credit(13, "Original Music Composer", "Sound")
        ]
        var credit = SearchPlan.CrewCredit(name: "Cam Poser", role: "Director")
        credit.isRoleImplied = true

        #expect(try await search(people: ["Ann Actor"], crew: [credit]).movies.map(\.id) == [13])
    }

    // MARK: - What gives way

    @Test("the years give way before the job")
    func datesGiveWayBeforeJob() async throws {
        dataSource.discoverMoviesHandler = { filter in
            (filter.primaryReleaseYear == nil ? [13, 10] : [13]).map { NLSFixture.movie(id: $0) }
        }

        let result = try await search(
            people: ["Ann Actor"], crew: [.init(name: "Dee Rector", role: "Director")], date: .decade(1960)
        )

        #expect(result.movies.map(\.id) == [10])
        #expect(result.degradations == [.relaxedConstraints])
        #expect(dataSource.movieFilters.allSatisfy { $0.withCast == [1] && $0.withCrew == [2] })
    }

    @Test("a job the person never had gives their other films with the actor")
    func neverHadJob() async throws {
        dataSource.personMovieCrewCredits[2] = [Self.credit(13, "Producer", "Production")]

        let result = try await search(people: ["Ann Actor"], crew: [.init(name: "Dee Rector", role: "Director")])

        #expect(result.movies.map(\.id) == [13])
        #expect(result.degradations == [.relaxedConstraints])
    }

    // MARK: - Names nobody has

    @Test("when nobody has the actor's name, the films the other directed are returned")
    func unresolvedActor() async throws {
        let result = try await search(people: ["Zzz Qqq"], crew: [.init(name: "Dee Rector", role: "Director")])

        #expect(result.movies.map(\.id) == [11, 10])
        #expect(result.degradations == [.unresolvedPerson("Zzz Qqq")])
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("when nobody has the director's name, the actor's films are returned")
    func unresolvedDirector() async throws {
        let result = try await search(people: ["Ann Actor"], crew: [.init(name: "Zzz Qqq", role: "Director")])

        #expect(result.movies.map(\.id) == [13, 12, 11, 10])
        #expect(result.degradations == [.unresolvedPerson("Zzz Qqq")])
        #expect(dataSource.lastMovieFilter?.withCast == [1])
        #expect(dataSource.lastMovieFilter?.withCrew == nil)
    }

    @Test("when the director's name is nobody's, a film-maker's own credits decide again")
    func unresolvedDirectorBesideFilmMaker() async throws {
        dataSource.personMovieCrewCredits[3] = [Self.credit(12, "Original Music Composer", "Sound")]

        let result = try await search(people: ["Cam Poser"], crew: [.init(name: "Zzz Qqq", role: "Director")])

        #expect(result.movies.map(\.id) == [12])
        #expect(dataSource.lastMovieFilter?.withCrew == [3])
        #expect(dataSource.lastMovieFilter?.people == nil)
    }

    /// TMDb has a person for nearly any word: "movies with dinosaurs directed by Steven
    /// Spielberg".
    @Test("beside somebody else, a word that finds an obscure person is not a name", arguments: [
        [SearchPlan.CrewCredit(name: "Dee Rector", role: "Director")]
    ])
    func obscureName(crew: [SearchPlan.CrewCredit]) async throws {
        let result = try await search(people: ["dinosaurs"], crew: crew)

        #expect(result.movies.map(\.id) == [11, 10])
        #expect(result.degradations == [.unresolvedPerson("dinosaurs")])
    }

    @Test("a word after \"by\" that finds an obscure person is not a name")
    func obscureNameAfterBy() async throws {
        var credit = SearchPlan.CrewCredit(name: "dinosaurs", role: "Director")
        credit.isRoleImplied = true

        let result = try await search(people: ["Ann Actor"], crew: [credit])

        #expect(result.movies.map(\.id) == [13, 12, 11, 10])
        #expect(result.degradations == [.unresolvedPerson("dinosaurs")])
    }

    // MARK: - Studios

    /// "animated movies by DreamWorks with Eddie Murphy"
    @Test("a studio after \"by\" narrows the films of the people")
    func studio() async throws {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 77, name: "Pixar")]
        dataSource.discoverMoviesResult = (1 ... 20).map { NLSFixture.movie(id: $0, votes: 5000) }
        var credit = SearchPlan.CrewCredit(name: "Pixar", role: "Director")
        credit.isRoleImplied = true

        let result = try await search(people: ["Ann Actor"], crew: [credit])

        #expect(!result.movies.isEmpty)
        #expect(result.degradations.isEmpty)
        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [77])
        #expect(filter.withCast == [1])
        #expect(filter.withCrew == nil)
    }

    @Test("when nobody has either name, the popular list stands in")
    func nobody() async throws {
        dataSource.searchMoviesResult = []

        let result = try await search(people: ["Zzz Qqq"], crew: [.init(name: "Www Vvv", role: "Director")])

        #expect(result.degradations == [
            .unresolvedPerson("Zzz Qqq"), .unresolvedPerson("Www Vvv"), .underspecified
        ])
    }

    @Test("a plan the model tagged as another intent keeps its crew")
    func otherIntent() async throws {
        let result = try await executor.execute(SearchPlan(
            intent: .find, people: ["Ann Actor"], crew: [.init(name: "Dee Rector", role: "Director")]
        ))

        #expect(result.movies.map(\.id) == [11, 10])
    }

}
