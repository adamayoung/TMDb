//
//  DatedMoviePageableList+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension DatedMoviePageableList {

    static func mock(
        page: Int = 1,
        results: [MovieListItem] = .mocks,
        totalResults: Int = 10,
        totalPages: Int = 2,
        dates: ReleaseDateRange = .mock()
    ) -> DatedMoviePageableList {
        DatedMoviePageableList(
            page: page,
            results: results,
            totalResults: totalResults,
            totalPages: totalPages,
            dates: dates
        )
    }

}

package extension ReleaseDateRange {

    static func mock(
        minimum: Date = Date(timeIntervalSince1970: 1_794_960_000),
        maximum: Date = Date(timeIntervalSince1970: 1_798_588_800)
    ) -> ReleaseDateRange {
        ReleaseDateRange(minimum: minimum, maximum: maximum)
    }

}
