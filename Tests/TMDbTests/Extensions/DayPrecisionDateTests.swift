//
//  DayPrecisionDateTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// Day-precision dates (`"1999-10-15"`) are interpreted at **GMT**, in both
/// directions, so the same wire value is the same `Date` instant on every
/// machine and a `Date` used as a query filter reaches TMDb as the calendar
/// day the caller meant.
///
/// **These assertions are only meaningful because CI runs the unit suites
/// under a `TZ` matrix.** Every expectation below reads `== <GMT value>`,
/// which passes trivially on a UTC runner whether or not the production code
/// pins a time zone. `.github/workflows/ci.yml`'s `unit-test-timezones` job
/// runs them under `America/Los_Angeles` (−8) and `Pacific/Auckland` (+13),
/// and that is what makes them a test rather than a tautology. Remove that
/// job and this file silently stops proving anything.
///
/// **Both legs are load-bearing, and they catch different tests.** The
/// asymmetry is not obvious, so before trimming the matrix:
///
/// - The **outbound** tests (`…SendsGMTCalendarDay`) fail only at a
///   **negative** offset. A GMT-midnight instant formats as the intended day
///   anywhere east of Greenwich, so Auckland cannot fail them; only LA turns
///   `2024-01-01T00:00:00Z` into `"2023-12-31"`.
/// - The **year-boundary** test in `SearchPlanExecutorDateTests` fails only at
///   a **positive** offset, where `startOfYear` lands in the previous year.
/// - The inbound and round-trip tests fail at any non-GMT offset.
///
@Suite("Day-precision dates are GMT-pinned", .tags(.formatting))
struct DayPrecisionDateTests {

    /// 1999-10-15T00:00:00Z — Fight Club's release date.
    private static let releaseDayInstant = Date(timeIntervalSince1970: 939_945_600)
    /// 2024-01-01T00:00:00Z.
    private static let newYear2024 = Date(timeIntervalSince1970: 1_704_067_200)
    /// 2024-12-31T00:00:00Z.
    private static let newYearEve2024 = Date(timeIntervalSince1970: 1_735_603_200)

    // MARK: - The harness itself

    /// Asserts that the `unit-test-timezones` CI job is doing what it claims.
    ///
    /// Every other assertion in this file reads `== <GMT value>` and passes
    /// trivially at UTC, so the job's non-UTC offset is what makes them a test.
    /// The job already refuses to proceed if `date` reports `+0000` — but that
    /// reads glibc, while these tests read Foundation, and Foundation on Linux
    /// is actively being reimplemented. If it ever stops honouring `TZ`, the
    /// bash guard still passes and this whole file silently proves nothing.
    ///
    /// Enabled only where the job sets `TMDB_EXPECT_NON_UTC`, so it is inert on
    /// developer machines and on every other CI job.
    @Test(
        "the timezone matrix runs Foundation at a non-UTC offset",
        .enabled(if: ProcessInfo.processInfo.environment["TMDB_EXPECT_NON_UTC"] != nil)
    )
    func timezoneMatrixRunsFoundationAtNonUTCOffset() {
        #expect(TimeZone.current.secondsFromGMT() != 0)
    }

    // MARK: - Inbound

