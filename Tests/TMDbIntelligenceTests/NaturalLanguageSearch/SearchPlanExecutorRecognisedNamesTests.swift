//
//  SearchPlanExecutorRecognisedNamesTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// When the executor turns to name recognition: only once TMDb has nobody of the
/// name in the plan, because recognition also cuts names that were right.
///
@Suite("SearchPlanExecutor recognised names")
struct SearchPlanExecutorRecognisedNamesTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let extractor: MockPersonNameExtractor
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.searchPeopleHandler = { Self.people[$0] ?? [] }
        let extractor = MockPersonNameExtractor()
        self.dataSource = dataSource
        self.extractor = extractor
        self.executor = SearchPlanExecutor(dataSource: dataSource, personExtractor: extractor)
    }

    private static let people = [
        "Sean Connery": [NLSFixture.person(id: 738, name: "Sean Connery", knownFor: "Acting")],
        "Brad Pitt": [NLSFixture.person(id: 287, name: "Brad Pitt", knownFor: "Acting")],
        "Edward Norton": [NLSFixture.person(id: 819, name: "Edward Norton", knownFor: "Acting")],
        "Michael B. Jordan": [NLSFixture.person(id: 135_651, name: "Michael B. Jordan", knownFor: "Acting")],
        "Michael": [NLSFixture.person(id: 3895, name: "Michael Caine", knownFor: "Acting")],
        "John": [NLSFixture.person(id: 89609, name: "Al St. John", knownFor: "Acting")],
        "Dwayne": [NLSFixture.person(id: 18918, name: "Dwayne Johnson", knownFor: "Acting")],
        "Johnson": [NLSFixture.person(id: 18918, name: "Dwayne Johnson", knownFor: "Acting")]
    ]

    private func execute(_ name: String) async throws -> NaturalLanguageSearchResult {
        try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))
    }

    @Test("a name nobody has gives way to the one recognised in it")
    func recognisedNameIsUsed() async throws {
        extractor.result = ["Sean Connery"]

        let result = try await execute("Sean Connery Bond")

        #expect(extractor.calls == ["Sean Connery Bond"])
        #expect(dataSource.lastMovieFilter?.withCast == [738])
        #expect(result.degradations.isEmpty)
    }

    @Test("two recognised names replace a pair of which only one was found")
    func recognisedPairIsUsed() async throws {
        extractor.result = ["Brad Pitt", "Edward Norton"]

        let result = try await execute("both Brad Pitt and Edward Norton")

        #expect(dataSource.lastMovieFilter?.withCast == [287, 819])
        #expect(result.degradations.isEmpty)
    }

    @Test("words that ask for the films are dropped before a name is recognised")
    func requestWordsAreDroppedFirst() async throws {
        extractor.result = ["Sean Connery"]

        _ = try await execute("Best Sean Connery Bond")

        #expect(extractor.calls == ["Sean Connery Bond"])
        #expect(dataSource.lastMovieFilter?.withCast == [738])
    }

    @Test("a name TMDb knows is not looked at again")
    func knownNameStands() async throws {
        extractor.result = ["Michael"]

        _ = try await execute("Michael B. Jordan")

        #expect(dataSource.lastMovieFilter?.withCast == [135_651])
        #expect(extractor.calls.isEmpty)
    }

    @Test("two names TMDb knows are not looked at again")
    func knownPairStands() async throws {
        extractor.result = ["Brad Pitt"]

        _ = try await execute("Brad Pitt & Edward Norton")

        #expect(dataSource.lastMovieFilter?.withCast == [287, 819])
        #expect(extractor.calls.isEmpty)
    }

    @Test("a title is not cut down to a name in it")
    func titleStands() async throws {
        extractor.result = ["John"]
        dataSource.searchMoviesHandler = { query in
            query == "John Wick" ? [NLSFixture.movie(id: 245_891, title: "John Wick")] : []
        }

        let result = try await execute("John Wick")

        #expect(result.movies.map(\.id) == [245_891])
        #expect(result.degradations == [.unresolvedPerson("John Wick")])
    }

    @Test("a recognised name nobody has changes nothing")
    func unknownRecognisedName() async throws {
        extractor.result = ["Zzyzx"]

        let result = try await execute("Zzyzx Qqq")

        #expect(result.degradations == [.unresolvedPerson("Zzyzx Qqq"), .underspecified])
    }

    @Test("a recognised name that leaves out the person already found changes nothing")
    func noMorePeopleThanBefore() async throws {
        extractor.result = ["Brad Pitt"]

        let result = try await execute("Brad Pitt and Nobody Atall")

        #expect(dataSource.lastMovieFilter?.withCast == [287])
        #expect(result.degradations == [.unresolvedPerson("Nobody Atall")])
    }

    @Test("two parts of one person's name are one person")
    func partsOfOneName() async throws {
        extractor.result = ["Dwayne", "Johnson"]

        _ = try await execute("Dwayne The Rock Johnson")

        #expect(dataSource.lastMovieFilter?.withCast == [18918])
    }

    @Test("of two recognised names, the one nobody has is reported")
    func oneRecognisedNameUnknown() async throws {
        extractor.result = ["Sean Connery", "Nobody Atall"]

        let result = try await execute("Sean Connery directed by Nobody Atall")

        #expect(dataSource.lastMovieFilter?.withCast == [738])
        #expect(result.degradations == [.unresolvedPerson("Nobody Atall")])
    }

}
