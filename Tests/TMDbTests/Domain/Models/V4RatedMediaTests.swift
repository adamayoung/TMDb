//
//  V4RatedMediaTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// The v4 rated endpoints send each item's list fields and its
/// `account_rating` side by side in one object. The fixtures carry one rating
/// with an ISO 8601 `created_at` and one with none, so both branches of
/// ``V4AccountRating/createdAt`` decode.
///
@Suite(.tags(.models, .decoding))
struct V4RatedMediaTests {

    // MARK: - Movies

    @Test("decodes a rated movie's list fields and its rating")
    func decodesRatedMovie() throws {
        let page = try JSONDecoder.theMovieDatabaseV4.decode(
            PageableListResult<V4RatedMovie>.self, fromResource: "v4-account-rated-movies"
        )

        #expect(page.results.count == 2)
        #expect(page.droppedItemCount == 0)
        let rated = try #require(page.results.first)
        #expect(rated.id == 120)
        #expect(rated.movie.id == 120)
        #expect(rated.movie.title == "The Lord of the Rings: The Fellowship of the Ring")
        #expect(rated.rating.value == 8)
        #expect(rated.rating.createdAt == Date(timeIntervalSince1970: 1_329_319_084))
    }

    @Test("a rating without created_at decodes with a nil date")
    func decodesRatingWithoutDate() throws {
        let page = try JSONDecoder.theMovieDatabaseV4.decode(
            PageableListResult<V4RatedMovie>.self, fromResource: "v4-account-rated-movies"
        )

        let rated = try #require(page.results.last)
        #expect(rated.id == 106)
        #expect(rated.rating.value == 6)
        #expect(rated.rating.createdAt == nil)
    }

    @Test("a movie without account_rating is not a rated movie")
    func movieWithoutRatingThrows() throws {
        let data = Data(#"""
        {"id": 1, "title": "T", "original_title": "T", "original_language": "en", "overview": ""}
        """#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabaseV4.decode(V4RatedMovie.self, from: data)
        }
    }

    @Test("a rated movie round-trips through encoding")
    func ratedMovieRoundTrips() throws {
        let original = V4RatedMovie(
            movie: .mock(),
            rating: V4AccountRating(value: 7.5, createdAt: Date(timeIntervalSince1970: 1_329_319_084))
        )

        let data = try JSONEncoder.theMovieDatabaseV4.encode(original)
        let decoded = try JSONDecoder.theMovieDatabaseV4.decode(V4RatedMovie.self, from: data)

        #expect(decoded == original)
    }

    // MARK: - TV series

    @Test("decodes a rated TV series' list fields and its rating")
    func decodesRatedTVSeries() throws {
        let page = try JSONDecoder.theMovieDatabaseV4.decode(
            PageableListResult<V4RatedTVSeries>.self, fromResource: "v4-account-rated-tv-series"
        )

        #expect(page.results.count == 2)
        let rated = try #require(page.results.first)
        #expect(rated.id == 1705)
        #expect(rated.tvSeries.name == "Fringe")
        #expect(rated.rating.value == 9)
        let createdAt = try #require(rated.rating.createdAt)
        #expect(abs(createdAt.timeIntervalSince1970 - 1_381_439_036.499) < 0.001)

        let undated = try #require(page.results.last)
        #expect(undated.rating.createdAt == nil)
    }

    @Test("a rated TV series round-trips through encoding")
    func ratedTVSeriesRoundTrips() throws {
        let original = V4RatedTVSeries(tvSeries: .mock(), rating: V4AccountRating(value: 9))

        let data = try JSONEncoder.theMovieDatabaseV4.encode(original)
        let decoded = try JSONDecoder.theMovieDatabaseV4.decode(V4RatedTVSeries.self, from: data)

        #expect(decoded == original)
    }

}
