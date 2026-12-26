//
//  SearchPlanExecutorSeveralNamesTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Names that turn out not to be what stands beside them suggests: a studio and a person
/// joined by "and", a word before "movies like X", somebody without the job asked for.
///
@Suite("SearchPlanExecutor names beside other names")
struct SearchPlanExecutorSeveralNamesTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private static let people = [
        NLSFixture.person(id: 1, name: "Ann Actor", knownFor: "Acting", popularity: 9),
        NLSFixture.person(id: 2, name: "Dee Rector", knownFor: "Directing", popularity: 9),
        NLSFixture.person(id: 5, name: "Sam Name", knownFor: "Acting", popularity: 9),
        NLSFixture.person(id: 6, name: "Sam Name", knownFor: "Directing", popularity: 5)
    ]

    init() {
        dataSource.searchPeopleHandler = { name in
            Self.people.filter { $0.name.lowercased().contains(name.lowercased()) }
        }
        dataSource.personMovieCrewCredits = [2: [
            NLSFixture.crewCredit(movie: 11, job: "Director", department: "Directing")
        ]]
    }

    private func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
        let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: MockPersonNameExtractor(),
            languageDetector: MockPromptLanguageDetector()
        )
        let plan = try #require(planner.confidentPlan(for: prompt) ?? planner.tentativePlan(for: prompt))
        let now = NLSFixture.date(year: 2026)
        return try await SearchPlanExecutor(dataSource: dataSource, resultLimit: 20, now: { now })
            .execute(plan, prompt: prompt)
    }

    // MARK: - Joined by "and"

    private func stubMarvel() {
        dataSource.searchCompaniesResult = [NLSFixture.company(id: 420, name: "Marvel Studios")]
        dataSource.discoverMoviesResult = (11 ... 16).map { NLSFixture.movie(id: $0, votes: 9000) }
    }

    @Test("a person joined to a studio still filters the films")
    func studioAndPerson() async throws {
        stubMarvel()

        let result = try await search("Marvel and Ann Actor movies")

        let filter = try #require(dataSource.lastMovieFilter)
        #expect(filter.companies == [420])
        #expect(filter.withCast == [1])
        #expect(result.degradations.isEmpty)
    }

    @Test("a name joined to a studio that nobody has is reported")
    func studioAndNobody() async throws {
        stubMarvel()

        let result = try await search("Marvel and Zed Nobody movies")

        #expect(result.degradations.contains(.unresolvedPerson("Zed Nobody")))
    }

    // MARK: - Namesakes

    @Test("\"by\" means the namesake who directs")
    func namesake() async throws {
        _ = try await search("movies by Sam Name")

        #expect(dataSource.lastMovieFilter?.withCrew == [6])
    }

    // MARK: - Before "like X"

    private func stubSimilar() {
        let heat = NLSFixture.movie(id: 50, title: "Heat", votes: 7000)
        dataSource.searchAllResult = ([heat], [], [])
        dataSource.searchMoviesHandler = { query in
            query == "Heat" ? [heat] : [NLSFixture.movie(id: 60, title: "Superhero Movie", votes: 3000)]
        }
        dataSource.recommendedMoviesResult = [NLSFixture.movie(id: 11), NLSFixture.movie(id: 12)]
    }

    @Test("a description before \"like X\" is reported, and the recommendations are kept", arguments: [
        ("Superhero movies like Heat", "Superhero"), ("serial killer movies like Heat", "serial killer")
    ])
    func descriptionBeforeLike(_ prompt: String, name: String) async throws {
        stubSimilar()

        let result = try await search(prompt)

        #expect(result.movies.map(\.id) == [11, 12])
        #expect(result.degradations == [.unresolvedPerson(name)])
    }

    // MARK: - Without the job

    @Test("films of a series somebody did another job on are reported as such")
    func seriesInAnotherJob() async throws {
        dataSource.searchCollectionsResult = [NLSFixture.collection(id: 7, name: "Jim Bold Collection")]
        dataSource.collectionMovies = [7: [
            NLSFixture.movie(id: 11, title: "Goldtoe", votes: 9000),
            NLSFixture.movie(id: 12, title: "Moonbreaker", votes: 8000)
        ]]

        let result = try await search("Jim Bold movies written by Dee Rector")

        #expect(result.movies.map(\.id) == [11])
        #expect(result.degradations.contains(.relaxedConstraints))
    }

}
