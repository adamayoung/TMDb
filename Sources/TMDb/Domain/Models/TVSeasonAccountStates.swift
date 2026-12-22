//
//  TVSeasonAccountStates.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the authenticated user's account states for the episodes of a TV season.
///
/// TMDb only tracks a rating for each episode. Favorites and the watchlist apply to the whole TV series, so
/// read those with ``TVSeriesService/accountStates(forTVSeries:session:)``.
///
public struct TVSeasonAccountStates: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// The TV season identifier.
    ///
    public let id: Int

    ///
    /// The account state of each episode in the TV season.
    ///
    public let episodes: [Episode]

    ///
    /// Creates a TV season account states object.
    ///
    /// - Parameters:
    ///    - id: The TV season identifier.
    ///    - episodes: The account state of each episode in the TV season.
    ///
    public init(id: Int, episodes: [Episode]) {
        self.id = id
        self.episodes = episodes
    }

}

extension TVSeasonAccountStates {

    private enum CodingKeys: String, CodingKey {
        case id
        case episodes = "results"
    }

}

public extension TVSeasonAccountStates {

    ///
    /// A model representing the account state of an episode in a TV season.
    ///
    struct Episode: Identifiable, Codable, Equatable, Hashable, Sendable {

        ///
        /// The TV episode identifier.
        ///
        public let id: Int

        ///
        /// The TV episode number.
        ///
        public let episodeNumber: Int

        ///
        /// The user's rating for the TV episode.
        ///
        /// `nil` if the TV episode has not been rated.
        ///
        public let rated: AccountStates.RatedValue?

        ///
        /// Creates an episode account state object.
        ///
        /// - Parameters:
        ///    - id: The TV episode identifier.
        ///    - episodeNumber: The TV episode number.
        ///    - rated: The user's rating for the TV episode.
        ///
        public init(id: Int, episodeNumber: Int, rated: AccountStates.RatedValue?) {
            self.id = id
            self.episodeNumber = episodeNumber
            self.rated = rated
        }

        ///
        /// Creates a new instance by decoding from the given decoder.
        ///
        /// TMDb sends `false` as the rating of an episode that has not been rated, which decodes as `nil`.
        ///
        /// - Parameter decoder: The decoder to read data from.
        ///
        /// - Throws: `DecodingError` if the data is not a valid episode account state object.
        ///
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)

            self.id = try container.decode(Int.self, forKey: .id)
            self.episodeNumber = try container.decode(Int.self, forKey: .episodeNumber)
            self.rated = try container.decodeRatedValueIfPresent(forKey: .rated)
        }

    }

}