    @Test("day-precision date decodes to GMT midnight", .tags(.decoding))
    func dayPrecisionDateDecodesToGMTMidnight() throws {
        let data = Data(#"{"release_date":"1999-10-15"}"#.utf8)

        let result = try JSONDecoder.theMovieDatabase.decode(DayPrecisionPayload.self, from: data)

        #expect(result.releaseDate == Self.releaseDayInstant)
    }

    @Test("v4 decoder decodes a day-precision date to the same GMT instant as v3", .tags(.decoding))
    func v4DecoderDecodesDayPrecisionDateToSameGMTInstantAsV3() throws {
        let data = Data(#"{"release_date":"1999-10-15"}"#.utf8)

        let v3Decoded = try JSONDecoder.theMovieDatabase.decode(DayPrecisionPayload.self, from: data)
        let v4Decoded = try JSONDecoder.theMovieDatabaseV4.decode(DayPrecisionPayload.self, from: data)

        #expect(v4Decoded.releaseDate == Self.releaseDayInstant)
        #expect(v4Decoded.releaseDate == v3Decoded.releaseDate)
    }

    // MARK: - Outbound

    @Test("person changes request sends the GMT calendar day", .tags(.requests))
    func personChangesRequestSendsGMTCalendarDay() {
        let request = PersonChangesRequest(id: 500, startDate: Self.newYear2024, endDate: Self.newYearEve2024)

        #expect(request.queryItems["start_date"] == "2024-01-01")
        #expect(request.queryItems["end_date"] == "2024-12-31")
    }

    @Test("discover movies request sends the GMT calendar day", .tags(.requests))
    func discoverMoviesRequestSendsGMTCalendarDay() {
        let filter = DiscoverMovieFilter(
            releaseDateMin: Self.newYear2024,
            releaseDateMax: Self.newYearEve2024
        )

        let request = DiscoverMoviesRequest(filter: filter)

        #expect(request.queryItems["release_date.gte"] == "2024-01-01")
        #expect(request.queryItems["release_date.lte"] == "2024-12-31")
    }

    // MARK: - Round trip

    @Test("a day-precision date survives an encode/decode round trip", .tags(.decoding))
    func dayPrecisionDateSurvivesEncodeDecodeRoundTrip() throws {
        let payload = DayPrecisionPayload(releaseDate: Self.releaseDayInstant)

        let encoded = try JSONEncoder.theMovieDatabase.encode(payload)
        let json = try #require(String(data: encoded, encoding: .utf8))
        let decoded = try JSONDecoder.theMovieDatabase.decode(DayPrecisionPayload.self, from: encoded)

        #expect(json.contains(#""1999-10-15""#))
        #expect(decoded.releaseDate == Self.releaseDayInstant)
    }

    // MARK: - Validation

    /// A malformed day **throws** rather than rolling over into a plausible
    /// wrong date (#491).
    ///
    /// `Date.ParseStrategy` on its own is lenient: `"2025-13-45"` parses as
    /// 2026-02-14 and `"0000-00-00"` as -0001-11-30. The shared decode path
    /// now rejects any parse whose calendar day differs from the one written,
    /// so a data-entry error surfaces as a `DecodingError` — per ADR-0019's
    /// "everything else throws" — instead of a silently wrong `releaseDate`.
    @Test(
        "a day-precision date with out-of-range components throws",
        .tags(.decoding),
        arguments: ["2025-13-45", "0000-00-00", "2025-02-29", "2025-04-31", "2025-00-10", "2025-10-00"]
    )
    func dayPrecisionDateWithOutOfRangeComponentsThrows(dateString: String) {
        let data = Data(#"{"release_date":"\#(dateString)"}"#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(DayPrecisionPayload.self, from: data)
        }
    }

    @Test(
        "v4 decoder rejects a day-precision date with out-of-range components",
        .tags(.decoding),
        arguments: ["2025-13-45", "0000-00-00", "2025-02-29"]
    )
    func v4DecoderRejectsDayPrecisionDateWithOutOfRangeComponents(dateString: String) {
        let data = Data(#"{"release_date":"\#(dateString)"}"#.utf8)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabaseV4.decode(DayPrecisionPayload.self, from: data)
        }
    }

    /// The other side of the boundary: validation must not reject a real day
    /// at the edges of a month or year.
    @Test(
        "a valid day-precision date at a calendar boundary still decodes",
        .tags(.decoding),
        arguments: [
            ("2024-02-29", 1_709_164_800.0), // leap day
            ("2025-12-31", 1_767_139_200.0), // last day of the year
            ("2024-01-01", 1_704_067_200.0) // first day of the year
        ]
    )
    func validDayPrecisionDateAtCalendarBoundaryDecodes(
        dateString: String,
        expectedTimeIntervalSince1970: Double
    ) throws {
        let data = Data(#"{"release_date":"\#(dateString)"}"#.utf8)

        let v3Decoded = try JSONDecoder.theMovieDatabase.decode(DayPrecisionPayload.self, from: data)
        let v4Decoded = try JSONDecoder.theMovieDatabaseV4.decode(DayPrecisionPayload.self, from: data)

        let expected = Date(timeIntervalSince1970: expectedTimeIntervalSince1970)
        #expect(v3Decoded.releaseDate == expected)
        #expect(v4Decoded.releaseDate == expected)
    }

    @Test("a public model surfaces a malformed release date as a decoding error", .tags(.decoding))
    func publicModelSurfacesMalformedReleaseDateAsDecodingError() throws {
        let valid = Data(#"{"id":550,"title":"Fight Club","release_date":"1999-10-15"}"#.utf8)
        let malformed = Data(#"{"id":550,"title":"Fight Club","release_date":"2025-13-45"}"#.utf8)

        // The valid twin proves the payload is otherwise decodable, so the
        // throw below is the date and nothing else.
        let movie = try JSONDecoder.theMovieDatabase.decode(Movie.self, from: valid)
        #expect(movie.releaseDate == Self.releaseDayInstant)

        #expect(throws: DecodingError.self) {
            try JSONDecoder.theMovieDatabase.decode(Movie.self, from: malformed)
        }
    }

    // MARK: - Model

    @Test("MediaListItem decodes a day-precision date to GMT midnight", .tags(.decoding))
    func mediaListItemDecodesDayPrecisionDateToGMTMidnight() throws {
        let json = """
        {
          "id": 1,
          "name": "A Series",
          "original_name": "A Series",
          "overview": "An overview.",
          "media_type": "tv",
          "original_language": "en",
          "first_air_date": "2025-10-26"
        }
        """

        let data = Data(json.utf8)
        let result = try JSONDecoder.theMovieDatabase.decode(MediaListItem.self, from: data)

        #expect(result.releaseDate == Date(timeIntervalSince1970: 1_761_436_800))
    }

}

private struct DayPrecisionPayload: Codable, Equatable {

    let releaseDate: Date?

}
