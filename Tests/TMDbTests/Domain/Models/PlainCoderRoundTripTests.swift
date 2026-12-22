//
//  PlainCoderRoundTripTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// Public models saved with a stock `JSONEncoder` must load again with a stock
/// `JSONDecoder` (#559, #560).
///
/// The library's own coders are internal, so these are the only ones a caller
/// caching a model can use. A stock encoder writes a `Date` as a number, where
/// TMDb sends a string.
///
@Suite("Plain coder round trip", .tags(.models, .encoding, .decoding))
struct PlainCoderRoundTripTests {

    private static let date = Date(timeIntervalSince1970: 1_382_659_200)

    // MARK: - Movies

    @Test("Movie")
    func movie() throws {
        try expectRoundTrip(Movie.mock(releaseDate: Self.date))
    }

    @Test("MovieListItem")
    func movieListItem() throws {
        try expectRoundTrip(MovieListItem.mock(releaseDate: Self.date))
    }

    @Test("CreditMovie")
    func creditMovie() throws {
        try expectRoundTrip(CreditMovie.mock(releaseDate: Self.date))
    }

    @Test("MovieCastCredit and MovieCrewCredit")
    func movieCredits() throws {
        try expectRoundTrip(MovieCastCredit.mock(releaseDate: Self.date))
        try expectRoundTrip(MovieCrewCredit.mock(releaseDate: Self.date))
    }

    @Test("ReleaseDate")
    func releaseDate() throws {
        try expectRoundTrip(ReleaseDate.mock(releaseDate: Self.date))
    }

    // MARK: - TV

    @Test("TVSeries, including its last and next episode")
    func tvSeries() throws {
        let episode = TVEpisodeAirDate(
            id: 1, name: "Pilot", episodeNumber: 1, seasonNumber: 1, airDate: Self.date
        )

        try expectRoundTrip(
            TVSeries.mock(
                firstAirDate: Self.date,
                lastAirDate: Self.date,
                lastEpisodeToAir: episode,
                nextEpisodeToAir: episode
            )
        )
    }

    @Test("TVSeriesListItem")
    func tvSeriesListItem() throws {
        try expectRoundTrip(TVSeriesListItem.mock(firstAirDate: Self.date))
    }

    @Test("TVSeason, including its episodes")
    func tvSeason() throws {
        try expectRoundTrip(
            TVSeason.mock(airDate: Self.date, episodes: [.mock(airDate: Self.date)])
        )
    }

    @Test("TVEpisode")
    func tvEpisode() throws {
        try expectRoundTrip(TVEpisode.mock(airDate: Self.date))
    }

    @Test("CreditTVSeries")
    func creditTVSeries() throws {
        try expectRoundTrip(CreditTVSeries.mock(firstAirDate: Self.date))
    }

    @Test("TVSeriesCastCredit and TVSeriesCrewCredit")
    func tvSeriesCredits() throws {
        try expectRoundTrip(
            TVSeriesCastCredit.mock(firstAirDate: Self.date, firstCreditAirDate: Self.date)
        )
        try expectRoundTrip(
            TVSeriesCrewCredit.mock(firstAirDate: Self.date, firstCreditAirDate: Self.date)
        )
    }

    // MARK: - People

    @Test("Person")
    func person() throws {
        try expectRoundTrip(Person.mock(birthday: Self.date, deathday: Self.date))
    }

    @Test("PersonListItem with known-for shows")
    func personListItem() throws {
        try expectRoundTrip(PersonListItem.mock(originalName: "Name", knownFor: Self.shows))
    }

    @Test("PersonCombinedCredits")
    func personCombinedCredits() throws {
        try expectRoundTrip(
            PersonCombinedCredits(
                id: 1,
                cast: [.movie(.mock(releaseDate: Self.date)), .tvSeries(.mock(firstAirDate: Self.date))],
                crew: [.movie(.mock(releaseDate: Self.date)), .tvSeries(.mock(firstAirDate: Self.date))]
            )
        )
    }

    // MARK: - Mixed media

    @Test("Show", arguments: shows)
    func show(_ show: Show) throws {
        try expectRoundTrip(show)
    }

    @Test("Show without a date", arguments: [
        Show.movie(.mock(releaseDate: nil)),
        Show.tvSeries(.mock(firstAirDate: nil))
    ])
    func showWithoutDate(_ show: Show) throws {
        try expectRoundTrip(show)
    }

    @Test("V4ListItem", arguments: shows)
    func v4ListItem(_ show: Show) throws {
        try expectRoundTrip(V4ListItem(media: show))
    }

    @Test("MediaListItem", arguments: [ShowType.movie, .tvSeries])
    func mediaListItem(mediaType: ShowType) throws {
        try expectRoundTrip(MediaListItem.mock(mediaType: mediaType, releaseDate: Self.date))
    }

    // MARK: - Timestamps

    @Test("ChangeCollection")
    func changeCollection() throws {
        try expectRoundTrip(ChangeCollection.mock())
    }

    @Test("Review")
    func review() throws {
        try expectRoundTrip(Review.mock(createdAt: Self.date, updatedAt: Self.date))
    }

    @Test("VideoMetadata")
    func videoMetadata() throws {
        try expectRoundTrip(VideoMetadata.mock(publishedAt: Self.date))
    }

    // MARK: - Other formats and strictness

    @Test("a property list keeps its dates too")
    func propertyListRoundTrip() throws {
        let item = MovieListItem.mock(releaseDate: Self.date)

        let data = try PropertyListEncoder().encode(item)
        let result = try PropertyListDecoder().decode(MovieListItem.self, from: data)

        #expect(result == item)
    }

    /// Accepting a caller's own date format must not loosen what is accepted
    /// from TMDb, whose dates are always strings.
    @Test("a numeric date from TMDb still throws")
    func numericDateFromTMDbThrows() {
        let movie = Data(
            """
            {"id": 1, "title": "A", "original_title": "A", "original_language": "en",
             "overview": "", "genre_ids": [], "release_date": 1382659200}
            """.utf8
        )
        let change = Data(#"{"id": "1", "action": "updated", "time": 1382659200}"#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(MovieListItem.self, from: movie)
        }
        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(ChangeItem.self, from: change)
        }
    }

}

extension PlainCoderRoundTripTests {

    private static let shows: [Show] = [
        .movie(.mock(releaseDate: date)),
        .tvSeries(.mock(firstAirDate: date))
    ]

    private func expectRoundTrip<Model: Codable & Equatable>(
        _ model: Model,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let data = try JSONEncoder().encode(model)
        let result = try JSONDecoder().decode(Model.self, from: data)

        #expect(result == model, sourceLocation: sourceLocation)
    }

}
