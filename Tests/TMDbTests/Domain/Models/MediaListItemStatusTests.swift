//
//  MediaListItemStatusTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct MediaListItemStatusTests {

    @Test("JSON decoding when item is present", .tags(.decoding))
    func decodeReturnsMediaListItemStatusWhenItemIsPresent() throws {
        let json = """
        {
          "id": "1",
          "itemPresent": true
        }
        """

        let data = Data(json.utf8)
        let result = try JSONDecoder.theMovieDatabase.decode(
            MediaListItemStatus.self,
            from: data
        )

        #expect(result.id == 1)
        #expect(result.isPresent == true)
    }

    @Test("JSON decoding when item is not present", .tags(.decoding))
    func decodeReturnsMediaListItemStatusWhenItemIsNotPresent() throws {
        let json = """
        {
          "id": "123",
          "itemPresent": false
        }
        """

        let data = Data(json.utf8)
        let result = try JSONDecoder.theMovieDatabase.decode(
            MediaListItemStatus.self,
            from: data
        )

        #expect(result.id == 123)
        #expect(result.isPresent == false)
    }

    @Test("JSON decoding when the list ID is a number", .tags(.decoding))
    func decodeReturnsMediaListItemStatusWhenIDIsNumber() throws {
        let json = """
        {
          "id": 8678999,
          "itemPresent": true
        }
        """

        let result = try JSONDecoder.theMovieDatabase.decode(
            MediaListItemStatus.self,
            from: Data(json.utf8)
        )

        #expect(result.id == 8_678_999)
        #expect(result.isPresent == true)
    }

    @Test("JSON decoding throws when the list ID is not a whole number", .tags(.decoding))
    func decodeThrowsWhenIDIsNotWholeNumber() {
        let json = """
        {
          "id": "abc",
          "itemPresent": true
        }
        """

        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder.theMovieDatabase.decode(
                MediaListItemStatus.self,
                from: Data(json.utf8)
            )
        }
    }

    @Test("a MediaListItemStatus round-trips", .tags(.encoding))
    func roundTrips() throws {
        let original = MediaListItemStatus(id: 1, isPresent: true)

        let encoded = try JSONEncoder.theMovieDatabase.encode(original)
        let result = try JSONDecoder.theMovieDatabase.decode(MediaListItemStatus.self, from: encoded)

        #expect(result == original)
    }

}
