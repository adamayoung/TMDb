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

    /// The movie crew credits given for each person. Anyone else has none.
    var personMovieCrewCredits: [Person.ID: [MovieCrewCredit]] {
        get { withLock { $0.personMovieCrewCredits } }
        set { withLock { $0.personMovieCrewCredits = newValue } }
    }

    var personMovieCrewCreditsIDs: [Person.ID] {
        withLock { $0.personMovieCrewCreditsIDs }
    }

    var discoverMoviesPageNumbers: [Int] {
        withLock { $0.discoverMoviesPageNumbers }
    }

    func movieCrewCredits(forPerson id: Person.ID) async throws -> [MovieCrewCredit] {
        withLock { storage in
            storage.personMovieCrewCreditsIDs.append(id)
            return storage.personMovieCrewCredits[id] ?? []
        }
    }

}
