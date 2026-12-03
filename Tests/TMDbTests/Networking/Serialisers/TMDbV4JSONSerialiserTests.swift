//
//  TMDbV4JSONSerialiserTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.networking))
struct TMDbV4JSONSerialiserTests {

    let serialiser: any Serialiser = TMDbV4JSONSerialiser()

    @Test("mimeType is application/json")
    func mimeTypeIsApplicationJSON() {
        #expect(serialiser.mimeType == "application/json")
    }

    @Test("decode reads both v4 date shapes in one payload")
    func decodeReadsBothDateShapes() throws {
        let data = Data(#"{"updated_at":"2026-08-06 23:26:00 UTC","release_date":"1999-10-15"}"#.utf8)

        let result = try serialiser.decode(DatedObject.self, from: data)

        let expectedUpdatedAt = try Self.gmtDate(year: 2026, month: 8, day: 6, hour: 23, minute: 26)
        let expectedReleaseDate = try Self.gmtDate(year: 1999, month: 10, day: 15)
        #expect(result.updatedAt == expectedUpdatedAt)
        #expect(result.releaseDate == expectedReleaseDate)
    }

    @Test("decode when data cannot be decoded throws")
    func decodeWhenDataCannotBeDecodedThrows() {
        let data = Data("aaa".utf8)

        #expect(throws: DecodingError.self) {
            _ = try serialiser.decode(DatedObject.self, from: data)
        }
    }

    @Test("encode then decode round-trips a timestamp exactly")
    func encodeThenDecodeRoundTripsTimestamp() throws {
        let value = try DatedObject(
            updatedAt: Self.gmtDate(year: 2026, month: 8, day: 6, hour: 23, minute: 26),
            releaseDate: Self.gmtDate(year: 1999, month: 10, day: 15)
        )

        let data = try serialiser.encode(value)
        let result = try serialiser.decode(DatedObject.self, from: data)

        #expect(result == value)
    }

}

extension TMDbV4JSONSerialiserTests {

    private struct DatedObject: Codable, Equatable {
        let updatedAt: Date
        let releaseDate: Date
    }

    private static func gmtDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 0,
        minute: Int = 0
    ) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "GMT"))
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try #require(calendar.date(from: components))
    }

}
