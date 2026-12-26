//
//  NaturalLanguageSearchDataSource.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// A narrow facade over the TMDb services used by ``SearchPlanExecutor``.
///
/// This protocol exists so the executor can be tested deterministically without
/// the networking stack and without the on-device language model. A live
/// implementation adapts the concrete TMDb services; tests provide a mock.
///
protocol NaturalLanguageSearchDataSource: Sendable {

    /// The official movie genres.
    func movieGenres() async throws -> [Genre]

    /// The official TV series genres.
    func tvSeriesGenres() async throws -> [Genre]

    /// Discovers movies matching a filter.
    func discoverMovies(
        filter: DiscoverMovieFilter,
        sortedBy: MovieSort?,
        page: Int?
    ) async throws -> [MovieListItem]

    /// Discovers TV series matching a filter.
    func discoverTVSeries(
        filter: DiscoverTVSeriesFilter,
        sortedBy: TVSeriesSort?,
        page: Int?
    ) async throws -> [TVSeriesListItem]

    /// Searches for movies by title.
    func searchMovies(query: String) async throws -> [MovieListItem]

    /// Searches for TV series by title.
    func searchTVSeries(query: String) async throws -> [TVSeriesListItem]

    /// Searches for people by name.
    func searchPeople(query: String) async throws -> [PersonListItem]

    /// Searches for companies by name.
    func searchCompanies(query: String) async throws -> [ProductionCompany]

    /// Searches for collections, which are series of films, by name.
    func searchCollections(query: String) async throws -> [CollectionListItem]

    /// The films in a collection.
    func movies(inCollection id: Collection.ID) async throws -> [MovieListItem]

    /// Searches across movies, TV series, and people (literal fallback).
    func searchAll(
        query: String
    ) async throws -> (movies: [MovieListItem], tvSeries: [TVSeriesListItem], people: [PersonListItem])

    /// Recommended movies for a movie (TMDb's "recommendations", which are higher
    /// relevance than the keyword-based "similar" endpoint).
    func recommendedMovies(forMovie id: Movie.ID, page: Int) async throws -> [MovieListItem]

    /// Recommended TV series for a TV series.
    func recommendedTVSeries(forTVSeries id: TVSeries.ID, page: Int) async throws -> [TVSeriesListItem]

    /// The genres and keywords of a movie.
    func traits(ofMovie id: Movie.ID) async throws -> TitleTraits

    /// The genres and keywords of a TV series.
    func traits(ofTVSeries id: TVSeries.ID) async throws -> TitleTraits

    /// The TV series a person appears in and those they have a crew credit on,
    /// each with the most episodes first. Used for "by person" TV queries, since
    /// TMDb's discover/tv cannot filter by person.
    func tvSeriesCredits(forPerson id: Person.ID) async throws -> PersonTVSeries

    /// The crew credits a person has on movies, one for each job they did.
    func movieCrewCredits(forPerson id: Person.ID) async throws -> [MovieCrewCredit]

    /// The movies a person is in the cast of.
    func movieIDs(withCastMember id: Person.ID) async throws -> Set<Movie.ID>

    /// The credits for a movie.
    func movieCredits(forMovie id: Movie.ID) async throws -> ShowCredits

    /// The credits for a TV series across all of its seasons: the cast with the
    /// most episodes first, and the crew in each job with the most episodes first.
    func tvSeriesCredits(forTVSeries id: TVSeries.ID) async throws -> ShowCredits

    /// The people TMDb lists as a TV series' creators. They are not in its credits.
    func creators(ofTVSeries id: TVSeries.ID) async throws -> [Creator]

    /// A curated movie list.
    func curatedMovies(_ kind: SearchPlan.ListKind) async throws -> [MovieListItem]

    /// A curated TV series list.
    func curatedTVSeries(_ kind: SearchPlan.ListKind) async throws -> [TVSeriesListItem]

    /// Trending people.
    func trendingPeople(inTimeWindow timeWindow: TrendingTimeWindowFilterType) async throws -> [PersonListItem]

    /// A movie's own runtime, or nil when TMDb does not know it.
    func runtime(ofMovie id: Movie.ID) async throws -> Duration?

    /// Popular people.
    func popularPeople() async throws -> [PersonListItem]

}

extension NaturalLanguageSearchDataSource {

    /// Discovers the first page of movies matching a filter.
    func discoverMovies(filter: DiscoverMovieFilter, sortedBy: MovieSort?) async throws -> [MovieListItem] {
        try await discoverMovies(filter: filter, sortedBy: sortedBy, page: nil)
    }

    /// Discovers the first page of TV series matching a filter.
    func discoverTVSeries(
        filter: DiscoverTVSeriesFilter,
        sortedBy: TVSeriesSort?
    ) async throws -> [TVSeriesListItem] {
        try await discoverTVSeries(filter: filter, sortedBy: sortedBy, page: nil)
    }

}
