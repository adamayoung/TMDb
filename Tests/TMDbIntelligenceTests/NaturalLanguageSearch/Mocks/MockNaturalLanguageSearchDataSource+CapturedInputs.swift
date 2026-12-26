//
//  MockNaturalLanguageSearchDataSource+CapturedInputs.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - Captured inputs

extension MockNaturalLanguageSearchDataSource {

    var lastMovieFilter: DiscoverMovieFilter? {
        withLock { $0.movieFilters.last }
    }

    var movieFilters: [DiscoverMovieFilter] {
        withLock { $0.movieFilters }
    }

    var movieRuntimeIDs: [Movie.ID] {
        withLock { $0.movieRuntimeIDs }
    }

    var lastTVFilter: DiscoverTVSeriesFilter? {
        withLock { $0.lastTVFilter }
    }

    var lastCuratedMovieKind: SearchPlan.ListKind? {
        withLock { $0.lastCuratedMovieKind }
    }

    var lastCuratedTVKind: SearchPlan.ListKind? {
        withLock { $0.lastCuratedTVKind }
    }

    var lastTrendingPeopleWindow: TrendingTimeWindowFilterType? {
        withLock { $0.lastTrendingPeopleWindow }
    }

    var searchMoviesQueries: [String] {
        withLock { $0.searchMoviesQueries }
    }

    var searchTVSeriesQueries: [String] {
        withLock { $0.searchTVSeriesQueries }
    }

    var movieCreditsIDs: [Movie.ID] {
        withLock { $0.movieCreditsIDs }
    }

    var recommendedMoviesIDs: [Movie.ID] {
        withLock { $0.recommendedMoviesIDs }
    }

    var searchPeopleQueries: [String] {
        withLock { $0.searchPeopleQueries }
    }

    var searchCompaniesQueries: [String] {
        withLock { $0.searchCompaniesQueries }
    }

    var searchAllQueries: [String] {
        withLock { $0.searchAllQueries }
    }

    var discoverMoviesSorts: [MovieSort?] {
        withLock { $0.discoverMoviesSorts }
    }

    var discoverMoviesCallCount: Int {
        withLock { $0.discoverMoviesCallCount }
    }

    var personTVCreditsIDs: [Person.ID] {
        withLock { $0.personTVCreditsIDs }
    }

}
