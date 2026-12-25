//
//  MockNaturalLanguageSearchDataSource+Inspection.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - Similar titles

extension MockNaturalLanguageSearchDataSource {

    /// The genres and keywords given for every movie and TV series.
    var traitsResult: TitleTraits {
        get { withLock { $0.traitsResult } }
        set { withLock { $0.traitsResult = newValue } }
    }

    /// When set, supplies recommended movies by page instead of
    /// `recommendedMoviesResult`, which is only ever page 1.
    var recommendedMoviesPages: [Int: [MovieListItem]]? {
        get { withLock { $0.recommendedMoviesPages } }
        set { withLock { $0.recommendedMoviesPages = newValue } }
    }

    /// When set, supplies discovered movies by page instead of `discoverMoviesResult`.
    var discoverMoviesPages: [Int: [MovieListItem]]? {
        get { withLock { $0.discoverMoviesPages } }
        set { withLock { $0.discoverMoviesPages = newValue } }
    }

    /// When set, supplies `discoverTVSeries` results per filter and page instead of
    /// `discoverTVSeriesResult`.
    var discoverTVSeriesHandler: (@Sendable (DiscoverTVSeriesFilter, Int) -> [TVSeriesListItem])? {
        get { withLock { $0.discoverTVSeriesHandler } }
        set { withLock { $0.discoverTVSeriesHandler = newValue } }
    }

    var recommendedMoviesPageNumbers: [Int] {
        withLock { $0.recommendedMoviesPageNumbers }
    }

    var recommendedTVSeriesIDs: [TVSeries.ID] {
        withLock { $0.recommendedTVSeriesIDs }
    }

    var movieTraitsIDs: [Movie.ID] {
        withLock { $0.movieTraitsIDs }
    }

    var tvSeriesTraitsIDs: [TVSeries.ID] {
        withLock { $0.tvSeriesTraitsIDs }
    }

    var lastMovieSort: MovieSort? {
        withLock { $0.lastMovieSort }
    }

    var lastTVSort: TVSeriesSort? {
        withLock { $0.lastTVSort }
    }

    var tvFilters: [DiscoverTVSeriesFilter] {
        withLock { $0.tvFilters }
    }

}

// MARK: - Captured inputs

extension MockNaturalLanguageSearchDataSource {

    var lastMovieFilter: DiscoverMovieFilter? {
        withLock { $0.lastMovieFilter }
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

    var searchMoviesQueries: [String] {
        withLock { $0.searchMoviesQueries }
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

    var discoverMoviesCallCount: Int {
        withLock { $0.discoverMoviesCallCount }
    }

    var personTVCreditsIDs: [Person.ID] {
        withLock { $0.personTVCreditsIDs }
    }

}
