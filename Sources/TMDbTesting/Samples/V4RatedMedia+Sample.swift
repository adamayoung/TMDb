//
//  V4RatedMedia+Sample.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

public extension V4AccountRating {

    /// A sample `V4AccountRating` populated with representative data.
    static var sample: V4AccountRating {
        V4AccountRating(value: 8, createdAt: Date(timeIntervalSince1970: 1_329_319_084))
    }

}

public extension V4RatedMovie {

    /// A sample `V4RatedMovie` populated with representative data.
    static var sample: V4RatedMovie {
        samples[0]
    }

    /// Sample `V4RatedMovie`s, built from the movie list item samples.
    static var samples: [V4RatedMovie] {
        MoviePageableList.sample.results.map { V4RatedMovie(movie: $0, rating: .sample) }
    }

}

public extension V4RatedTVSeries {

    /// A sample `V4RatedTVSeries` populated with representative data.
    static var sample: V4RatedTVSeries {
        samples[0]
    }

    /// Sample `V4RatedTVSeries`, built from the TV series list item samples.
    static var samples: [V4RatedTVSeries] {
        TVSeriesPageableList.sample.results.map { V4RatedTVSeries(tvSeries: $0, rating: .sample) }
    }

}
