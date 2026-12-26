//
//  NaturalLanguageGenreIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that name a genre, planned without a language model and run against the
/// live TMDb API.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageGenreIntegrationTests {

    private struct NoNames: PersonNameExtracting {
        func people(in _: String) -> [String] {
            []
        }
    }

    private struct AlwaysEnglish: PromptLanguageDetecting {
        func isConfidentlyNonEnglish(_: String) -> Bool {
            false
        }
    }

    private let planner = GatedSearchPlanGenerator(deterministic: NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: NoNames(),
        languageDetector: AlwaysEnglish()
    ))

    private let executor: SearchPlanExecutor

    init() {
        let client = CredentialHelper.shared.makeClient()
        self.executor = SearchPlanExecutor(dataSource: LiveNaturalLanguageSearchDataSource(
            discover: client.discover,
            search: client.search,
            genres: client.genres,
            movies: client.movies,
            tvSeries: client.tvSeries,
            people: client.people,
            trending: client.trending,
            collections: client.collections
        ))
    }

    private func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
        try await executor.execute(planner.plan(for: prompt), prompt: prompt)
    }

    private func year(_ date: Date?) -> Int? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return date.map { calendar.component(.year, from: $0) }
    }

    @Test("\"horror movies from the 80s\" gives horror films of 1980 to 1989")
    func genreAndDecade() async throws {
        let result = try await search("horror movies from the 80s")

        #expect(!result.movies.isEmpty)
        #expect(result.movies.allSatisfy { $0.genreIDs.contains(27) })
        #expect(result.movies.allSatisfy { movie in
            year(movie.releaseDate).map { (1980 ... 1989).contains($0) } == true
        })
        #expect(result.degradations.isEmpty)
    }

    @Test("a genre narrows what else the prompt asks for", arguments: [
        ("sci-fi movies under 2 hours", 878),
        ("popular horror movies", 27),
        ("top rated documentaries", 99),
        ("best thrillers of 2020", 53),
        ("popular family movies from the 90s", 10751),
        ("Korean horror movies", 27),
        ("comedy movies with Adam Sandler", 35),
        ("action movies starring Tom Cruise", 28),
        ("Tom Hanks comedies", 35),
        ("tom hanks comedies", 35),
        ("comedies like Superbad", 35)
    ])
    func movies(_ prompt: String, genreID: Genre.ID) async throws {
        let result = try await search(prompt)

        #expect(!result.movies.isEmpty)
        #expect(result.movies.allSatisfy { $0.genreIDs.contains(genreID) })
        #expect(result.degradations.isEmpty)
    }

    @Test("a genre narrows TV series too", arguments: [
        ("popular animated shows", 16), ("trending comedy shows", 35), ("comedy shows with Tina Fey", 35)
    ])
    func tvSeries(_ prompt: String, genreID: Genre.ID) async throws {
        let result = try await search(prompt)

        #expect(!result.tvSeries.isEmpty)
        #expect(result.tvSeries.allSatisfy { $0.genreIDs.contains(genreID) })
        #expect(result.degradations.isEmpty)
    }

    @Test("a title with a genre word in it is still found", arguments: [
        "Scary Movie", "Horror Express", "American Horror Story", "A History of Violence", "Family Guy", "War",
        "The Comedy", "Funny Girl"
    ])
    func titles(_ prompt: String) async throws {
        let result = try await search(prompt)
        let names = result.movies.map(\.title) + result.tvSeries.map(\.name)

        #expect(names.contains(prompt))
    }

}
