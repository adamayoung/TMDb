//
//  TVEpisodeAccountStatesTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models, .tvEpisode))
struct TVEpisodeAccountStatesTests {

    @Test("JSON decoding of TVEpisodeAccountStates with rating", .tags(.decoding))
    func decodeWithRating() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVEpisodeAccountStates.self,
            fromResource: "tv-episode-account-states"
        )

        #expect(result == TVEpisodeAccountStates(id: 63056, rated: .init(value: 9)))
    }

    @Test("JSON decoding of TVEpisodeAccountStates without rating", .tags(.decoding))
    func decodeWithoutRating() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVEpisodeAccountStates.self,
            fromResource: "tv-episode-account-states-unrated"
        )

        #expect(result == TVEpisodeAccountStates(id: 63056, rated: nil))
    }

    @Test("encoded TVEpisodeAccountStates decodes back to the same value", arguments: [
        TVEpisodeAccountStates(id: 63056, rated: .init(value: 9)),
        TVEpisodeAccountStates(id: 63056, rated: nil)
    ])
    func encodingRoundTrips(accountStates: TVEpisodeAccountStates) throws {
        let data = try JSONEncoder.theMovieDatabase.encode(accountStates)

        let result = try JSONDecoder.theMovieDatabase.decode(TVEpisodeAccountStates.self, from: data)

        #expect(result == accountStates)
    }

}
