//
//  NaturalLanguageSearchEndToEndIntegrationTests.swift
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
    /// End-to-end coverage for the deterministic NaturalLanguage planner: a sample
    /// of real prompts driven through `client.naturalLanguageSearch` against the
    /// live API. These exercise the full chain (classifier → NER → executor →
    /// TMDb) without the language model, so they are stable on every Apple runner.
    ///
    @Suite(
        .integrationGate,
        .serialized,
        .tags(.naturalLanguageSearch),
        .enabled(if: CredentialHelper.shared.hasAPIKey)
    )
    struct NaturalLanguageSearchEndToEndIntegrationTests {

        private var search: any NaturalLanguageSearchService {
            CredentialHelper.shared.makeClient().naturalLanguageSearch
        }

        /// The production planner without its fallback, so that a Mac with Apple
        /// Intelligence cannot answer a prompt that the planner gave up on.
        private func searchWithoutLanguageModel(_ prompt: String) async throws -> NaturalLanguageSearchResult {
            let client = CredentialHelper.shared.makeClient()
            let planner = GatedSearchPlanGenerator(deterministic: NaturalLanguageSearchPlanGenerator(
                classifier: RuleBasedIntentClassifier(),
                personExtractor: NLTaggerPersonNameExtractor(),
                languageDetector: NLLanguageRecognizerPromptDetector()
            ))
            let executor = SearchPlanExecutor(dataSource: LiveNaturalLanguageSearchDataSource(
                discover: client.discover,
                search: client.search,
                genres: client.genres,
                movies: client.movies,
                tvSeries: client.tvSeries,
                people: client.people,
                trending: client.trending,
                collections: client.collections
            ))
            return try await executor.execute(planner.plan(for: prompt))
        }

        @Test("the feature is available on all Apple platforms")
        func available() {
            #expect(search.availability == .available)
        }

        @Test("bare title returns the matching movie")
        func findTitle() async throws {
            let result = try await search.search(matching: "Fight Club")
            #expect(result.movies.contains { $0.title.localizedCaseInsensitiveContains("Fight Club") })
        }

        @Test("cast of a known film returns its cast")
        func castOf() async throws {
            let result = try await search.search(matching: "cast of The Matrix")
            #expect(result.people.contains { $0.name.localizedCaseInsensitiveContains("Keanu Reeves") })
        }

        @Test("director of a known film returns the director")
        func crewRole() async throws {
            let result = try await search.search(matching: "who directed Jurassic Park")
            #expect(result.people.contains { $0.name.localizedCaseInsensitiveContains("Spielberg") })
        }

        @Test("movies with a named actor returns results")
        func byPerson() async throws {
            let result = try await search.search(matching: "movies with Tom Hanks")
            #expect(!result.movies.isEmpty)
        }

        @Test("a name that name recognition cuts, pads or splits finds the person named", arguments: [
            ("films starring Leonardo DiCaprio", "Titanic"),
            ("Tarantino movies", "Pulp Fiction"),
            ("Denzel movies", "Training Day"),
            ("Michael B. Jordan movies", "Black Panther"),
            ("movies with Michael B. Jordan", "Black Panther"),
            ("movies with Jennifer Love Hewitt", "I Know What You Did Last Summer"),
            ("Tom hanks movies", "Forrest Gump"),
            ("Bong Joon Ho movies", "Memories of Murder"),
            ("Song Kang-ho movies", "Memories of Murder"),
            ("J.J. Abrams movies", "Star Wars: The Force Awakens")
        ])
        func mangledName(_ prompt: String, title: String) async throws {
            let result = try await search.search(matching: prompt)
            #expect(result.movies.contains { $0.title == title })
            #expect(result.degradations.isEmpty)
        }

        @Test("a name only name recognition can find is found", arguments: [
            ("films Bruce Willis has been in", "Die Hard"),
            ("what movies has Zendaya been in", "Dune"),
            ("I want to watch a Tom Hanks movie", "Forrest Gump"),
            ("Sean Connery Bond movies", "Dr. No"),
            ("Best Tom Hanks movies", "Forrest Gump"),
            ("Tom Hanks's movies", "Forrest Gump"),
            ("movies with Tom Hanks and Meg Ryan", "Sleepless in Seattle")
        ])
        func recognisedName(_ prompt: String, title: String) async throws {
            let result = try await search.search(matching: prompt)
            #expect(result.movies.contains { $0.title == title })
            #expect(result.degradations.isEmpty)
        }

        @Test("two names find only the films with both people", arguments: [
            ("films with Al Pacino & Robert De Niro", "Heat", "The Godfather"),
            ("movies with both Brad Pitt and Edward Norton", "Fight Club", "The Grand Budapest Hotel"),
            ("movies starring Tom Hanks with Meg Ryan", "Sleepless in Seattle", "Forrest Gump")
        ])
        func twoNames(_ prompt: String, shared: String, withOneOfThem: String) async throws {
            let result = try await search.search(matching: prompt)
            #expect(result.movies.contains { $0.title == shared })
            #expect(!result.movies.contains { $0.title == withOneOfThem })
        }

        @Test("tv shows with a named actor returns results from person credits")
        func byPersonTV() async throws {
            // Exercises the person-credits path (discover/tv can't filter by person).
            let result = try await search.search(matching: "shows with Bryan Cranston")
            #expect(result.tvSeries.contains { $0.name.localizedCaseInsensitiveContains("Breaking Bad") })
        }

        @Test("similar to a known film returns results")
        func similar() async throws {
            let result = try await search.search(matching: "movies like The Matrix")
            #expect(!result.movies.isEmpty)
        }

        @Test("a curated list returns results")
        func list() async throws {
            let result = try await search.search(matching: "trending movies")
            #expect(!result.movies.isEmpty)
        }

        @Test("an English prompt about a foreign title or name needs no language model", arguments: [
            ("cast of La vita è bella", "Roberto Benigni"),
            ("who directed Das Leben der Anderen", "Florian Henckel von Donnersmarck")
        ])
        func foreignTitle(_ prompt: String, person: String) async throws {
            let result = try await searchWithoutLanguageModel(prompt)

            #expect(result.people.contains { $0.name == person })
        }

        @Test("a foreign-looking name needs no language model")
        func foreignLookingName() async throws {
            let result = try await searchWithoutLanguageModel("Meg Ryan films")

            #expect(result.movies.contains { $0.title == "Sleepless in Seattle" })
        }

        @Test("a non-English prompt degrades gracefully instead of throwing")
        func nonEnglishPrompt() async {
            // CI runners have no Apple Intelligence, so the multilingual language-model
            // fallback is unavailable. A confidently non-English prompt must therefore
            // abstain to a plain literal search — not be mis-parsed by the English
            // planner, and not throw `.unsupportedLanguage`. (The FM-backed multilingual
            // interpretation only runs on capable devices, which CI cannot exercise.)
            await #expect(throws: Never.self) {
                _ = try await search.search(matching: "films policiers français des années quatre-vingt-dix")
            }
        }

    }
#endif
