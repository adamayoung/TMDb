//
//  TVSeasonAccountStatesTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models, .tvSeason))
struct TVSeasonAccountStatesTests {

    private let expected = TVSeasonAccountStates(
        id: 3624,
        episodes: [
            .init(id: 63056, episodeNumber: 1, rated: .init(value: 9)),
            .init(id: 63057, episodeNumber: 2, rated: nil)
        ]
    )

    @Test("JSON decoding of TVSeasonAccountStates with rated and unrated episodes", .tags(.decoding))
    func decode() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVSeasonAccountStates.self,
            fromResource: "tv-season-account-states"
        )

        #expect(result == expected)
    }

    @Test("encoded TVSeasonAccountStates decodes back to the same value")
    func encodingRoundTrips() throws {
        let data = try JSONEncoder.theMovieDatabase.encode(expected)

        let result = try JSONDecoder.theMovieDatabase.decode(TVSeasonAccountStates.self, from: data)

        #expect(result == expected)
    }

}
