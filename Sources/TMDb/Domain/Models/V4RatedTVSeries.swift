//
//  V4RatedTVSeries.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a TV series a user has rated, with their rating.
///
/// TMDb sends the series' list fields and its `account_rating` side by side in
/// one object; this keeps them apart, so the series is the same
/// ``TVSeriesListItem`` every other TV series list returns.
///
public struct V4RatedTVSeries: Codable, Identifiable, Equatable, Hashable, Sendable {

    ///
    /// The TV series' identifier.
    ///
    public var id: TVSeriesListItem.ID {
        tvSeries.id
    }

    ///
    /// The rated TV series.
    ///
    public let tvSeries: TVSeriesListItem

    ///
    /// The user's rating of the TV series.
    ///
    public let rating: V4AccountRating

    ///
    /// Creates a rated TV series object.
    ///
    /// - Parameters:
    ///    - tvSeries: The rated TV series.
    ///    - rating: The user's rating of the TV series.
    ///
    public init(tvSeries: TVSeriesListItem, rating: V4AccountRating) {
        self.tvSeries = tvSeries
        self.rating = rating
    }

}

public extension V4RatedTVSeries {

    private enum CodingKeys: String, CodingKey {
        case accountRating
    }

    ///
    /// Creates a new instance by decoding from the given decoder.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError` if the series or its `account_rating` cannot
    ///   be decoded.
    ///
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.tvSeries = try TVSeriesListItem(from: decoder)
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
        try tvSeries.encode(to: encoder)

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rating, forKey: .accountRating)
    }

}
