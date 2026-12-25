//
//  SearchPlanExecutorStudioTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "Marvel movies" asks for a studio's films, though TMDb has a person for the
/// name as well.
///
@Suite("SearchPlanExecutor studios")
struct SearchPlanExecutorStudioTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private func stub(person name: String, popularity: Double) {
        dataSource.searchPeopleResult = [
            NLSFixture.person(id: 7, name: name, knownFor: "Acting", popularity: popularity)
        ]
    }

    /// A studio whose films have these many votes.
    private func stub(companies: [(Int, String)], votes: [Int]) {
        dataSource.searchCompaniesResult = companies.map { NLSFixture.company(id: $0.0, name: $0.1) }
        dataSource.discoverMoviesHandler = { filter in
            filter.companies == nil ? [NLSFixture.movie(id: 1)] : votes.enumerated().map {
                NLSFixture.movie(id: 100 + $0.offset, title: "Film", votes: $0.element)
            }
        }
        dataSource.discoverTVSeriesResult = votes.enumerated().map {
            NLSFixture.tvSeries(id: 200 + $0.offset, votes: $0.element)
        }
    }

    private static let marvelVotes = [40851, 33773, 29846, 25622, 23862, 0]

    @Test("a studio is asked for as every company of its name")
    func studioWins() async throws {
        stub(person: "Elizabeth Marvel", popularity: 5.2)
        stub(
            companies: [(420, "Marvel Studios"), (7505, "Marvel Entertainment"), (13359, "Marten Pictures")],
            votes: Self.marvelVotes
        )

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Marvel"]))

        #expect(result.movies.count == 6)
        #expect(result.degradations.isEmpty)
        #expect(dataSource.lastMovieFilter?.companies == [420, 7505])
        #expect(dataSource.lastMovieFilter?.companiesJoin == .or)
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("the name can be anywhere in the company's, and is searched for with \"Pictures\" as well")
    func nameInside() async throws {
        stub(person: "Walt Disney", popularity: 1.9)
        stub(companies: [(2, "Walt Disney Pictures")], votes: [28000, 24000, 21000, 19000, 16000])

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Disney"]))

        #expect(dataSource.lastMovieFilter?.companies == [2])
        #expect(Set(dataSource.searchCompaniesQueries) == ["Disney", "Disney Pictures"])
    }

    @Test("a hyphen in the company's name can be left out")
    func hyphen() async throws {
        stub(companies: [(1353, "Hanna-Barbera Productions")], votes: [900, 800, 700, 600, 500])

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Hanna Barbera"]))

        #expect(dataSource.lastMovieFilter?.companies == [1353])
    }

    @Test("a studio is judged by its best known films, not by those popular now")
    func judgedByVotes() async throws {
        stub(companies: [(3, "Pixar")], votes: Self.marvelVotes)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Pixar"]))

        #expect(dataSource.discoverMoviesSorts == [.voteCount(descending: true), nil])
    }

    @Test("the plan's own company is asked for, rather than a studio in its place")
    func otherCompany() async throws {
        stub(person: "Elizabeth Marvel", popularity: 5.2)
        stub(companies: [(420, "Marvel Studios")], votes: Self.marvelVotes)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Marvel"], companies: ["Sony"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
        #expect(dataSource.lastMovieFilter?.companies == [420])
    }

    @Test("a studio the plan names twice is asked for once")
    func sameCompany() async throws {
        stub(person: "Elizabeth Marvel", popularity: 5.2)
        stub(companies: [(420, "Marvel Studios")], votes: Self.marvelVotes)

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Marvel"], companies: ["Marvel"])
        )

        #expect(result.movies.count == 6)
        #expect(dataSource.lastMovieFilter?.withCast == nil)
    }

    @Test("a film-maker's own little company does not stand for them")
    func filmMakerWins() async throws {
        stub(person: "Alfred Hitchcock", popularity: 3.5)
        stub(companies: [(9, "Alfred J. Hitchcock Productions")], votes: [7597, 6300, 4100, 2100, 960])

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Hitchcock"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("one well-known film does not make a studio")
    func oneHit() async throws {
        stub(person: "Cameron Diaz", popularity: 5.9)
        stub(companies: [(9, "Cameron Mackintosh")], votes: [30000])

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Cameron"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("a well-known title beats a studio of its name")
    func titleWins() async throws {
        stub(person: "Aggy Dune", popularity: 0.2)
        stub(companies: [(9, "Dune Entertainment")], votes: Self.marvelVotes)
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 50, title: "Dune", votes: 16453)]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Dune"]))

        #expect(result.movies.map(\.id) == [50])
    }

    @Test("no studio is looked up when the person is famous enough")
    func famousPerson() async throws {
        stub(person: "Tom Hanks", popularity: 10.8)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks"]))

        #expect(dataSource.searchCompaniesQueries.isEmpty)
        #expect(dataSource.discoverMoviesCallCount == 1)
    }

    @Test("a date applies to a studio's films")
    func dated() async throws {
        stub(companies: [(3, "Pixar")], votes: Self.marvelVotes)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Pixar"], date: .decade(1990)))

        #expect(dataSource.lastMovieFilter?.companies == [3])
        #expect(dataSource.lastMovieFilter?.primaryReleaseYear == .between(start: 1990, end: 1999))
    }

    @Test("a studio is kept when its filters match nothing")
    func relaxed() async throws {
        stub(companies: [(3, "Pixar")], votes: Self.marvelVotes)
        dataSource.discoverMoviesHandler = { filter in
            filter.primaryReleaseYear != nil ? [] : Self.marvelVotes.enumerated().map {
                NLSFixture.movie(id: 100 + $0.offset, title: "Film", votes: $0.element)
            }
        }

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Pixar"], date: .decade(1950))
        )

        #expect(dataSource.lastMovieFilter?.companies == [3])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

    @Test("a studio's series")
    func series() async throws {
        stub(companies: [(3268, "HBO")], votes: [25000, 13000, 9000, 8000, 7400])

        let result = try await executor.execute(SearchPlan(intent: .byPerson, mediaType: .tv, people: ["HBO"]))

        #expect(result.tvSeries.count == 5)
        #expect(dataSource.lastTVFilter?.companies == [3268])
        #expect(dataSource.lastTVFilter?.companiesJoin == .or)
    }

}
