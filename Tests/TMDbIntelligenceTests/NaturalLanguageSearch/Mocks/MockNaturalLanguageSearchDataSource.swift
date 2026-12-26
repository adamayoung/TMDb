//
//  MockNaturalLanguageSearchDataSource.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

///
/// A `NaturalLanguageSearchDataSource` double with configurable results and
/// captured inputs.
///
/// State is `NSLock`-guarded, so one instance is safe to drive from the
/// executor's concurrent fan-out.
///
final class MockNaturalLanguageSearchDataSource: NaturalLanguageSearchDataSource, @unchecked Sendable {

    typealias SearchAllResult = (movies: [MovieListItem], tvSeries: [TVSeriesListItem], people: [PersonListItem])

    private let lock = NSLock()
    private var storage = Storage()

    struct Storage {
        var movieGenresResult: [Genre] = []
        var tvSeriesGenresResult: [Genre] = []
        var discoverMoviesResult: [MovieListItem] = []
        var discoverTVSeriesResult: [TVSeriesListItem] = []
        var searchMoviesResult: [MovieListItem] = []
        var searchTVSeriesResult: [TVSeriesListItem] = []
        var searchPeopleResult: [PersonListItem] = []
        var searchCompaniesResult: [ProductionCompany] = []
        var searchAllResult: SearchAllResult = ([], [], [])
        var recommendedMoviesResult: [MovieListItem] = []
        var recommendedTVSeriesResult: [TVSeriesListItem] = []
        var movieCreditsResult = ShowCredits(id: 0, cast: [], crew: [])
        var tvSeriesCreditsResult = ShowCredits(id: 0, cast: [], crew: [])
        var curatedMoviesResult: [MovieListItem] = []
        var curatedTVSeriesResult: [TVSeriesListItem] = []
        var trendingPeopleResult: [PersonListItem] = []
        var popularPeopleResult: [PersonListItem] = []
        var personTVCreditsResult: [TVSeriesListItem] = []
        var personTVCrewCreditsResult: [TVSeriesListItem] = []
        var searchPeopleHandler: (@Sendable (String) -> [PersonListItem])?
        var searchTVSeriesQueries: [String] = []
        var curatedMoviesError: (any Error)?
        var searchAllError: (any Error)?
        var discoverMoviesHandler: (@Sendable (DiscoverMovieFilter) -> [MovieListItem])?
        var searchMoviesHandler: (@Sendable (String) -> [MovieListItem])?
        var movieRuntimes: [Movie.ID: Duration] = [:]
        var movieRuntimeIDs: [Movie.ID] = []
        var movieFilters: [DiscoverMovieFilter] = []
        var lastTVFilter: DiscoverTVSeriesFilter?
        var lastCuratedMovieKind: SearchPlan.ListKind?
        var lastCuratedTVKind: SearchPlan.ListKind?
        var lastTrendingPeopleWindow: TrendingTimeWindowFilterType?
        var searchMoviesQueries: [String] = []
        var movieCreditsIDs: [Movie.ID] = []
        var recommendedMoviesIDs: [Movie.ID] = []
        var recommendedMoviesPages: [Int: [MovieListItem]]?
        var recommendedMoviesPageNumbers: [Int] = []
        var recommendedTVSeriesIDs: [TVSeries.ID] = []
        var traitsResult = TitleTraits(genreIDs: [], keywordIDs: [])
        var movieTraitsIDs: [Movie.ID] = []
        var tvSeriesTraitsIDs: [TVSeries.ID] = []
        var lastMovieSort: MovieSort?
        var lastTVSort: TVSeriesSort?
        var tvFilters: [DiscoverTVSeriesFilter] = []
        var discoverMoviesPages: [Int: [MovieListItem]]?
        var discoverTVSeriesHandler: (@Sendable (DiscoverTVSeriesFilter, Int) -> [TVSeriesListItem])?
        var searchPeopleQueries: [String] = []
        var searchCompaniesQueries: [String] = []
        var searchAllQueries: [String] = []
        var discoverMoviesCallCount = 0
        var discoverMoviesSorts: [MovieSort?] = []
        var personTVCreditsIDs: [Person.ID] = []
        var personMovieCredits = PersonMovieCredits()
        var creatorsResult: [Creator] = []
        var creatorsIDs: [TVSeries.ID] = []
        var searchCollectionsResult: [CollectionListItem] = []
        var collectionMovies: [Collection.ID: [MovieListItem]] = [:]
        var searchCollectionsQueries: [String] = []
        var collectionIDs: [Collection.ID] = []
    }

    func withLock<R>(_ body: (inout Storage) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&storage)
    }

}

// MARK: - Configurable return values

extension MockNaturalLanguageSearchDataSource {

    var movieGenresResult: [Genre] {
        get { withLock { $0.movieGenresResult } }
        set { withLock { $0.movieGenresResult = newValue } }
    }

    var tvSeriesGenresResult: [Genre] {
        get { withLock { $0.tvSeriesGenresResult } }
        set { withLock { $0.tvSeriesGenresResult = newValue } }
    }

