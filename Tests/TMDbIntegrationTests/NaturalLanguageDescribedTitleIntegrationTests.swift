//
//  NaturalLanguageDescribedTitleIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Questions whose title comes with words that describe it, driven through the
/// rule-based planner and the live TMDb API.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageDescribedTitleIntegrationTests {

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

    @Test("words that describe a title pick the right one", arguments: [
        ("who directed the 1984 Dune", "David Lynch"),
        ("cast of the 1984 Ghostbusters", "Bill Murray"),
        ("director of the 1977 Suspiria", "Dario Argento"),
        ("who directed the original Suspiria", "Dario Argento"),
        ("who directed the original Dune", "David Lynch"),
        ("who directed the remake of Suspiria", "Luca Guadagnino"),
        ("who directed the new Nosferatu", "Robert Eggers"),
        ("who's in the Netflix show Dark", "Louis Hofmann"),
        ("cast of the HBO series Chernobyl", "Jared Harris"),
        ("hey, who was the director of Alien again?", "Ridley Scott"),
        ("cast of I Love the 80s", "Mo Rocca"),
        ("cast of the office tv show", "Steve Carell"),
        ("cast of Fargo the series", "Allison Tolman"),
        ("cast of Fargo (TV series)", "Allison Tolman"),
        ("who directed the Chernobyl series", "Johan Renck"),
        ("cast of Star Trek the original series", "Leonard Nimoy"),
        ("cast of the show The Crown", "Claire Foy"),
        ("cast of the movie Jaws", "Roy Scheider")
    ])
    func describedTitle(_ prompt: String, person: String) async throws {
        let plan = try #require(planner.confidentPlan(for: prompt))
        let result = try await executor.execute(plan)

        #expect(result.people.contains { $0.name == person })
    }

    @Test("a title that has such a word in it is found whole", arguments: [
        ("cast of The New Mutants", "Maisie Williams"),
        ("cast of New Girl tv show", "Zooey Deschanel"),
        ("cast of the truman show", "Jim Carrey"),
        ("cast of Never Say Never Again", "Sean Connery"),
        ("cast of That '80s Show", "Glenn Howerton"),
        ("cast of The Original Kings of Comedy", "Steve Harvey")
    ])
    func wordInTitle(_ prompt: String, person: String) async throws {
        let plan = try #require(planner.confidentPlan(for: prompt))
        let result = try await executor.execute(plan)

        #expect(result.people.contains { $0.name == person })
    }

    @Test("a title the on-device model gives with such a word finds the right one", arguments: [
        ("the Barbie movie", "Greta Gerwig"),
        ("the Mario movie", "Aaron Horvath"),
        ("the Chernobyl series", "Johan Renck")
    ])
    func titleFromModel(_ title: String, director: String) async throws {
        let result = try await executor.execute(SearchPlan(intent: .crewRole, title: title, crewRole: "Director"))

        #expect(result.people.contains { $0.name == director })
    }

}
