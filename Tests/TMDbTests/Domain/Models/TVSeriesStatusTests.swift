//
//  TVSeriesStatusTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct TVSeriesStatusTests {

    @Test(
        "decodes every status TMDb sends",
        .tags(.decoding),
        arguments: [
            ("Returning Series", TVSeriesStatus.returning),
            ("Planned", .planned),
            ("In Production", .inProduction),
            ("Ended", .ended),
            ("Canceled", .cancelled),
            ("Pilot", .pilot)
        ]
    )
    func decodesStatus(rawValue: String, expected: TVSeriesStatus) throws {
        let result = try decode(rawValue)

        #expect(result == expected)
    }

    @Test("unknown decodes from an unrecognised status", .tags(.decoding))
    func unknownDecodesFromUnrecognisedStatus() throws {
        let result = try decode("Some Future Status")

        #expect(result == .unknown)
    }

    @Test("TVSeries decodes its status as a TVSeriesStatus", .tags(.decoding))
    func tvSeriesDecodesStatus() throws {
        let returning = try JSONDecoder.theMovieDatabase.decode(
            TVSeries.self, fromResource: "tv-series"
        )
        let ended = try JSONDecoder.theMovieDatabase.decode(
            TVSeries.self, fromResource: "tv-series-blank-homepage-first-air-date"
        )

        #expect(returning.status == .returning)
        #expect(ended.status == .ended)
    }

    @Test(
        "discover filter code matches /discover/tv's with_status numbering",
        arguments: [
            (TVSeriesStatus.returning, 0),
            (.planned, 1),
            (.inProduction, 2),
            (.ended, 3),
            (.cancelled, 4),
            (.pilot, 5)
        ]
    )
    func discoverFilterCode(status: TVSeriesStatus, expected: Int) {
        #expect(status.discoverFilterCode == expected)
    }

    @Test("unknown has no discover filter code")
    func unknownHasNoDiscoverFilterCode() {
        #expect(TVSeriesStatus.unknown.discoverFilterCode == nil)
    }

}

extension TVSeriesStatusTests {

    private func decode(_ rawValue: String) throws -> TVSeriesStatus {
        let json = Data("[\"\(rawValue)\"]".utf8)
        let result = try JSONDecoder.theMovieDatabase.decode([TVSeriesStatus].self, from: json)
        return try #require(result.first)
    }

}
