//
//  JSONDecoder+TMDb.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension JSONDecoder {

    /// Day-precision date parsing (e.g. "2025-04-30") at **GMT**.
    ///
    /// TMDb sends a bare calendar day with no zone, so the zone is ours to
    /// choose. GMT is the only choice that makes the same wire value the same
    /// instant everywhere; the previous `.autoupdatingCurrent` was inherited
    /// from an older `DateFormatter` that simply never set one, which made a
    /// release date differ by up to 26 hours between a CI runner and a device.
    ///
    /// `DateFormatter.theMovieDatabase` pins the same zone for the outbound
    /// direction — the two must agree or a date does not round-trip.
    ///
    /// Note this strategy on its own is **lenient**: it rolls out-of-range
    /// components over rather than rejecting them, so `"2025-13-45"` parses as
    /// 2026-02-14. Never parse with it directly — go through
    /// `theMovieDatabaseDayPrecisionDate(from:)`, which rejects any parse
    /// whose calendar day differs from the one written (#491).
    private static let theMovieDatabaseDateStrategy = Date.ParseStrategy(
        format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)",
        locale: Locale(identifier: "en_US_POSIX"),
        timeZone: .gmt
    )

    /// The GMT Gregorian calendar a day-precision parse is checked against.
    private static let gmtGregorianCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    /// Parses a day-precision date (e.g. "2025-04-30") at GMT midnight,
    /// **rejecting** out-of-range components.
    ///
    /// `Date.ParseStrategy` rolls an impossible day over into a real one —
    /// `"2025-13-45"` becomes 2026-02-14, `"0000-00-00"` becomes -0001-11-30 —
    /// so a malformed value would otherwise reach the caller as a plausible
    /// wrong date with nothing to catch it. Reading the parsed instant back
    /// as a GMT calendar day and comparing it with the digits written turns
    /// that rollover into an error, which the decoders surface as a
    /// `DecodingError` per ADR-0019's "everything else throws".
    ///
    /// The accepted set is otherwise unchanged: anything the strategy parsed
    /// and that names a real day still decodes to the same instant.
    static func theMovieDatabaseDayPrecisionDate(from dateString: String) throws -> Date {
        let date = try Date(dateString, strategy: theMovieDatabaseDateStrategy)

        let written = dateString.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        let parsed = gmtGregorianCalendar.dateComponents([.era, .year, .month, .day], from: date)

        guard
            written.count == 3,
            parsed.era == 1,
            parsed.year == written[0],
            parsed.month == written[1],
            parsed.day == written[2]
        else {
            throw DayPrecisionDateError.componentOutOfRange
        }

        return date
    }

    /// Auth date parsing (e.g. "2016-02-08 14:39:36 UTC").
    private static let theMovieDatabaseAuthDateStrategy = Date.ParseStrategy(
        format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits) UTC",
        locale: Locale(identifier: "en_US_POSIX"),
        timeZone: .gmt
    )

    static var theMovieDatabase: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            do {
                return try theMovieDatabaseDayPrecisionDate(from: dateString)
            } catch {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Date string is not a valid yyyy-MM-dd day: \(dateString). Underlying error: \(error)"
                )
            }
        }
        return decoder
    }

    /// ISO 8601 with fractional seconds (e.g. "2012-02-15T15:18:04.000Z").
    private static let iso8601FractionalStrategy = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// ISO 8601 with whole seconds (e.g. "2012-02-15T15:18:04Z").
    private static let iso8601Strategy = Date.ISO8601FormatStyle()

    /// The v4 API returns **three** date shapes, sometimes in one response:
    /// account-list summaries carry `"2026-08-06 23:26:00 UTC"`, list items
    /// carry `"1999-10-15"`, and account ratings carry ISO 8601
    /// `"2012-02-15T15:18:04.000Z"`. No v3 decoder handles all of them.
    ///
    /// The timestamp forms are tried first because the day-precision strategy
    /// cannot consume a timestamp that has already failed, and the fallback
    /// reuses the v3 day-precision strategy — including its GMT time zone — so
    /// the same `release_date` decodes to the same instant whichever API
    /// version fetched it.
    static var theMovieDatabaseV4: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            if let date = try? Date(dateString, strategy: theMovieDatabaseAuthDateStrategy) {
                return date
            }

            if let date = try? Date(dateString, strategy: iso8601FractionalStrategy) {
                return date
            }

            if let date = try? Date(dateString, strategy: iso8601Strategy) {
                return date
            }

            do {
                return try theMovieDatabaseDayPrecisionDate(from: dateString)
            } catch {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Date string matches none of yyyy-MM-dd HH:mm:ss UTC, ISO 8601 or yyyy-MM-dd: \(dateString). Underlying error: \(error)"
                )
            }
        }
        return decoder
    }

    static var theMovieDatabaseAuth: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            do {
                return try Date(dateString, strategy: theMovieDatabaseAuthDateStrategy)
            } catch {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Date string does not match format yyyy-MM-dd HH:mm:ss UTC: \(dateString). Underlying error: \(error)"
                )
            }
        }
        return decoder
    }

}

/// A day-precision date string that parsed only by rolling an out-of-range
/// component over (e.g. month 13, or 30 February).
private enum DayPrecisionDateError: Error {

    case componentOutOfRange

}
