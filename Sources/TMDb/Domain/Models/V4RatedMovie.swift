//
//  V4RatedMovie.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a movie a user has rated, with their rating.
///
/// TMDb sends the movie's list fields and its `account_rating` side by side in
/// one object; this keeps them apart, so the movie is the same
/// ``MovieListItem`` every other movie list returns.
///
public struct V4RatedMovie: Codable, Identifiable, Equatable, Hashable, Sendable {

    ///
    /// The movie's identifier.
    ///
    public var id: MovieListItem.ID {
        movie.id
    }

    ///
    /// The rated movie.
    ///
    public let movie: MovieListItem

    ///
    /// The user's rating of the movie.
    ///
    public let rating: V4AccountRating

    ///
    /// Creates a rated movie object.
    ///
    /// - Parameters:
    ///    - movie: The rated movie.
    ///    - rating: The user's rating of the movie.
    ///
    public init(movie: MovieListItem, rating: V4AccountRating) {
        self.movie = movie
        self.rating = rating
    }

}

public extension V4RatedMovie {

    private enum CodingKeys: String, CodingKey {
        case accountRating
    }

    ///
    /// Creates a new instance by decoding from the given decoder.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError` if the movie or its `account_rating` cannot
    ///   be decoded.
    ///
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.movie = try MovieListItem(from: decoder)
        self.rating = try container.decode(V4AccountRating.self, forKey: .accountRating)
    }

    ///
    /// Encodes this value into the given encoder.
    ///
    /// - Parameter encoder: The encoder to write data to.
    ///
    /// - Throws: `EncodingError` if the value cannot be encoded.
    ///
    func encode(to encoder: Encoder) throws {
        try movie.encode(to: encoder)

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rating, forKey: .accountRating)
    }

}
