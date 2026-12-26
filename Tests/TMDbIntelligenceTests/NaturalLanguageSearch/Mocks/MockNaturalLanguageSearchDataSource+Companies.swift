//
//  MockNaturalLanguageSearchDataSource+Companies.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - Companies

extension MockNaturalLanguageSearchDataSource {

    var searchCompaniesResult: [ProductionCompany] {
        get { withLock { $0.searchCompaniesResult } }
        set { withLock { $0.searchCompaniesResult = newValue } }
    }

    func searchCompanies(query: String) async throws -> [ProductionCompany] {
        withLock { storage in
            storage.searchCompaniesQueries.append(query)
            return storage.searchCompaniesResult
        }
    }

}
