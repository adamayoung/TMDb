//
//  WatchProviderTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct WatchProviderTests {

    @Test("JSON decoding of WatchProvider", .tags(.decoding))
    func decodeReturnsWatchProvider() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            WatchProvider.self, fromResource: "watch-provider"
        )

        #expect(result.id == watchProvider.id)
        #expect(result.name == watchProvider.name)
        #expect(result.logoPath == watchProvider.logoPath)
        #expect(result.displayPriority == watchProvider.displayPriority)
        #expect(result.displayPriorities == ["GB": 3, "US": 0])
    }

    @Test("JSON decoding of WatchProvider without display priorities", .tags(.decoding))
    func decodeWithoutDisplayPrioritiesReturnsNilDisplayPriorities() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            WatchProvider.self, fromResource: "watch-provider-without-display-priorities"
        )

        #expect(result.id == watchProvider.id)
        #expect(result.displayPriorities == nil)
    }

    @Test("displayPriority(forCountry:) returns the country's priority")
    func displayPriorityForCountryReturnsCountryPriority() {
        let provider = WatchProvider(
            id: 8, name: "Netflix", displayPriority: 5, displayPriorities: ["GB": 3, "US": 0]
        )

        #expect(provider.displayPriority(forCountry: "GB") == 3)
        #expect(provider.displayPriority(forCountry: "US") == 0)
    }

    @Test("displayPriority(forCountry:) falls back to the global priority")
    func displayPriorityForUnknownCountryReturnsGlobalPriority() {
        let provider = WatchProvider(
            id: 8, name: "Netflix", displayPriority: 5, displayPriorities: ["GB": 3]
        )

        #expect(provider.displayPriority(forCountry: "FR") == 5)
    }

    @Test("displayPriority(forCountry:) falls back when there are no per-country priorities")
    func displayPriorityWithoutDisplayPrioritiesReturnsGlobalPriority() {
        let provider = WatchProvider(id: 8, name: "Netflix", displayPriority: 5)

        #expect(provider.displayPriority(forCountry: "GB") == 5)
    }

    private let watchProvider = WatchProvider(
        id: 8,
        name: "Netflix",
        logoPath: URL(string: "/t2yyOv40HZeVlLjYsCsPHnWLk4W.jpg"),
        displayPriority: 0
    )

}