    var discoverMoviesResult: [MovieListItem] {
        get { withLock { $0.discoverMoviesResult } }
        set { withLock { $0.discoverMoviesResult = newValue } }
    }

    var discoverTVSeriesResult: [TVSeriesListItem] {
        get { withLock { $0.discoverTVSeriesResult } }
        set { withLock { $0.discoverTVSeriesResult = newValue } }
    }

    var searchMoviesResult: [MovieListItem] {
        get { withLock { $0.searchMoviesResult } }
        set { withLock { $0.searchMoviesResult = newValue } }
    }

    var searchTVSeriesResult: [TVSeriesListItem] {
        get { withLock { $0.searchTVSeriesResult } }
        set { withLock { $0.searchTVSeriesResult = newValue } }
    }

    var searchPeopleResult: [PersonListItem] {
        get { withLock { $0.searchPeopleResult } }
        set { withLock { $0.searchPeopleResult = newValue } }
    }

    var searchCompaniesResult: [ProductionCompany] {
        get { withLock { $0.searchCompaniesResult } }
        set { withLock { $0.searchCompaniesResult = newValue } }
    }

    var searchAllResult: SearchAllResult {
        get { withLock { $0.searchAllResult } }
        set { withLock { $0.searchAllResult = newValue } }
    }

    var recommendedMoviesResult: [MovieListItem] {
        get { withLock { $0.recommendedMoviesResult } }
        set { withLock { $0.recommendedMoviesResult = newValue } }
    }

    var recommendedTVSeriesResult: [TVSeriesListItem] {
        get { withLock { $0.recommendedTVSeriesResult } }
        set { withLock { $0.recommendedTVSeriesResult = newValue } }
    }

    var movieCreditsResult: ShowCredits {
        get { withLock { $0.movieCreditsResult } }
        set { withLock { $0.movieCreditsResult = newValue } }
    }

    var curatedMoviesResult: [MovieListItem] {
        get { withLock { $0.curatedMoviesResult } }
        set { withLock { $0.curatedMoviesResult = newValue } }
    }

    var curatedTVSeriesResult: [TVSeriesListItem] {
        get { withLock { $0.curatedTVSeriesResult } }
        set { withLock { $0.curatedTVSeriesResult = newValue } }
    }

    var trendingPeopleResult: [PersonListItem] {
        get { withLock { $0.trendingPeopleResult } }
        set { withLock { $0.trendingPeopleResult = newValue } }
    }

    var popularPeopleResult: [PersonListItem] {
        get { withLock { $0.popularPeopleResult } }
        set { withLock { $0.popularPeopleResult = newValue } }
    }

    var personTVCreditsResult: [TVSeriesListItem] {
        get { withLock { $0.personTVCreditsResult } }
        set { withLock { $0.personTVCreditsResult = newValue } }
    }

    var personTVCrewCreditsResult: [TVSeriesListItem] {
        get { withLock { $0.personTVCrewCreditsResult } }
        set { withLock { $0.personTVCrewCreditsResult = newValue } }
    }

    var searchPeopleHandler: (@Sendable (String) -> [PersonListItem])? {
        get { withLock { $0.searchPeopleHandler } }
        set { withLock { $0.searchPeopleHandler = newValue } }
    }

    /// Thrown from `curatedMovies(_:)`, for exercising failures raised by plan
    /// *execution* rather than by planning.
    var curatedMoviesError: (any Error)? {
        get { withLock { $0.curatedMoviesError } }
        set { withLock { $0.curatedMoviesError = newValue } }
    }

    /// Thrown from `searchAll(query:)`, for exercising failures raised by the
    /// literal-search fallback.
    ///
    /// One mock instance backs both the executor and the fallback, so this also
    /// fires on the `find` execution path — distinguish the two by whether
    /// `MockSearchPlanGenerator.planError` is set.
    var searchAllError: (any Error)? {
        get { withLock { $0.searchAllError } }
        set { withLock { $0.searchAllError = newValue } }
    }

    /// When set, supplies `discoverMovies` results per filter instead of
    /// `discoverMoviesResult`.
    var discoverMoviesHandler: (@Sendable (DiscoverMovieFilter) -> [MovieListItem])? {
        get { withLock { $0.discoverMoviesHandler } }
        set { withLock { $0.discoverMoviesHandler = newValue } }
    }

    var movieRuntimes: [Movie.ID: Duration] {
        get { withLock { $0.movieRuntimes } }
        set { withLock { $0.movieRuntimes = newValue } }
    }

    var searchMoviesHandler: (@Sendable (String) -> [MovieListItem])? {
        get { withLock { $0.searchMoviesHandler } }
        set { withLock { $0.searchMoviesHandler = newValue } }
    }

}

// MARK: - NaturalLanguageSearchDataSource

extension MockNaturalLanguageSearchDataSource {

    func movieGenres() async throws -> [Genre] {
        movieGenresResult
    }

    func tvSeriesGenres() async throws -> [Genre] {
        tvSeriesGenresResult
    }

