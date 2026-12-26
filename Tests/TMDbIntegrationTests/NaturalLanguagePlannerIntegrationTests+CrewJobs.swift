//
//  NaturalLanguagePlannerIntegrationTests+CrewJobs.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

extension NaturalLanguagePlannerIntegrationTests {

    // MARK: - A person's films by the job they did

    @Test("films in another job are left out", arguments: [
        ("movies directed by Steven Spielberg", "Jaws", "Back to the Future"),
        ("films by Steven Spielberg", "Jaws", "Back to the Future"),
        ("Spielberg's movies", "Jaws", "Back to the Future"),
        ("Hayao Miyazaki movies", "Spirited Away", "Avengers: Age of Ultron"),
        ("movies written by Steven Spielberg", "Close Encounters of the Third Kind", "Jaws"),
        ("films directed by Greta Gerwig", "Lady Bird", "Frances Ha"),
        ("movies directed by Joel Coen and Ethan Coen", "Fargo", "Bad Santa")
    ])
    func filmsByJob(_ prompt: String, included: String, excluded: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == included })
        #expect(!result.movies.contains { $0.title == excluded })
        #expect(result.degradations.isEmpty)
    }

    /// Both have a credit on a film TMDb has since deleted (#639).
    @Test("films by somebody with a credit on a deleted film", arguments: [
        ("Peter Jackson movies", "The Lord of the Rings: The Fellowship of the Ring"),
        ("movies directed by Lana Wachowski", "The Matrix")
    ])
    func filmsBySomebodyWithDeletedFilm(_ prompt: String, included: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == included })
    }

    @Test("films by a novelist are the ones made from their books")
    func filmsByNovelist() async throws {
        let result = try await search("movies by Stephen King")

        #expect(result.movies.contains { $0.title == "The Shawshank Redemption" })
    }

    @Test("music by a songwriter includes the films with their songs")
    func filmsBySongwriter() async throws {
        let result = try await search("music by Elton John")

        #expect(result.movies.contains { $0.title == "The Lion King" })
    }

    @Test("a date narrows the films somebody directed")
    func filmsByJobAndDate() async throws {
        let years = 2000 ... 2009
        let result = try await search("movies directed by Christopher Nolan from the 2000s")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let released = try result.movies.map { try calendar.component(.year, from: #require($0.releaseDate)) }
        #expect(result.movies.contains { $0.title == "Memento" })
        #expect(released.allSatisfy(years.contains))
        #expect(result.degradations.isEmpty)
    }

}
