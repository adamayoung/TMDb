//
//  TVEpisodeAccountStates.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the authenticated user's account state for a TV episode.
///
/// TMDb only tracks a rating for an episode. Favorites and the watchlist apply to the whole TV series, so
/// read those with ``TVSeriesService/accountStates(forTVSeries:session:)``.
///
public struct TVEpisodeAccountStates: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// The TV episode identifier.
    ///
    public let id: Int

    ///
    /// The user's rating for the TV episode.
    ///
    /// `nil` if the TV episode has not been rated.
    ///
    public let rated: AccountStates.RatedValue?

    ///
    /// Creates a TV episode account states object.
    ///
    /// - Parameters:
    ///    - id: The TV episode identifier.
    ///    - rated: The user's rating for the TV episode.
    ///
    public init(id: Int, rated: AccountStates.RatedValue?) {
        self.id = id
        self.rated = rated
    }

    ///
    /// Creates a new instance by decoding from the given decoder.
    ///
    /// TMDb sends `false` as the rating of an episode that has not been rated, which decodes as `nil`.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError` if the data is not a valid TV episode account states object.
    ///
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        self.id = try container.decode(Int.self, forKey: .id)
        self.rated = try container.decodeRatedValueIfPresent(forKey: .rated)
    }

}
