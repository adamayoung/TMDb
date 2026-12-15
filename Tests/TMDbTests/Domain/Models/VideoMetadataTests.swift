//
//  VideoMetadataTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct VideoMetadataTests {

    @Test("JSON decoding of VideoMetadata", .tags(.decoding))
    func decodeReturnsVideoCollection() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            VideoMetadata.self, fromResource: "video-metadata"
        )

        #expect(result.id == videoMetadata.id)
        #expect(result.name == videoMetadata.name)
        #expect(result.site == videoMetadata.site)
        #expect(result.key == videoMetadata.key)
        #expect(result.type == videoMetadata.type)
        #expect(result.size == videoMetadata.size)
        #expect(result.official == videoMetadata.official)
        #expect(result.publishedAt == videoMetadata.publishedAt)
        #expect(result.languageCode == videoMetadata.languageCode)
        #expect(result.countryCode == videoMetadata.countryCode)
    }

    @Test("JSON decoding of VideoMetadata without language or country", .tags(.decoding))
    func decodeWithoutLocaleReturnsVideoMetadata() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            VideoMetadata.self, fromResource: "video-metadata-without-locale"
        )

        #expect(result.id == videoMetadata.id)
        #expect(result.publishedAt == videoMetadata.publishedAt)
        #expect(result.languageCode == nil)
        #expect(result.countryCode == nil)
    }

    @Test("init defaults languageCode and countryCode to nil")
    func initDefaultsLocaleToNil() {
        let metadata = VideoMetadata(
            id: "533ec654c3a36854480003eb",
            name: "Trailer 1",
            site: "YouTube",
            key: "SUXWAEX2jlg",
            type: .trailer,
            size: .s720,
            official: true,
            publishedAt: Date(timeIntervalSince1970: 1_729_018_787)
        )

        #expect(metadata.languageCode == nil)
        #expect(metadata.countryCode == nil)
    }

    private let videoMetadata = VideoMetadata(
        id: "533ec654c3a36854480003eb",
        name: "Trailer 1",
        site: "YouTube",
        key: "SUXWAEX2jlg",
        type: .trailer,
        size: .s720,
        official: true,
        publishedAt: Date(timeIntervalSince1970: 1_729_018_787),
        languageCode: "en",
        countryCode: "US"
    )

}
