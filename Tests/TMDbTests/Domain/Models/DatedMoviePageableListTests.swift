//
//  DatedMoviePageableListTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct DatedMoviePageableListTests {

    @Test("JSON decoding of DatedMoviePageableList", .tags(.decoding))
    func decodeReturnsDatedMoviePageableList() throws {
        let minimum = try #require(DateFormatter.theMovieDatabase.date(from: "2026-11-18"))
        let maximum = try #require(DateFormatter.theMovieDatabase.date(from: "2026-12-30"))

        let result = try decodeFixture()

        #expect(result.dates == ReleaseDateRange(minimum: minimum, maximum: maximum))
        #expect(result.page == 1)
        #expect(result.results.map(\.title) == ["Avengers: Doomsday", "Dune: Part Three"])
        #expect(result.totalResults == 284)
        #expect(result.totalPages == 15)
    }

    @Test("pageableList is the same page without the dates", .tags(.decoding))
    func pageableListMatchesPlainDecode() throws {
        let expectedResult = try JSONDecoder.theMovieDatabase
            .decode(MoviePageableList.self, fromResource: "dated-movie-pageable-list")

        let result = try decodeFixture()

        #expect(result.pageableList == expectedResult)
    }

    @Test("JSON decoding without dates throws", .tags(.decoding))
    func decodeWithoutDatesThrows() {
        let data = Data(#"{"page": 1, "results": [], "total_pages": 1, "total_results": 0}"#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(DatedMoviePageableList.self, from: data)
        }
    }

    @Test("encoding then decoding returns the same list", .tags(.encoding))
    func encodeRoundTrips() throws {
        let list = try decodeFixture()

        let data = try JSONEncoder.theMovieDatabase.encode(list)
        let result = try JSONDecoder.theMovieDatabase.decode(DatedMoviePageableList.self, from: data)

        #expect(result == list)
    }

    @Test("lists with different dates are not equal")
    func listsWithDifferentDatesAreNotEqual() {
        let list = DatedMoviePageableList.mock(dates: .mock(minimum: Date(timeIntervalSince1970: 0)))
        let otherList = DatedMoviePageableList.mock(dates: .mock(minimum: Date(timeIntervalSince1970: 1)))

        #expect(list != otherList)
    }

    private func decodeFixture() throws -> DatedMoviePageableList {
        try JSONDecoder.theMovieDatabase
            .decode(DatedMoviePageableList.self, fromResource: "dated-movie-pageable-list")
    }

}
