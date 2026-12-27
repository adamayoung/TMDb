//
//  DatedMoviePageableList.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a pageable list of movies released within a range of dates.
///
public struct DatedMoviePageableList: Codable, Equatable, Hashable, Sendable {

    ///
    /// The same page of movies without its release dates.
    ///
    public let pageableList: MoviePageableList

    ///
    /// The range of release dates TMDb used to choose the movies.
    ///
    public let dates: ReleaseDateRange

    ///
    /// Page number.
    ///
    public var page: Int {
        pageableList.page
    }

    ///
    /// Movies for this page of the list.
    ///
    public var results: [MovieListItem] {
        pageableList.results
    }

    ///
    /// Total results.
    ///
    public var totalResults: Int {
        pageableList.totalResults
    }

    ///
    /// Total pages.
    ///
    public var totalPages: Int {
        pageableList.totalPages
    }

    ///
    /// Creates a dated movie pageable list object.
    ///
    /// - Parameters:
    ///    - page: Page number.
    ///    - results: Movies for this page of the list.
    ///    - totalResults: Total results.
    ///    - totalPages: Total pages.
    ///    - dates: The range of release dates TMDb used to choose the movies.
    ///
    public init(
        page: Int? = nil,
        results: [MovieListItem],
        totalResults: Int? = nil,
        totalPages: Int? = nil,
        dates: ReleaseDateRange
    ) {
        self.pageableList = MoviePageableList(
            page: page,
            results: results,
            totalResults: totalResults,
            totalPages: totalPages
        )
        self.dates = dates
    }

}

public extension DatedMoviePageableList {

    private enum CodingKeys: String, CodingKey {
        case dates
    }

    ///
    /// Creates a dated movie pageable list object by decoding from the given decoder.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: An error if reading from the decoder fails, or if the data is
    ///   corrupted or otherwise invalid.
    ///
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.pageableList = try MoviePageableList(from: decoder)
        self.dates = try container.decode(ReleaseDateRange.self, forKey: .dates)
    }

    ///
    /// Encodes this list into the given encoder, in the shape TMDb sends it.
    ///
    /// - Parameter encoder: The encoder to write data to.
    ///
    /// - Throws: An error if any values are invalid for the given encoder's format.
    ///
    func encode(to encoder: any Encoder) throws {
        try pageableList.encode(to: encoder)

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dates, forKey: .dates)
    }

}
