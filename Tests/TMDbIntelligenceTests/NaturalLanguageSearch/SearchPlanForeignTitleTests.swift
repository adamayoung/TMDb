//
//  SearchPlanForeignTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

#if canImport(NaturalLanguage)
    import Foundation
    import Testing
    @testable import TMDb
    @testable import TMDbIntelligence

    ///
    /// English prompts about foreign titles and names, planned with the production
    /// language detector rather than a mock.
    ///
    @Suite("Search plans for foreign titles")
    struct SearchPlanForeignTitleTests {

        private let planner = Self.makePlanner(languageDetector: NLLanguageRecognizerPromptDetector())
        private let plannerWithoutDetection = Self.makePlanner(languageDetector: MockPromptLanguageDetector())

        private static func makePlanner(
            languageDetector: some PromptLanguageDetecting
        ) -> NaturalLanguageSearchPlanGenerator {
            NaturalLanguageSearchPlanGenerator(
                classifier: RuleBasedIntentClassifier(),
                personExtractor: MockPersonNameExtractor(),
                languageDetector: languageDetector
            )
        }

        @Test("an English question about a foreign title is planned", arguments: [
            "cast of Le Fabuleux Destin d'Amélie Poulain",
            "cast of La vita è bella",
            "who directed La vita è bella",
            "who directed Das Leben der Anderen",
            "who directed Y tu mamá también",
            "who composed the music for Il buono, il brutto, il cattivo",
            "movies like Cidade de Deus",
            "La vita è bella cast",
            "Das Leben der Anderen director"
        ])
        func englishQuestion(_ prompt: String) throws {
            let plan = try #require(planner.confidentPlan(for: prompt))

            #expect(plan == plannerWithoutDetection.confidentPlan(for: prompt))
        }

        @Test("a foreign-looking name before movies or films is a person", arguments: [
            ("Meg Ryan films", "Meg Ryan"),
            ("Uma Thurman movies", "Uma Thurman"),
            ("Uma Thurman movies 2003", "Uma Thurman")
        ])
        func personsFilms(_ prompt: String, name: String) throws {
            let plan = try #require(planner.confidentPlan(for: prompt))

            #expect(plan.intent == .byPerson)
            #expect(plan.people == [name])
            #expect(plan == plannerWithoutDetection.confidentPlan(for: prompt))
        }

        @Test("an English phrase counts after other words", arguments: [
            "show me the cast of La vita è bella",
            "can you tell me who directed La vita è bella",
            "I want to watch something like La vita è bella"
        ])
        func englishPhraseAfterOtherWords(_ prompt: String) throws {
            let plan = try #require(planner.confidentPlan(for: prompt))

            #expect(plan == plannerWithoutDetection.confidentPlan(for: prompt))
        }

        @Test("a prompt in another language is left to the language model", arguments: [
            "películas con Antonio Banderas",
            "films avec Marion Cotillard",
            "Beste Nederlandse films",
            "chi ha diretto La vita è bella",
            "Die besten Disney Movies",
            "Beste Nederlandse movies",
            "Schauspieler des neuen Disney Films",
            "películas del mismo director"
        ])
        func foreignPrompt(_ prompt: String) {
            #expect(planner.confidentPlan(for: prompt) == nil)
        }

        @Test("an English phrase inside a prompt in another language does not count", arguments: [
            "wie was de producer of regisseur van Titanic",
            "welke films hebben dezelfde cast of crew als Titanic",
            "Quién dirigió la película Something Like Happiness"
        ])
        func englishPhraseInForeignPrompt(_ prompt: String) {
            #expect(planner.confidentPlan(for: prompt) == nil)
        }

        @Test("a foreign title on its own is a title search when there is no language model")
        func foreignTitle() async throws {
            let gate = GatedSearchPlanGenerator(deterministic: planner)

            let plan = try await gate.plan(for: "Das Leben der Anderen")

            #expect(plan == SearchPlan(intent: .find, title: "Das Leben der Anderen"))
        }

    }
#endif
