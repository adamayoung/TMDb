//
//  LiveNaturalLanguageSearchDataSource.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A ``NaturalLanguageSearchDataSource`` backed by the concrete TMDb services.
///
/// This adapter has no dependency on Foundation Models, so it builds on every
/// platform. Each service is invoked with default parameters, so the client's
/// configured default language and country apply.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
struct LiveNaturalLanguageSearchDataSource: NaturalLanguageSearchDataSource {

    private let discover: any DiscoverService
    private let search: any SearchService
    private let genres: any GenreService
    private let movies: any MovieService
    private let tvSeries: any TVSeriesService
    private let people: any PersonService
    private let trending: any TrendingService
    private let collections: any CollectionService

    init(
        discover: any DiscoverService,
        search: any SearchService,
        genres: any GenreService,
        movies: any MovieService,
        tvSeries: any TVSeriesService,
        people: any PersonService,
        trending: any TrendingService,
        collections: any CollectionService
    ) {
        self.discover = discover
        self.search = search
        self.genres = genres
        self.movies = movies
        self.tvSeries = tvSeries
        self.people = people
        self.trending = trending
        self.collections = collections
    }

    func movieGenres() async throws -> [Genre] {
        try await genres.movieGenres()
    }

    func tvSeriesGenres() async throws -> [Genre] {
        try await genres.tvSeriesGenres()
    }

    func discoverMovies(
        filter: DiscoverMovieFilter,
        sortedBy: MovieSort?,
        page: Int?
    ) async throws -> [MovieListItem] {
        try await discover.movies(filter: filter, sortedBy: sortedBy, page: page).results
    }

    func discoverTVSeries(
        filter: DiscoverTVSeriesFilter,
        sortedBy: TVSeriesSort?,
        page: Int?
    ) async throws -> [TVSeriesListItem] {
        try await discover.tvSeries(filter: filter, sortedBy: sortedBy, page: page).results
    }

    func searchMovies(query: String) async throws -> [MovieListItem] {
        try await search.searchMovies(query: query).results
    }

    func searchTVSeries(query: String) async throws -> [TVSeriesListItem] {
        try await search.searchTVSeries(query: query).results
    }

    func searchPeople(query: String) async throws -> [PersonListItem] {
        try await search.searchPeople(query: query).results
    }

    func searchCompanies(query: String) async throws -> [ProductionCompany] {
        try await search.searchCompanies(query: query).results
    }

    func searchCollections(query: String) async throws -> [CollectionListItem] {
        try await search.searchCollections(query: query).results
    }

    func movies(inCollection id: Collection.ID) async throws -> [MovieListItem] {
        do {
            return try await collections.details(forCollection: id, language: nil).parts
        } catch .notFound {
            // Search can list a collection for a while after TMDb deletes it.
            return []
        }
    }

    func searchAll(
        query: String
    ) async throws -> (movies: [MovieListItem], tvSeries: [TVSeriesListItem], people: [PersonListItem]) {
        // Use the typed search endpoints so full list items (not Media items) are
        // returned, and so adult content is never included.
        async let movieResults = search.searchMovies(query: query)
        async let tvResults = search.searchTVSeries(query: query)
        async let peopleResults = search.searchPeople(query: query)
        return try await (
            movieResults.results,
            tvResults.results,
            peopleResults.results
        )
    }

    func recommendedMovies(forMovie id: Movie.ID, page: Int) async throws -> [MovieListItem] {
        try await movies.recommendations(forMovie: id, page: page).results
    }

    func recommendedTVSeries(forTVSeries id: TVSeries.ID, page: Int) async throws -> [TVSeriesListItem] {
        try await tvSeries.recommendations(forTVSeries: id, page: page).results
    }

    func traits(ofMovie id: Movie.ID) async throws -> TitleTraits {
        let details = try await movies.details(forMovie: id, appending: .keywords)
        return TitleTraits(
            genreIDs: (details.movie.genres ?? []).map(\.id),
            keywordIDs: (details.keywords ?? []).map(\.id)
        )
    }

    func traits(ofTVSeries id: TVSeries.ID) async throws -> TitleTraits {
        let details = try await tvSeries.details(forTVSeries: id, appending: .keywords)
        return TitleTraits(
            genreIDs: (details.tvSeries.genres ?? []).map(\.id),
            keywordIDs: (details.keywords ?? []).map(\.id)
        )
    }

    func tvSeriesCredits(forPerson id: Person.ID) async throws -> PersonTVSeries {
        let credits = try await people.tvSeriesCredits(forPerson: id)
        return PersonTVSeries(
            cast: Self.rankedByEpisodes(credits.cast.map { ($0.episodeCount, Self.listItem($0)) }),
            crew: Self.rankedByEpisodes(credits.crew.map { ($0.episodeCount, Self.listItem($0)) })
        )
    }

