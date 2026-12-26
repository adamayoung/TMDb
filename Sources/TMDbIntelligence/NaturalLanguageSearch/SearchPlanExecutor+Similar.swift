//
//  SearchPlanExecutor+Similar.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// What a title is about, used to find titles like it.
struct TitleTraits: Equatable {

    let genreIDs: [Genre.ID]
    let keywordIDs: [Keyword.ID]

}

/// A discover result or search result that lists its genres.
protocol GenreListed: Identifiable, Sendable {
    var genreIDs: [Genre.ID] { get }
}

extension MovieListItem: GenreListed {}
extension TVSeriesListItem: GenreListed {}

// MARK: - Similar

extension SearchPlanExecutor {

    /// How many pages of 20 are read when the first cannot be used as it is.
    private static let similarPageLimit = 3

    /// Finds titles like the plan's title.
    ///
    /// The plan's media type is the kind to return. The title is looked up among
    /// movies and TV series alike, because "shows like Inception" names a movie.
    func executeSimilar(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let bounds = plan.date.map(yearBounds(for:))

        guard let title = plan.title,
              let show = try await resolveShow(
                  title: title,
                  mediaType: plan.titleMediaType,
                  preferring: plan.mediaType
              )
        else {
            return NaturalLanguageSearchResult(interpretation: plan.title)
        }

        var movies: [MovieListItem] = []
        var tvSeries: [TVSeriesListItem] = []
        switch (show, plan.mediaType) {
        case (.movie(let id), .tv):
            tvSeries = try await tvSeriesSharing(dataSource.traits(ofMovie: id), bounds: bounds)
            degradations.append(.similarityApproximated)

        case (.tvSeries(let id), .movie):
            movies = try await moviesSharing(dataSource.traits(ofTVSeries: id), bounds: bounds)
            degradations.append(.similarityApproximated)

        case (.movie(let id), _):
            movies = try await recommendations(bounds: bounds, date: \.releaseDate) {
                try await dataSource.recommendedMovies(forMovie: id, page: $0)
            }

        case (.tvSeries(let id), _):
            tvSeries = try await recommendations(bounds: bounds, date: \.firstAirDate) {
                try await dataSource.recommendedTVSeries(forTVSeries: id, page: $0)
            }
        }

        movies = applyExclusions(movies, plan: plan, name: { $0.title }, into: &degradations)
        tvSeries = applyExclusions(tvSeries, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            movies: cap(movies),
            tvSeries: cap(tvSeries),
            degradations: degradations
        )
    }

    /// TMDb's recommendations cannot be filtered by date, so with one more pages are
    /// read until there are enough results.
    private func recommendations<Item: Identifiable>(
        bounds: (from: Int, to: Int)?,
        date: (Item) -> Date?,
        page: (Int) async throws -> [Item]
    ) async throws -> [Item] {
        var matching: [Item] = []
        for number in 1 ... (bounds == nil ? 1 : Self.similarPageLimit) {
            let items = try await page(number)
            matching = dedupe(matching + filterByYear(items, bounds: bounds, date: date))
            guard !items.isEmpty, matching.count < resultLimit else {
                break
            }
        }
        return matching
    }

}

// MARK: - Across movies and TV series

extension SearchPlanExecutor {

    private func moviesSharing(
        _ traits: TitleTraits,
        bounds: (from: Int, to: Int)?
    ) async throws -> [MovieListItem] {
        let dataSource = dataSource
        let years = bounds.map(primaryReleaseYear(for:))
        return try await titlesSharing(traits, mediaType: .movie) { genres, keywords, page in
            try await dataSource.discoverMovies(
                filter: DiscoverMovieFilter(
                    genres: genres,
                    primaryReleaseYear: years,
                    keywords: keywords,
                    includeAdult: false,
                    genresJoin: .or,
                    keywordsJoin: .or
                ),
                sortedBy: .voteCount(descending: true),
                page: page
            )
        }
    }

    private func tvSeriesSharing(
        _ traits: TitleTraits,
        bounds: (from: Int, to: Int)?
    ) async throws -> [TVSeriesListItem] {
        let dataSource = dataSource
        let from = bounds.flatMap { startOfYear($0.from) }
        let upTo = bounds.flatMap { endOfYear($0.to) }
        return try await titlesSharing(traits, mediaType: .tv) { genres, keywords, page in
            try await dataSource.discoverTVSeries(
                filter: DiscoverTVSeriesFilter(
                    genres: genres,
                    firstAirDateMin: from,
                    firstAirDateMax: upTo,
                    keywords: keywords,
                    includeAdult: false,
                    genresJoin: .or,
                    keywordsJoin: .or
                ),
                sortedBy: .voteCount(descending: true),
                page: page
            )
        }
    }

    /// Finds titles of one kind that share a genre and a keyword with a title of the
    /// other, or only a genre when none share both. Those sharing the most genres
    /// come first, and the best known first among those.
    private func titlesSharing<Item: GenreListed>(
        _ traits: TitleTraits,
        mediaType: SearchPlan.MediaType,
        discover: @escaping @Sendable ([Genre.ID]?, [Keyword.ID]?, Int) async throws -> [Item]
    ) async throws -> [Item] {
        let genreIDs = GenreLexicon.equivalents(of: traits.genreIDs, for: mediaType)
        let genres = genreIDs.isEmpty ? nil : genreIDs

        for keywords in [traits.keywordIDs, []] where genres != nil || !keywords.isEmpty {
            async let first = discover(genres, keywords.isEmpty ? nil : keywords, 1)
            async let second = discover(genres, keywords.isEmpty ? nil : keywords, 2)
            async let third = discover(genres, keywords.isEmpty ? nil : keywords, Self.similarPageLimit)
            let items = try await dedupe(first + second + third)
            guard items.isEmpty else {
                return items.enumerated()
                    .map { (item: $1, offset: $0, shared: GenreLexicon.sharedCount($1.genreIDs, traits.genreIDs)) }
                    .sorted { ($1.shared, $0.offset) < ($0.shared, $1.offset) }
                    .map(\.item)
            }
        }
        return []
    }

}
