//
//  SearchPlanExecutorCollectionTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "James Bond movies" asks for a series of films that do not have the name in their
/// titles. TMDb has the series as a collection.
///
/// Popularity and vote counts are the live ones of 2026-12-26.
///
@Suite("SearchPlanExecutor collections")
struct SearchPlanExecutorCollectionTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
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

    private func stub(collection name: String, originalName: String? = nil, votes: Int) {
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 5, name: name, originalName: originalName)]
        dataSource.collectionMovies = [5: [NLSFixture.movie(id: 50, title: "Film", votes: votes)]]
    }

    // MARK: - Which reading wins

    @Test("a series of films beats a person nobody means", arguments: [
        ("James Bond", "James Bond", 0.07, "James Bond Collection", 16756),
        ("Narnia", "Soren Narnia", 0.18, "The Chronicles of Narnia Collection", 12059),
        ("Bond", "Ward Bond", 2.4, "James Bond Collection", 16756),
        ("Dollars", "Ify Dollars", 0.4, "The Dollars Trilogy", 10295),
        ("Hercule Poirot", "Hercule", 0.1, "Hercule Poirot (Peter Ustinov) Collection", 984)
    ])
    func collectionWins(
        _ name: String, person: String, popularity: Double, collection: String, votes: Int
    ) async throws {
        stub(person: person, popularity: popularity)
        stub(collection: collection, votes: votes)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(result.movies.map(\.id) == [50])
        #expect(result.degradations.isEmpty)
        #expect(dataSource.searchCollectionsQueries == [name])
        #expect(dataSource.discoverMoviesCallCount == 0)
    }

    @Test("a well-known person beats a series that shares the name", arguments: [
        ("Ryan", "Ryan Gosling", 7.0, "The Jack Ryan Collection", 3907),
        ("King", "Joey King", 7.2, "The Scorpion King Collection", 3553),
        ("Stone", "Emma Stone", 8.0, "Romancing the Stone Collection", 2213)
    ])
    func personWins(
        _ name: String, person: String, popularity: Double, collection: String, votes: Int
    ) async throws {
        stub(person: person, popularity: popularity)
        stub(collection: collection, votes: votes)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    @Test("a series the name is only the start or middle of does not count", arguments: [
        "Jesse James and Bond of Justice Collection", "James Bond Jr. Collection"
    ])
    func unrelatedCollection(_ collection: String) async throws {
        stub(person: "James Bond", popularity: 0.07)
        stub(collection: collection, votes: 16756)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["James Bond"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
        #expect(dataSource.collectionIDs.isEmpty)
    }

    @Test("a series adds the films whose titles do not start with the name")
    func collectionBeatsTitle() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 60, title: "Indiana Jones and the Last Crusade", votes: 11689)
        ]
        stub(collection: "Indiana Jones Collection", votes: 14408)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Indiana Jones"]))

        #expect(result.movies.map(\.id) == [50, 60])
    }

    @Test("a film of the name that is not in the series is added once, and one that only mentions it is not")
    func filmOutsideCollection() async throws {
        dataSource.searchMoviesResult = [
            NLSFixture.movie(id: 60, title: "Jack Ryan: Shadow Recruit", votes: 3270),
            NLSFixture.movie(id: 50, title: "Jack Ryan: Patriot Games", votes: 3907),
            NLSFixture.movie(id: 61, title: "The Making of Jack Ryan")
        ]
        stub(collection: "The Jack Ryan Collection", votes: 3907)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Jack Ryan"]))

        #expect(result.movies.map(\.id) == [50, 60])
    }

    @Test("the series is added when the best known film has the name itself")
    func seriesOfTitle() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 60, title: "Paddington", votes: 4521)]
        stub(collection: "Paddington Collection", votes: 4521)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Paddington"]))

        #expect(result.movies.map(\.id) == [50, 60])
    }

    @Test("a studio beats a series that ends with its name")
    func studioWins() async throws {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 420, name: "Marvel Studios")]
        dataSource.discoverMoviesResult = [40851, 33773, 29846, 25622, 23862].enumerated().map {
            NLSFixture.movie(id: 100 + $0.offset, votes: $0.element)
        }
        stub(collection: "Captain Marvel Collection", votes: 17556)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Marvel"]))

        #expect(dataSource.lastMovieFilter?.companies == [420])
    }

    // MARK: - Finding the series

    @Test("a series is known by its original name too")
    func localisedName() async throws {
        stub(collection: "Die Chroniken von Narnia Filmreihe", originalName: "The Chronicles of Narnia", votes: 12059)

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Narnia"]))

        #expect(result.movies.map(\.id) == [50])
    }

    @Test("a series of exactly the name is preferred to an earlier one that ends with it")
    func wholeNameFirst() async throws {
        dataSource.searchCollectionsResult = [
            NLSFixture.collection(id: 4, name: "Zapped Zorro Collection"),
            NLSFixture.collection(id: 5, name: "Zorro Collection")
        ]
        dataSource.collectionMovies = [5: [NLSFixture.movie(id: 50, votes: 4575)]]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Zorro"]))

        #expect(result.movies.map(\.id) == [50])
        #expect(dataSource.collectionIDs == [5])
    }

    @Test("every series of exactly the name is used, the best known film first")
    func severalCollections() async throws {
        dataSource.searchCollectionsResult = [
            NLSFixture.collection(id: 4, name: "Hercule Poirot (Peter Ustinov) Collection"),
            NLSFixture.collection(id: 5, name: "Hercule Poirot (Kenneth Branagh) Collection")
        ]
        dataSource.collectionMovies = [
            4: [NLSFixture.movie(id: 40, votes: 984)],
            5: [NLSFixture.movie(id: 50, votes: 10957), NLSFixture.movie(id: 51, votes: 300)]
        ]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Hercule Poirot"]))

        #expect(result.movies.map(\.id) == [50, 40, 51])
    }

    @Test("a name that is already well known is not looked up as a series")
    func decisiveName() async throws {
        stub(person: "Tom Hanks", popularity: 10.8)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Tom Hanks"]))

        #expect(dataSource.searchCollectionsQueries.isEmpty)
    }

    @Test("TV is not looked up as a series of films")
    func television() async throws {
        stub(person: "James Bond", popularity: 0.07)
        stub(collection: "James Bond Collection", votes: 16756)

        _ = try await executor.execute(SearchPlan(intent: .byPerson, mediaType: .tv, people: ["James Bond"]))

        #expect(dataSource.searchCollectionsQueries.isEmpty)
        #expect(dataSource.personTVCreditsIDs == [7])
    }

    @Test("a series nobody has voted on does not count", arguments: [[], [NLSFixture.movie(id: 50)]])
    func noVotes(_ films: [MovieListItem]) async throws {
        stub(person: "James Bond", popularity: 0.07)
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 5, name: "James Bond Collection")]
        dataSource.collectionMovies = [5: films]

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["James Bond"]))

        #expect(dataSource.lastMovieFilter?.withCast == [7])
    }

    // MARK: - Its films

    @Test("the best known films come first, without adult ones")
    func filmOrder() async throws {
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 5, name: "James Bond Collection")]
        dataSource.collectionMovies = [5: [
            NLSFixture.movie(id: 1, title: "Dr. No", votes: 4342),
            NLSFixture.movie(id: 2, title: "Untitled James Bond Film"),
            NLSFixture.movie(id: 3, title: "Skyfall", votes: 16756),
            NLSFixture.movie(id: 4, title: "Parody", votes: 20000, isAdultOnly: true)
        ]]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["James Bond"]))

        #expect(result.movies.map(\.id) == [3, 1, 2])
    }

    @Test("a date picks among the films")
    func dateFilter() async throws {
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 5, name: "James Bond Collection")]
        dataSource.collectionMovies = [5: [
            NLSFixture.movie(id: 1, title: "Skyfall", year: 2012, votes: 16756),
            NLSFixture.movie(id: 2, title: "GoldenEye", year: 1995, votes: 4654)
        ]]

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["James Bond"], date: .decade(1990))
        )

        #expect(result.movies.map(\.id) == [2])
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    @Test("a list word beside the name still finds the series")
    func listWord() async throws {
        stub(person: "James Bond", popularity: 0.07)
        stub(collection: "James Bond Collection", votes: 16756)

        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["James Bond"], list: .popular)
        )

        #expect(result.movies.map(\.id) == [50])
    }

}
