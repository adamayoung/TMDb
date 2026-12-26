//
//  MockNaturalLanguageSearchDataSource+PersonCredits.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - A person's movie credits

extension MockNaturalLanguageSearchDataSource {

    /// What the mock keeps for the films of a person.
    struct PersonMovieCredits {
        var crew: [Person.ID: [MovieCrewCredit]] = [:]
        var cast: [Person.ID: Set<Movie.ID>] = [:]
        var requestedIDs: [Person.ID] = []
        var discoverPageNumbers: [Int] = []
    }

    /// The movie crew credits given for each person. Anyone else has none.
    var personMovieCrewCredits: [Person.ID: [MovieCrewCredit]] {
        get { withLock { $0.personMovieCredits.crew } }
        set { withLock { $0.personMovieCredits.crew = newValue } }
    }

    /// The movies each person is in. Anyone else is in none.
    var personMovieCast: [Person.ID: Set<Movie.ID>] {
        get { withLock { $0.personMovieCredits.cast } }
        set { withLock { $0.personMovieCredits.cast = newValue } }
    }

    var personMovieCrewCreditsIDs: [Person.ID] {
        withLock { $0.personMovieCredits.requestedIDs }
    }

    var discoverMoviesPageNumbers: [Int] {
        withLock { $0.personMovieCredits.discoverPageNumbers }
    }

    func movieCrewCredits(forPerson id: Person.ID) async throws -> [MovieCrewCredit] {
        withLock { storage in
            storage.personMovieCredits.requestedIDs.append(id)
            return storage.personMovieCredits.crew[id] ?? []
        }
    }

    func movieIDs(withCastMember id: Person.ID) async throws -> Set<Movie.ID> {
        withLock { $0.personMovieCredits.cast[id] ?? [] }
    }

}
