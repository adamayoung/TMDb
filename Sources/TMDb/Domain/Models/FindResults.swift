//
//  FindResults.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the results of a find by external ID query.
///
/// `/find` returns list-item-shaped rows, so movies, TV series and people use the
/// same ``MovieListItem``, ``TVSeriesListItem`` and ``PersonListItem`` types as
/// search, discover and every other list surface. Fetch the details of a result
/// by its identifier when you need more than a list item carries.
///
public struct FindResults: Codable, Equatable, Hashable, Sendable {

    ///
    /// Movies matching the external ID.
    ///
    public let movies: [MovieListItem]

    ///
    /// TV series matching the external ID.
    ///
    public let tvSeries: [TVSeriesListItem]

    ///
    /// People matching the external ID.
    ///
    public let people: [PersonListItem]

    ///
    /// TV seasons matching the external ID.
    ///
    public let tvSeasons: [TVSeason]

    ///
    /// TV episodes matching the external ID.
    ///
    public let tvEpisodes: [TVEpisode]

    ///
    /// Creates a find results object.
    ///
    /// - Parameters:
    ///   - movies: Movies matching the external ID.
    ///   - tvSeries: TV series matching the external ID.
    ///   - people: People matching the external ID.
    ///   - tvSeasons: TV seasons matching the external ID.
    ///   - tvEpisodes: TV episodes matching the external ID.
    ///
    public init(
        movies: [MovieListItem] = [],
        tvSeries: [TVSeriesListItem] = [],
        people: [PersonListItem] = [],
        tvSeasons: [TVSeason] = [],
        tvEpisodes: [TVEpisode] = []
    ) {
        self.movies = movies
        self.tvSeries = tvSeries
        self.people = people
        self.tvSeasons = tvSeasons
        self.tvEpisodes = tvEpisodes
    }

}

extension FindResults {

    private enum CodingKeys: String, CodingKey {
        case movies = "movieResults"
        case tvSeries = "tvResults"
        case people = "personResults"
        case tvSeasons = "tvSeasonResults"
        case tvEpisodes = "tvEpisodeResults"
    }

}
