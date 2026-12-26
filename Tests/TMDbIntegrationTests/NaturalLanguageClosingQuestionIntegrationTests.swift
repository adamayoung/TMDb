//
//  NaturalLanguageClosingQuestionIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Questions that come after the title ("Jaws cast") or that titles also begin with
/// ("Who Shot Pat?"), driven through the rule-based planner and the live TMDb API.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageClosingQuestionIntegrationTests {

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

    @Test("a question after the title finds the right people", arguments: [
        ("Jaws cast", "Roy Scheider"),
        ("Breaking Bad cast", "Bryan Cranston"),
        ("Oppenheimer cast", "Cillian Murphy"),
        ("Inception’s cast", "Leonardo DiCaprio"),
        ("Succession cast list", "Brian Cox"),
        ("Blade Runner 2049 cast", "Ryan Gosling"),
        ("Jaws director", "Steven Spielberg"),
        ("Interstellar composer", "Hans Zimmer"),
        ("Steven Spielberg director", "Steven Spielberg"),
        ("Jackie Brown director", "Quentin Tarantino"),
        ("which director made Vertigo", "Alfred Hitchcock"),
        ("who shot Blade Runner 2049", "Roger Deakins")
    ])
    func questionAfterTitle(_ prompt: String, person: String) async throws {
        let result = try await search(prompt)

        #expect(result.people.contains { $0.name == person })
    }

    @Test("a series' creators answer who created it, and a film's director", arguments: [
        ("who created Breaking Bad", ["Vince Gilligan"]),
        ("who created Fargo", ["Noah Hawley"]),
        ("creators of Stranger Things", ["Matt Duffer", "Ross Duffer"]),
        ("who created Attack on Titan", ["Hajime Isayama"]),
        ("who created Titanic", ["James Cameron"])
    ])
    func creators(_ prompt: String, people: [String]) async throws {
        let result = try await search(prompt)

        #expect(result.people.map(\.name).sorted() == people)
    }

    @Test("a prompt that is a title finds it, though it ends or starts like a question", arguments: [
        "The Ghost Writer", "The Naked Director", "Night Editor", "Death Cast", "The Director", "The Creator",
        "The Man Who Shot Liberty Valance", "Who Shot Pat?"
    ])
    func titleLikeQuestion(_ title: String) async throws {
        let result = try await search(title)

        #expect((result.movies.map(\.title) + result.tvSeries.map(\.name)).contains(title))
    }

    @Test("\"more like\" finds recommendations")
    func moreLike() async throws {
        let result = try await search("more like The Office")

        #expect(!result.tvSeries.isEmpty)
        #expect(result.movies.isEmpty)
        #expect(result.degradations.isEmpty)
    }

}
