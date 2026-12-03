//
//  TVSeriesStatus.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a TV series' production status.
///
/// Read from ``TVSeries/status``, and used to filter
/// ``DiscoverService/tvSeries(filter:sortedBy:page:language:)`` by status.
///
public enum TVSeriesStatus: String, Codable, Equatable, Hashable, Sendable {

    ///
    /// Returning series.
    ///
    case returning = "Returning Series"

    ///
    /// Planned.
    ///
    case planned = "Planned"

    ///
    /// In production.
    ///
    case inProduction = "In Production"

    ///
    /// Ended.
    ///
    case ended = "Ended"

    ///
    /// Cancelled.
    ///
    case cancelled = "Canceled"

    ///
    /// Pilot.
    ///
    case pilot = "Pilot"

    ///
    /// Unknown.
    ///
    /// Used when TMDb returns a status this library does not yet model, so
    /// decoding a ``TVSeries`` does not fail on an unrecognised status.
    ///
    /// This value is **decode-only**. A ``DiscoverTVSeriesFilter`` whose
    /// ``DiscoverTVSeriesFilter/withStatus`` contains it makes
    /// ``DiscoverService/tvSeries(filter:sortedBy:page:language:)`` throw
    /// ``TMDbError/badRequest(_:)``, because it has no status code to send.
    ///
    case unknown

    ///
    /// Creates a new instance by decoding from the given decoder.
    ///
    /// An unrecognised raw value decodes to ``unknown`` rather than throwing.
    ///
    /// - Parameter decoder: The decoder to read data from.
    ///
    /// - Throws: `DecodingError.typeMismatch` if the encountered encoded value is not convertible to
    /// the requested type.
    /// - Throws: `DecodingError.valueNotFound` if self has a null entry.
    ///
    public init(from decoder: Decoder) throws {
        self =
            try TVSeriesStatus(rawValue: decoder.singleValueContainer().decode(RawValue.self))
            ?? .unknown
    }

}

extension TVSeriesStatus {

    ///
    /// The code `/discover/tv`'s `with_status` parameter takes for this status.
    ///
    /// The discover filter numbers the same vocabulary `0`–`5` that `/tv/{id}`
    /// spells out as strings. ``unknown`` has no code; the discover service
    /// rejects it before a request is built.
    ///
    var discoverFilterCode: Int? {
        switch self {
        case .returning: 0
        case .planned: 1
        case .inProduction: 2
        case .ended: 3
        case .cancelled: 4
        case .pilot: 5
        case .unknown: nil
        }
    }

}
