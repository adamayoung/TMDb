//
//  TVSeriesTypeTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct TVSeriesTypeTests {

    @Test(
        "decodes every type TMDb sends",
        .tags(.decoding),
        arguments: [
            ("Documentary", TVSeriesType.documentary),
            ("News", .news),
            ("Miniseries", .miniseries),
            ("Reality", .reality),
            ("Scripted", .scripted),
            ("Talk Show", .talkShow),
            ("Video", .video)
        ]
    )
    func decodesType(rawValue: String, expected: TVSeriesType) throws {
        let result = try decode(rawValue)

        #expect(result == expected)
    }

    @Test("unknown decodes from an unrecognised type", .tags(.decoding))
    func unknownDecodesFromUnrecognisedType() throws {
        let result = try decode("Some Future Type")

        #expect(result == .unknown)
    }

    @Test("TVSeries decodes its type as a TVSeriesType", .tags(.decoding))
    func tvSeriesDecodesType() throws {
        let scripted = try JSONDecoder.theMovieDatabase.decode(
            TVSeries.self, fromResource: "tv-series"
        )
        let miniseries = try JSONDecoder.theMovieDatabase.decode(
            TVSeries.self, fromResource: "tv-series-blank-homepage-first-air-date"
        )

        #expect(scripted.type == .scripted)
        #expect(miniseries.type == .miniseries)
    }

    @Test(
        "discover filter code matches /discover/tv's with_type numbering",
        arguments: [
            (TVSeriesType.documentary, 0),
            (.news, 1),
            (.miniseries, 2),
            (.reality, 3),
            (.scripted, 4),
            (.talkShow, 5),
            (.video, 6)
        ]
    )
    func discoverFilterCode(type: TVSeriesType, expected: Int) {
        #expect(type.discoverFilterCode == expected)
    }

    @Test("unknown has no discover filter code")
    func unknownHasNoDiscoverFilterCode() {
        #expect(TVSeriesType.unknown.discoverFilterCode == nil)
    }

}

extension TVSeriesTypeTests {

    private func decode(_ rawValue: String) throws -> TVSeriesType {
        let json = Data("[\"\(rawValue)\"]".utf8)
        let result = try JSONDecoder.theMovieDatabase.decode([TVSeriesType].self, from: json)
        return try #require(result.first)
    }

}
