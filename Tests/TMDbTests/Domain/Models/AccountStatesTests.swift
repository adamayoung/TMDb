//
//  AccountStatesTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct AccountStatesTests {

    @Test("JSON decoding of AccountStates with rating", .tags(.decoding))
    func decodeAccountStatesWithRating() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            AccountStates.self,
            fromResource: "account-states"
        )

        #expect(result.id == 550)
        #expect(result.favorite == true)
        #expect(result.rated?.value == 8.5)
        #expect(result.watchlist == false)
    }

    @Test("JSON decoding of AccountStates without rating", .tags(.decoding))
    func decodeAccountStatesWithoutRating() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            AccountStates.self,
            fromResource: "account-states-unrated"
        )

        #expect(result.id == 550)
        #expect(result.favorite == false)
        #expect(result.rated == nil)
        #expect(result.watchlist == true)
    }

    @Test("JSON decoding of AccountStates with a missing or null rating", .tags(.decoding), arguments: [
        #"{"id":550,"favorite":false,"watchlist":true}"#,
        #"{"id":550,"favorite":false,"rated":null,"watchlist":true}"#
    ])
    func decodeAccountStatesWithMissingOrNullRating(json: String) throws {
        let result = try JSONDecoder.theMovieDatabase.decode(AccountStates.self, from: Data(json.utf8))

        #expect(result == AccountStates(id: 550, favorite: false, rated: nil, watchlist: true))
    }

    @Test("JSON decoding of AccountStates with an unexpected rating throws", .tags(.decoding), arguments: [
        #"{"id":550,"favorite":false,"rated":true,"watchlist":true}"#,
        #"{"id":550,"favorite":false,"rated":"8.5","watchlist":true}"#
    ])
    func decodeAccountStatesWithUnexpectedRatingThrows(json: String) {
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder.theMovieDatabase.decode(AccountStates.self, from: Data(json.utf8))
        }
    }

    @Test("encoded AccountStates decodes back to the same value", arguments: [
        AccountStates(id: 550, favorite: true, rated: .init(value: 8.5), watchlist: false),
        AccountStates(id: 550, favorite: false, rated: nil, watchlist: true)
    ])
    func encodingRoundTrips(accountStates: AccountStates) throws {
        let data = try JSONEncoder.theMovieDatabase.encode(accountStates)

        let result = try JSONDecoder.theMovieDatabase.decode(AccountStates.self, from: data)

        #expect(result == accountStates)
    }

}
