//
//  SearchPlanExecutorRequestWordsTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// A name with words in front of it that may ask for the films ("Best Tom
/// Hanks") or may start a title ("Top Gun"). Only TMDb can tell the two apart.
///
@Suite("SearchPlanExecutor request words")
struct SearchPlanExecutorRequestWordsTests {

    let dataSource: MockNaturalLanguageSearchDataSource
    let executor: SearchPlanExecutor

    init() {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        dataSource.curatedMoviesResult = [NLSFixture.movie(id: 99, title: "Popular")]
        dataSource.searchPeopleHandler = { Self.people[$0] ?? [] }
        self.dataSource = dataSource
        let now = NLSFixture.date(year: 2026)
        self.executor = SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
    }

    private static let people = [
        "Tom Hanks": [NLSFixture.person(id: 31, name: "Tom Hanks", knownFor: "Acting")],
        "Meg Ryan": [NLSFixture.person(id: 5344, name: "Meg Ryan", knownFor: "Acting")],
        "Eve Best": [NLSFixture.person(id: 39658, name: "Eve Best", knownFor: "Acting")],
        "Gun": [NLSFixture.person(id: 900, name: "Gun", knownFor: "Acting")],
        "Girl": [NLSFixture.person(id: 901, name: "Girl", knownFor: "Acting")]
    ]

    @Test("words that ask for a person's films are dropped when nobody has the whole name", arguments: [
        "Best Tom Hanks", "Show me Tom Hanks", "show me Tom Hanks", "List all Tom Hanks", "Top Tom Hanks"
    ])
    func requestWordsAreDropped(_ name: String) async throws {
        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(dataSource.lastMovieFilter?.withCast == [31])
        #expect(result.degradations.isEmpty)
    }

    @Test("a name that starts with such a word is still that person")
    func wholeNameComesFirst() async throws {
        let people = Self.people
        dataSource.searchPeopleHandler = { name in
            name == "Best Tom Hanks" ? [NLSFixture.person(id: 77, name: "Best Tom Hanks", knownFor: "Acting")] :
                people[name] ?? []
        }

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Best Tom Hanks"]))

        #expect(dataSource.lastMovieFilter?.withCast == [77])
    }

    @Test("a word after the first name is part of the name")
    func onlyLeadingWords() async throws {
        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Eve Best"]))

        #expect(dataSource.lastMovieFilter?.withCast == [39658])
    }

    @Test("a title that starts with such a word is not a person named by the rest of it", arguments: [
        ("Top Gun", "Top Gun"),
        ("Top Gun", "Top Gun: Maverick"),
        ("top gun", "Top Gun")
    ])
    func titleComesBeforeTheRest(_ name: String, title: String) async throws {
        dataSource.searchMoviesHandler = { query in
            query.lowercased() == "top gun" ? [NLSFixture.movie(id: 744, title: title)] : []
        }

        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: [name]))

        #expect(result.movies.map(\.id) == [744])
        #expect(dataSource.lastMovieFilter == nil)
        #expect(result.degradations == [.unresolvedPerson(name)])
    }

    @Test("a TV title that starts with such a word is not a person named by the rest of it")
    func tvTitleComesBeforeTheRest() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1420, name: "New Girl")]

        let result = try await executor.execute(SearchPlan(intent: .byPerson, mediaType: .tv, people: ["New Girl"]))

        #expect(result.tvSeries.map(\.id) == [1420])
        #expect(result.degradations == [.unresolvedPerson("New Girl")])
    }

    @Test("a title that only mentions the name does not stand in for the person")
    func looseTitleDoesNotCount() async throws {
        dataSource.searchMoviesHandler = { _ in [NLSFixture.movie(id: 5, title: "The Best of Tom Hanks")] }

        _ = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Best Tom Hanks"]))

        #expect(dataSource.lastMovieFilter?.withCast == [31])
    }

    @Test("request words in front of two names leave two people")
    func requestWordsBeforeTwoNames() async throws {
        let result = try await executor.execute(
            SearchPlan(intent: .byPerson, people: ["Show me Tom Hanks and Meg Ryan"])
        )

        #expect(dataSource.lastMovieFilter?.withCast == [31, 5344])
        #expect(result.degradations.isEmpty)
    }

    @Test("a name nobody has with or without the words in front is reported whole")
    func nobodyEitherWay() async throws {
        let result = try await executor.execute(SearchPlan(intent: .byPerson, people: ["Best Zzyzx Qqq"]))

        #expect(result.movies.map(\.id) == [99])
        #expect(result.degradations == [.unresolvedPerson("Best Zzyzx Qqq"), .underspecified])
    }

}
