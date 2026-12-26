//
//  MockNaturalLanguageSearchDataSource+Creators.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - Creators

extension MockNaturalLanguageSearchDataSource {

    var creatorsResult: [Creator] {
        get { withLock { $0.creatorsResult } }
        set { withLock { $0.creatorsResult = newValue } }
    }

    var creatorsIDs: [TVSeries.ID] {
        withLock { $0.creatorsIDs }
    }

    /// The credits stand in when a series has no creators.
    var tvSeriesCreditsResult: ShowCredits {
        get { withLock { $0.tvSeriesCreditsResult } }
        set { withLock { $0.tvSeriesCreditsResult = newValue } }
    }

    func creators(ofTVSeries id: TVSeries.ID) async throws -> [Creator] {
        withLock { storage in
            storage.creatorsIDs.append(id)
            return storage.creatorsResult
        }
    }

}
