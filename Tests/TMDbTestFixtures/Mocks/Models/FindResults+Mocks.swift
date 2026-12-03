//
//  FindResults+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension FindResults {

    static func mock(
        movies: [MovieListItem] = [],
        tvSeries: [TVSeriesListItem] = [],
        people: [PersonListItem] = [],
        tvSeasons: [TVSeason] = [],
        tvEpisodes: [TVEpisode] = []
    ) -> FindResults {
        FindResults(
            movies: movies,
            tvSeries: tvSeries,
            people: people,
            tvSeasons: tvSeasons,
            tvEpisodes: tvEpisodes
        )
    }

    static var movieResult: FindResults {
        FindResults(movies: [.mock()])
    }

    static var tvSeriesResult: FindResults {
        FindResults(tvSeries: [.mock()])
    }

}
