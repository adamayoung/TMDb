//
//  NaturalLanguageSimilarIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts such as "movies like Heat" driven through the rule-based planner and
/// the live TMDb API.
///
/// Name recognition is left out, so names are recovered from the prompt's
/// structure and the suite runs on every platform, Linux included.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageSimilarIntegrationTests {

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
        let plan = try #require(planner.confidentPlan(for: prompt))
        return try await executor.execute(plan)
    }

    @Test("shows like a movie are TV series, and movies like a series are movies")
    func similarAcrossKinds() async throws {
        let shows = try await search("shows like Inception")
        #expect(!shows.tvSeries.isEmpty)
        #expect(shows.movies.isEmpty)
        #expect(shows.degradations == [.similarityApproximated])

        let movies = try await search("movies like Breaking Bad")
        #expect(!movies.movies.isEmpty)
        #expect(movies.tvSeries.isEmpty)
        #expect(movies.degradations == [.similarityApproximated])
    }

    @Test("movies like a title both kinds have are movies")
    func similarToSharedTitle() async throws {
        let result = try await search("movies like Westworld")

        #expect(!result.movies.isEmpty)
        #expect(result.tvSeries.isEmpty)
    }

    @Test("a similar prompt finds the title in the words around it", arguments: [
        ("movies like Inception but scarier", "Inception"),
        ("Die Hard but funnier", "Die Hard"),
        ("I loved Arrival, any movies like it?", "Arrival"),
        ("movies like Inception", "Inception"),
        ("something like The Matrix", "The Matrix"),
        ("Something Like The Matrix", "The Matrix")
    ])
    func similarTitle(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.interpretation == title)
        #expect(!result.movies.isEmpty)
        #expect(result.degradations.isEmpty)
    }

    @Test("shows like a series are TMDb's recommendations for it", arguments: [
        "shows like The Office", "shows like Fargo"
    ])
    func similarSeries(_ prompt: String) async throws {
        let result = try await search(prompt)

        #expect(!result.tvSeries.isEmpty)
        #expect(result.degradations.isEmpty)
    }

    @Test("a title that starts with Something Like is found", arguments: [
        "Something Like Summer", "Something Like Happiness"
    ])
    func somethingLikeTitle(_ prompt: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == prompt })
    }

    @Test("a decade on a similar prompt finds more than the first page holds")
    func similarFromDecade() async throws {
        let result = try await search("movies like Heat from the 80s")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        #expect(result.movies.count > 2)
        for movie in result.movies {
            let releaseDate = try #require(movie.releaseDate)
            #expect((1980 ... 1989).contains(calendar.component(.year, from: releaseDate)))
        }
    }

    @Test("popular in front of or after a similar prompt orders what is like the title", arguments: [
        "popular movies like Inception", "movies like Inception that are popular"
    ])
    func popularSimilar(_ prompt: String) async throws {
        let result = try await search(prompt)

        #expect(result.interpretation == "Inception")
        #expect(!result.movies.isEmpty)
        #expect(result.degradations.isEmpty)
        let popularity = result.movies.map { $0.popularity ?? 0 }
        #expect(popularity == popularity.sorted(by: >))
    }

    @Test("top rated shows like a series are rated 7 or more")
    func topRatedSimilar() async throws {
        let result = try await search("top rated shows like Breaking Bad")

        #expect(!result.tvSeries.isEmpty)
        #expect(result.tvSeries.allSatisfy { ($0.voteAverage ?? 0) >= 7 })
    }

    @Test("upcoming movies like a title are not out yet")
    func upcomingSimilar() async throws {
        let result = try await search("upcoming movies like Dune")

        #expect(!result.movies.isEmpty)
        #expect(result.degradations == [.similarityApproximated])
        let today = Date()
        for movie in result.movies {
            #expect(try #require(movie.releaseDate) > today.addingTimeInterval(-24 * 60 * 60))
        }
    }

    @Test("a list word in the title does not ask for a list")
    func listWordInSimilarTitle() async throws {
        let result = try await search("shows like Popular Mechanics for Kids")

        #expect(result.interpretation == "Popular Mechanics for Kids")
        #expect(!result.tvSeries.isEmpty)
    }

}
