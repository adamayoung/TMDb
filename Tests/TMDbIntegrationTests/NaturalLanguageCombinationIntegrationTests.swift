//
//  NaturalLanguageCombinationIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts with several parts, driven through the rule-based planner and the live TMDb
/// API (issue #650).
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageCombinationIntegrationTests {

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

    private let client = CredentialHelper.shared.makeClient()

    private func search(_ prompt: String) async throws -> NaturalLanguageSearchResult {
        let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: NoNames(),
            languageDetector: AlwaysEnglish()
        )
        let plan = try #require(planner.confidentPlan(for: prompt) ?? planner.tentativePlan(for: prompt))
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
        return try await executor.execute(plan, prompt: prompt)
    }

    private func years(of movies: [MovieListItem]) -> Set<Int> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return Set(movies.compactMap(\.releaseDate).map { calendar.component(.year, from: $0) })
    }

    @Test("a studio, a title or a surname stands beside a person or a genre", arguments: [
        ("Marvel movies directed by Taika Waititi", "Thor: Ragnarok", "Jojo Rabbit"),
        ("Marvel movies with Scarlett Johansson", "The Avengers", "Lucy"),
        ("James Bond movies directed by Sam Mendes", "Skyfall", "American Beauty"),
        ("Harry Potter movies directed by Alfonso Cuaron", "Harry Potter and the Prisoner of Azkaban", "Gravity"),
        ("Disney animated movies", "The Lion King", "Toy Soldiers"),
        ("animated movies from Disney", "The Lion King", "Toy Soldiers"),
        ("Hitchcock thrillers", "Psycho", "Frenzied"),
        ("Tarantino westerns", "Django Unchained", "Pulp Fiction"),
        ("best French movies from the 90s with Gerard Depardieu", "Cyrano de Bergerac", "La Haine")
    ])
    func names(_ prompt: String, included: String, excluded: String) async throws {
        let titles = try await search(prompt).movies.map(\.title)

        #expect(titles.contains(included))
        #expect(!titles.contains(excluded))
    }

    @Test("a film series narrows to its director's film")
    func seriesAndDirector() async throws {
        let result = try await search("Star Wars movies directed by Irvin Kershner")

        #expect(result.movies.first?.title == "The Empire Strikes Back")
    }

    @Test("a studio's films of a genre are all its own")
    func studioAndGenre() async throws {
        let films = try await search("A24 horror movies").movies.prefix(5)

        #expect(!films.isEmpty)
        for film in films {
            let details = try await client.movies.details(forMovie: film.id)
            #expect(details.productionCompanies?.contains { $0.name == "A24" } == true)
        }
    }

    @Test("a word that describes a genre is nobody's name")
    func descriptionAndGenre() async throws {
        let result = try await search("Dark comedies")

        #expect(result.movies.count == 20)
        #expect(result.degradations.contains(.unresolvedPerson("Dark")))
    }

    @Test("a date is enough to ask for")
    func onlyADate() async throws {
        #expect(try await years(of: search("best movies of the 80s").movies).isSubset(of: 1980 ... 1989))
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: Date())
        #expect(try await years(of: search("movies from last year").movies) == [thisYear - 1])
        #expect(try await years(of: search("this year's best movies").movies) == [thisYear])
    }

    @Test("\"best movies\" is the top rated list")
    func best() async throws {
        let best = try await search("best movies").movies.map(\.id)

        #expect(try await best == search("top rated movies").movies.map(\.id))
    }

    @Test("titles that begin with a word that asks are still found", arguments: [
        ("Top Gun movies", "Top Gun"), ("The Best Man", "The Best Man"), ("Top Gun", "Top Gun")
    ])
    func title(_ prompt: String, title: String) async throws {
        #expect(try await search(prompt).movies.contains { $0.title == title })
    }

}