    func discoverMovies(filter: DiscoverMovieFilter, sortedBy: MovieSort?, page: Int?) async throws -> [MovieListItem] {
        let (handler, result) = withLock { storage in
            storage.movieFilters.append(filter)
            storage.lastMovieSort = sortedBy
            storage.discoverMoviesCallCount += 1
            storage.discoverMoviesSorts.append(sortedBy)
            storage.personMovieCredits.discoverPageNumbers.append(page ?? 1)
            return (
                storage.discoverMoviesHandler,
                storage.discoverMoviesPages.map { $0[page ?? 1] ?? [] } ?? storage.discoverMoviesResult
            )
        }

        return handler?(filter) ?? result
    }

    func discoverTVSeries(
        filter: DiscoverTVSeriesFilter,
        sortedBy: TVSeriesSort?,
        page: Int?
    ) async throws -> [TVSeriesListItem] {
        withLock { storage in
            storage.lastTVFilter = filter
            storage.lastTVSort = sortedBy
            storage.tvFilters.append(filter)
            if let handler = storage.discoverTVSeriesHandler {
                return handler(filter, page ?? 1)
            }
            return storage.discoverTVSeriesResult
        }
    }

    func searchMovies(query: String) async throws -> [MovieListItem] {
        let (handler, result) = withLock { storage in
            storage.searchMoviesQueries.append(query)
            return (storage.searchMoviesHandler, storage.searchMoviesResult)
        }

        return handler?(query) ?? result
    }

    func searchTVSeries(query: String) async throws -> [TVSeriesListItem] {
        withLock { $0.searchTVSeriesQueries.append(query) }
        return searchTVSeriesResult
    }

    func searchPeople(query: String) async throws -> [PersonListItem] {
        let (handler, result) = withLock { storage in
            storage.searchPeopleQueries.append(query)
            return (storage.searchPeopleHandler, storage.searchPeopleResult)
        }

        return handler?(query) ?? result
    }

    func searchCompanies(query: String) async throws -> [ProductionCompany] {
        withLock { storage in
            storage.searchCompaniesQueries.append(query)
            return storage.searchCompaniesResult
        }
    }

    func searchAll(query: String) async throws -> SearchAllResult {
        // Recorded before throwing, so a test can prove the fallback was
        // attempted and then failed.
        let (error, result) = withLock { storage in
            storage.searchAllQueries.append(query)
            return (storage.searchAllError, storage.searchAllResult)
        }

        if let error {
            throw error
        }
        return result
    }

    func recommendedMovies(forMovie id: Movie.ID, page: Int) async throws -> [MovieListItem] {
        withLock { storage in
            storage.recommendedMoviesIDs.append(id)
            storage.recommendedMoviesPageNumbers.append(page)
            return storage.recommendedMoviesPages.map { $0[page] ?? [] }
                ?? (page == 1 ? storage.recommendedMoviesResult : [])
        }
    }

    func recommendedTVSeries(forTVSeries id: TVSeries.ID, page: Int) async throws -> [TVSeriesListItem] {
        withLock { storage in
            storage.recommendedTVSeriesIDs.append(id)
            return page == 1 ? storage.recommendedTVSeriesResult : []
        }
    }

    func traits(ofMovie id: Movie.ID) async throws -> TitleTraits {
        withLock { storage in
            storage.movieTraitsIDs.append(id)
            return storage.traitsResult
        }
    }

    func traits(ofTVSeries id: TVSeries.ID) async throws -> TitleTraits {
        withLock { storage in
            storage.tvSeriesTraitsIDs.append(id)
            return storage.traitsResult
        }
    }

    func tvSeriesCredits(forPerson id: Person.ID) async throws -> PersonTVSeries {
        withLock { storage in
            storage.personTVCreditsIDs.append(id)
            return PersonTVSeries(cast: storage.personTVCreditsResult, crew: storage.personTVCrewCreditsResult)
        }
    }

    func runtime(ofMovie id: Movie.ID) async throws -> Duration? {
        withLock { storage in
            storage.movieRuntimeIDs.append(id)
            return storage.movieRuntimes[id]
        }
    }

    func movieCredits(forMovie id: Movie.ID) async throws -> ShowCredits {
        withLock { storage in
            storage.movieCreditsIDs.append(id)
            return storage.movieCreditsResult
        }
    }

    func tvSeriesCredits(forTVSeries id: TVSeries.ID) async throws -> ShowCredits {
        tvSeriesCreditsResult
    }

    func curatedMovies(_ kind: SearchPlan.ListKind) async throws -> [MovieListItem] {
        let (error, result) = withLock { storage in
            storage.lastCuratedMovieKind = kind
            return (storage.curatedMoviesError, storage.curatedMoviesResult)
        }

        if let error {
            throw error
        }
        return result
    }

    func curatedTVSeries(_ kind: SearchPlan.ListKind) async throws -> [TVSeriesListItem] {
        withLock { storage in
            storage.lastCuratedTVKind = kind
            return storage.curatedTVSeriesResult
        }
    }

    func trendingPeople(inTimeWindow timeWindow: TrendingTimeWindowFilterType) async throws -> [PersonListItem] {
        withLock { $0.lastTrendingPeopleWindow = timeWindow }
        return trendingPeopleResult
    }

    func popularPeople() async throws -> [PersonListItem] {
        popularPeopleResult
    }

}
