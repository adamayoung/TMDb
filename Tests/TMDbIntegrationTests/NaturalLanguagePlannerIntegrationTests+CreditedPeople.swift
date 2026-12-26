//
//  NaturalLanguagePlannerIntegrationTests+CreditedPeople.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

extension NaturalLanguagePlannerIntegrationTests {

    // MARK: - One person's films with another

    @Test("films with one person in them and another in a job", arguments: [
        ("movies with Tom Hanks directed by Steven Spielberg", "Catch Me If You Can", ["Cast Away", "Jaws"]),
        ("movies directed by Steven Spielberg with Tom Hanks", "Catch Me If You Can", ["Cast Away", "Jaws"]),
        ("movies with Brad Pitt written by Quentin Tarantino", "True Romance", ["Fight Club", "Pulp Fiction"]),
        ("movies starring Harrison Ford with music by John Williams", "Star Wars", ["Blade Runner", "Jaws"]),
        ("movies with John Huston directed by Roman Polanski", "Chinatown", ["The Pianist"]),
        ("movies written by Aaron Sorkin directed by David Fincher", "The Social Network", ["Se7en", "Moneyball"])
    ])
    func filmsByTwoPeople(_ prompt: String, included: String, excluded: [String]) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == included })
        #expect(!result.movies.contains { excluded.contains($0.title) })
        #expect(result.degradations.isEmpty)
    }

    @Test("a studio after \"by\" is still a studio beside a person", arguments: [
        ("animated movies by DreamWorks with Eddie Murphy", "Shrek"), ("Tom Hanks movies by Pixar", "Toy Story")
    ])
    func studioBesidePerson(_ prompt: String, included: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == included })
        #expect(!result.movies.contains { ["Cast Away", "Mulan"].contains($0.title) })
        #expect(result.degradations.isEmpty)
    }

    /// *Avengers: Age of Ultron* thanks him.
    @Test("a film that only thanks a film-maker is left out")
    func thankedFilmMaker() async throws {
        #expect(try await search("movies with Hayao Miyazaki directed by Joss Whedon").movies.isEmpty)
    }

    @Test("the order of the two people does not change the films")
    func orderOfPeople() async throws {
        let actorFirst = try await search("movies with Tom Hanks directed by Steven Spielberg")
        let directorFirst = try await search("movies directed by Steven Spielberg with Tom Hanks")

        #expect(Set(actorFirst.movies.map(\.id)) == Set(directorFirst.movies.map(\.id)))
    }

    /// Spielberg produced *The Money Pit*, and directed the others.
    @Test("somebody's films with an actor are led by those in the job they are known for")
    func nameBeforeMovies() async throws {
        let titles = try await search("Steven Spielberg movies with Tom Hanks").movies.map(\.title)

        let directed = try #require(titles.firstIndex(of: "Catch Me If You Can"))
        let produced = try #require(titles.firstIndex(of: "The Money Pit"))
        #expect(directed < produced)
        #expect(!titles.contains("Cast Away"))
    }

    @Test("a date narrows the films of two people")
    func filmsByTwoPeopleAndDate() async throws {
        let years = 1990 ... 1999
        let result = try await search("movies with Tom Hanks directed by Steven Spielberg from the 90s")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let released = try result.movies.map { try calendar.component(.year, from: #require($0.releaseDate)) }
        #expect(result.movies.contains { $0.title == "Saving Private Ryan" })
        #expect(released.allSatisfy(years.contains))
        #expect(result.degradations.isEmpty)
    }

    @Test("when one name is nobody's, the other person's films are returned", arguments: [
        ("movies with Zzqx Vwkj directed by Steven Spielberg", "Zzqx Vwkj", "Jaws"),
        ("movies with dinosaurs directed by Steven Spielberg", "dinosaurs", "Jurassic Park"),
        ("movies with Tom Hanks directed by Zzqx Vwkj", "Zzqx Vwkj", "Forrest Gump")
    ])
    func oneNameIsNobodys(_ prompt: String, name: String, included: String) async throws {
        let result = try await search(prompt)

        #expect(result.movies.contains { $0.title == included })
        #expect(result.degradations == [.unresolvedPerson(name)])
    }

    @Test("two people in the cast are unchanged")
    func twoActors() async throws {
        let result = try await search("movies with Tom Hanks and Meg Ryan")

        #expect(result.movies.contains { $0.title == "Sleepless in Seattle" })
        #expect(!result.movies.contains { $0.title == "Cast Away" })
        #expect(result.degradations.isEmpty)
    }

}
