//
//  DatedMoviePageableList+Sample.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

public extension DatedMoviePageableList {

    ///
    /// A sample dated pageable list of movies, for use in tests and previews.
    ///
    static var sample: DatedMoviePageableList {
        let list = MoviePageableList.sample

        return DatedMoviePageableList(
            page: list.page,
            results: list.results,
            totalResults: list.totalResults,
            totalPages: list.totalPages,
            dates: .sample
        )
    }

}

public extension ReleaseDateRange {

    ///
    /// A sample release date range, from 18 November to 30 December 2026.
    ///
    static var sample: ReleaseDateRange {
        ReleaseDateRange(
            minimum: Date(timeIntervalSince1970: 1_794_960_000),
            maximum: Date(timeIntervalSince1970: 1_798_588_800)
        )
    }

}
