//
//  NaturalLanguagePlannerIntegrationTests+Names.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

extension NaturalLanguagePlannerIntegrationTests {

    // MARK: - Names that are not a person's

    @Test("a well-known title or studio is not taken for a person who shares its name", arguments: [
        ("Marvel movies", "Avengers: Infinity War"),
        ("popular Marvel movies", "Avengers: Infinity War"),
        ("popular Harry Potter movies", "Harry Potter and the Philosopher's Stone"),
        ("Pixar movies", "Toy Story"),
        ("Disney films", "Moana"),
        ("A24 movies", "Everything Everywhere All at Once"),
        ("Star Wars films", "Star Wars"),
        ("Harry Potter movies", "Harry Potter and the Philosopher's Stone"),
        ("Top Gun movies", "Top Gun: Maverick"),
        ("Batman movies", "The Batman"),
        ("Best Batman movies", "The Batman"),
        ("Christmas movies", "A Christmas Carol"),
        ("Rocky movies", "Rocky II"),
        ("Dune movie", "Dune"),
        ("Oppenheimer film", "Oppenheimer")
    ])
    func filmsByTitleOrStudio(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
        #expect(result.degradations.isEmpty)
    }

    @Test("a well-known person is not taken for a title or studio that shares their name", arguments: [
        ("Zendaya movies", "Dune"),
        ("Tarantino movies", "Pulp Fiction"),
        ("Denzel movies", "Training Day"),
        ("Cher movies", "Moonstruck"),
        ("movies starring Lucy", "Kill Bill: Vol. 1")
    ])
    func filmsByKnownPerson(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
    }

    @Test("a series of films is found by a name its titles do not start with", arguments: [
        ("James Bond movies", "Skyfall"),
        ("popular James Bond movies", "Casino Royale"),
        ("James Bond movies from the 60s", "Goldfinger"),
        ("Narnia movies", "The Chronicles of Narnia: The Lion, the Witch and the Wardrobe"),
        ("Hannibal Lecter films", "The Silence of the Lambs"),
        ("Jack Ryan movies", "The Hunt for Red October"),
        ("Jack Ryan movies", "Jack Ryan: Shadow Recruit"),
        ("Hercule Poirot movies", "Death on the Nile")
    ])
    func filmsByCollection(_ prompt: String, title: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == title })
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    @Test("a language gives films in it", arguments: [
        ("French films", "fr"), ("popular French movies", "fr"), ("Japanese films", "ja"), ("Korean movies", "ko"), (
            "Cantonese movies",
            "cn"
        ),
        ("Norwegian films", "no")
    ])
    func filmsByLanguage(_ prompt: String, code: String) async throws {
        let result = try await search(prompt)

        #expect(!result.movies.isEmpty)
        #expect(result.movies.allSatisfy { $0.originalLanguage == code })
    }

    @Test("a nationality gives series from that country")
    func seriesByCountry() async throws {
        let result = try await search("British tv shows")

        #expect(!result.tvSeries.isEmpty)
        #expect(result.tvSeries.allSatisfy { $0.originCountries.contains("GB") })
    }

    @Test("a title with an article in it is found where there is no language model")
    func titleWithArticle() async throws {
        let gated = GatedSearchPlanGenerator(deterministic: planner)

        let result = try await executor.execute(gated.plan(for: "Lord of the Rings movies"))

        #expect(result.movies.contains { $0.title == "The Lord of the Rings: The Return of the King" })
    }

    @Test("a name without capitals gives the same films where there is no language model")
    func lowercaseName() async throws {
        let gated = GatedSearchPlanGenerator(deterministic: planner)

        let lowercase = try await executor.execute(gated.plan(for: "tom hanks movies"))
        let capitalised = try await executor.execute(gated.plan(for: "Tom Hanks movies"))

        #expect(!lowercase.movies.isEmpty)
        #expect(lowercase.movies.map(\.id) == capitalised.movies.map(\.id))
    }

}
