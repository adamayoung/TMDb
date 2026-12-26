//
//  SearchPlanExecutorPromptAsTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that ask about a title unless the whole of them is one: "Jaws cast" and
/// "Death Cast".
///
@Suite("SearchPlanExecutor (a question that may be a title)")
struct SearchPlanExecutorPromptAsTitleTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    init() {
        dataSource.movieCreditsResult = ShowCredits(
            id: 1,
            cast: [NLSFixture.castMember(id: 10, name: "Roy Scheider")],
            crew: [NLSFixture.crewMember(id: 11, name: "Steven Spielberg", job: "Director")]
        )
    }

    private func execute(_ plan: SearchPlan, promptAsTitle: String) async throws -> NaturalLanguageSearchResult {
        var plan = plan
        plan.promptAsTitle = promptAsTitle
        return try await SearchPlanExecutor(dataSource: dataSource).execute(plan)
    }

    @Test("a title of the whole prompt is found instead of the cast", arguments: [
        ("Death Cast", "Death Cast"), ("ghost writer", "The Ghost Writer"), ("Who Shot Pat", "Who Shot Pat?")
    ])
    func titleWins(prompt: String, title: String) async throws {
        let movie = NLSFixture.movie(id: 5, title: title)
        dataSource.searchAllResult = ([movie], [], [])

        let result = try await execute(SearchPlan(intent: .castOf, title: "Death"), promptAsTitle: prompt)

        #expect(result.movies == [movie])
        #expect(result.people.isEmpty)
        #expect(result.interpretation == prompt)
        #expect(dataSource.searchAllQueries == [prompt])
        #expect(dataSource.movieCreditsIDs.isEmpty)
    }

    @Test("a TV series of that name wins too")
    func seriesWins() async throws {
        let series = NLSFixture.tvSeries(id: 6, name: "The Naked Director")
        dataSource.searchAllResult = ([], [series], [])

        let result = try await execute(
            SearchPlan(intent: .crewRole, title: "The Naked", crewRole: "Director"),
            promptAsTitle: "The Naked Director"
        )

        #expect(result.tvSeries == [series])
    }

    @Test("without one the question is answered, whatever else the search finds")
    func questionAnswered() async throws {
        dataSource.searchAllResult = ([NLSFixture.movie(id: 7, title: "The Making of Jaws: Cast and Crew")], [], [])
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Jaws")]

        let result = try await execute(SearchPlan(intent: .castOf, title: "Jaws"), promptAsTitle: "Jaws cast")

        #expect(result.people.map(\.id) == [10])
        #expect(result.movies.isEmpty)
        #expect(result.interpretation == "Jaws")
    }

    @Test("a question that finds nobody gives what a search for the prompt finds")
    func nobodyFound() async throws {
        let movie = NLSFixture.movie(id: 8, title: "The Casting Director")
        dataSource.searchAllResult = ([movie], [], [])

        let result = try await execute(
            SearchPlan(intent: .crewRole, title: "assistant casting", crewRole: "Director"),
            promptAsTitle: "assistant casting director"
        )

        #expect(result.movies == [movie])
        #expect(result.interpretation == "assistant casting director")
    }

    @Test("\"more like X\" gives recommendations unless it is a title")
    func moreLike() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Heat")]
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 9, title: "Collateral")]

        let result = try await execute(SearchPlan(intent: .similar, title: "Heat"), promptAsTitle: "more like Heat")

        #expect(result.movies.map(\.id) == [9])
    }

    @Test("a film-maker's name before their job is that person, not a film about them", arguments: [
        "greta gerwig director", "greta  gerwig  director"
    ])
    func personAndJob(prompt: String) async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Greta Gerwig")]
        dataSource.searchPeopleResult = [
            NLSFixture.person(id: 45400, name: "Greta Gerwig", knownFor: "Directing", popularity: 5)
        ]

        let result = try await execute(
            SearchPlan(intent: .crewRole, title: "greta gerwig", crewRole: "Director"),
            promptAsTitle: prompt
        )

        #expect(result.people.map(\.id) == [45400])
    }

    @Test("somebody who only shares a title's name does not answer for it", arguments: [
        NLSFixture.person(id: 2, name: "Jackie Brown", knownFor: "Acting", popularity: 5),
        NLSFixture.person(id: 2, name: "Jackie Brown", knownFor: "Directing", popularity: 0.2),
        NLSFixture.person(id: 2, name: "Jackie Browning", knownFor: "Directing", popularity: 5)
    ])
    func namesake(person: PersonListItem) async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 1, title: "Jackie Brown")]
        dataSource.searchPeopleResult = [person]

        let result = try await execute(
            SearchPlan(intent: .crewRole, title: "Jackie Brown", crewRole: "Director"),
            promptAsTitle: "Jackie Brown director"
        )

        #expect(result.people.map(\.id) == [11])
    }

}
