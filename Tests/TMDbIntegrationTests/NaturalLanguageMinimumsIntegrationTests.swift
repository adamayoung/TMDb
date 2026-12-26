//
//  NaturalLanguageMinimumsIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts with a minimum runtime or rating, checked against what TMDb says about
/// each film they find.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageMinimumsIntegrationTests {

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

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: NoNames(),
        languageDetector: AlwaysEnglish()
    )

    private let client: TMDbClient
    private let executor: SearchPlanExecutor

    init() {
        let client = CredentialHelper.shared.makeClient()
        self.client = client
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

    private func movies(_ prompt: String) async throws -> [MovieListItem] {
        let plan = try #require(planner.confidentPlan(for: prompt))
        let result = try await executor.execute(plan)

        #expect(!result.degradations.contains(.relaxedConstraints))
        return result.movies
    }

    @Test("a runtime finds only films of that length", arguments: [
        ("Tom Hanks movies over 2 hours", 121 ... 1000),
        ("popular movies over 2 hours from the 90s", 121 ... 1000),
        ("popular movies at least 2 hours long from 2010", 120 ... 1000),
        ("popular movies over 2 hours", 121 ... 1000),
        ("popular movies longer than 3 hours", 181 ... 1000),
        ("popular movies between 90 minutes and 2 hours", 90 ... 120),
        ("popular movies under 90 minutes", 1 ... 90)
    ])
    func runtime(_ prompt: String, minutes: ClosedRange<Int>) async throws {
        let movies = try await movies(prompt)

        #expect(!movies.isEmpty)
        // A few are enough: discover alone gets about one in five wrong.
        for movie in movies.prefix(8) {
            let runtime = try #require(try await client.movies.details(forMovie: movie.id).runtime)
            #expect(minutes.contains(RuntimeMinutes.minutes(from: runtime)), "\(movie.title)")
        }
    }

    @Test("a person's films over two hours leave out one with a longer translation")
    func translatedRuntime() async throws {
        let titles = try await movies("Tom Hanks movies over 2 hours").map(\.title)

        #expect(titles.contains("Forrest Gump"))
        #expect(!titles.contains("Sully"))
    }

    @Test("a minimum rating finds only films with that rating and enough votes", arguments: [
        ("Tom Hanks movies rated over 8", 8),
        ("popular movies rated 7 or higher", 7),
        ("popular movies with a rating above 7.5", 7.5)
    ])
    func rating(_ prompt: String, minimum: Double) async throws {
        let movies = try await movies(prompt)

        #expect(!movies.isEmpty)
        for movie in movies {
            // Discover's index can trail the rating shown by a few votes.
            #expect(try #require(movie.voteAverage) >= minimum - 0.1, "\(movie.title)")
            #expect(try #require(movie.voteCount) >= 190, "\(movie.title)")
        }
    }

}