    /// Ranks by episode count first: a regular role (Breaking Bad, 62 eps) is far
    /// more relevant to "shows X is in" than a one-off guest spot on a hugely
    /// popular show (The Simpsons). Popularity breaks ties.
    private static func rankedByEpisodes(_ credits: [(episodes: Int?, series: TVSeriesListItem)])
    -> [TVSeriesListItem] {
        credits
            .sorted { lhs, rhs in
                let lhsEpisodes = lhs.episodes ?? 0
                let rhsEpisodes = rhs.episodes ?? 0
                if lhsEpisodes != rhsEpisodes {
                    return lhsEpisodes > rhsEpisodes
                }
                return (lhs.series.popularity ?? 0) > (rhs.series.popularity ?? 0)
            }
            .map(\.series)
    }

    private static func listItem(_ credit: TVSeriesCastCredit) -> TVSeriesListItem {
        TVSeriesListItem(
            id: credit.id,
            name: credit.name,
            originalName: credit.originalName,
            originalLanguage: credit.originalLanguage,
            overview: credit.overview,
            genreIDs: credit.genreIDs,
            firstAirDate: credit.firstAirDate,
            originCountries: credit.originCountries,
            posterPath: credit.posterPath,
            backdropPath: credit.backdropPath,
            popularity: credit.popularity,
            voteAverage: credit.voteAverage,
            voteCount: credit.voteCount,
            isAdultOnly: credit.isAdultOnly
        )
    }

    private static func listItem(_ credit: TVSeriesCrewCredit) -> TVSeriesListItem {
        TVSeriesListItem(
            id: credit.id,
            name: credit.name,
            originalName: credit.originalName,
            originalLanguage: credit.originalLanguage,
            overview: credit.overview,
            genreIDs: credit.genreIDs,
            firstAirDate: credit.firstAirDate,
            originCountries: credit.originCountries,
            posterPath: credit.posterPath,
            backdropPath: credit.backdropPath,
            popularity: credit.popularity,
            voteAverage: credit.voteAverage,
            voteCount: credit.voteCount,
            isAdultOnly: credit.isAdultOnly
        )
    }

    func movieCrewCredits(forPerson id: Person.ID) async throws -> [MovieCrewCredit] {
        try await people.movieCredits(forPerson: id).crew
    }

    func movieIDs(withCastMember id: Person.ID) async throws -> Set<Movie.ID> {
        try await Set(people.movieCredits(forPerson: id).cast.map(\.id))
    }

    func runtime(ofMovie id: Movie.ID) async throws -> Duration? {
        do {
            return try await movies.details(forMovie: id).runtime
        } catch .notFound {
            // Discover can list a movie for a while after TMDb deletes it.
            return nil
        }
    }

    func movieCredits(forMovie id: Movie.ID) async throws -> ShowCredits {
        try await movies.credits(forMovie: id)
    }

    func tvSeriesCredits(forTVSeries id: TVSeries.ID) async throws -> ShowCredits {
        // TMDb's plain credits for a series are its latest season's, which leaves
        // out anyone who has left and every episode's director and writer.
        try await ShowCredits(tvSeries.aggregateCredits(forTVSeries: id))
    }

    func creators(ofTVSeries id: TVSeries.ID) async throws -> [Creator] {
        try await tvSeries.details(forTVSeries: id).createdBy ?? []
    }

    func curatedMovies(_ listKind: SearchPlan.ListKind) async throws -> [MovieListItem] {
        switch listKind.kind {
        case .trending: try await trending.movies().results
        case .trendingThisWeek: try await trending.movies(inTimeWindow: .week).results
        case .popular: try await movies.popular().results
        case .topRated: try await movies.topRated().results
        case .nowPlaying, .airingToday: try await movies.nowPlaying().results
        case .upcoming: try await movies.upcoming().results
        }
    }

    func curatedTVSeries(_ listKind: SearchPlan.ListKind) async throws -> [TVSeriesListItem] {
        switch listKind.kind {
        case .trending: try await trending.tvSeries().results
        case .trendingThisWeek: try await trending.tvSeries(inTimeWindow: .week).results
        case .popular: try await tvSeries.popular().results
        case .topRated: try await tvSeries.topRated().results
        case .airingToday: try await tvSeries.airingToday().results
        case .nowPlaying, .upcoming: try await tvSeries.onTheAir().results
        }
    }

    func trendingPeople(inTimeWindow timeWindow: TrendingTimeWindowFilterType) async throws -> [PersonListItem] {
        try await trending.people(inTimeWindow: timeWindow).results
    }

    func popularPeople() async throws -> [PersonListItem] {
        try await people.popular().results
    }

}
