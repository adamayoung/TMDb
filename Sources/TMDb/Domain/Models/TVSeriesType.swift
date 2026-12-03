//
//  TVSeriesType.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a TV series' type, such as scripted or reality.
///
/// Read from ``TVSeries/type``, and used to filter
/// ``DiscoverService/tvSeries(filter:sortedBy:page:language:)`` by type.
///
public enum TVSeriesType: String, Codable, Equatable, Hashable, Sendable {

    ///
    /// Documentary.
    ///
    case documentary = "Documentary"

    ///
    /// News.
    ///
    case news = "News"

    ///
    /// Miniseries.
    ///
    case miniseries = "Miniseries"

    ///
    /// Reality.
    ///
    case reality = "Reality"

    ///
    /// Scripted.
    ///
    case scripted = "Scripted"

    ///
    /// Talk show.
    ///
    case talkShow = "Talk Show"

    ///
    /// Video.
    ///
    case video = "Video"

    ///
    /// Unknown.
    ///
    /// Used when TMDb returns a type this library does not yet model, so
    /// decoding a ``TVSeries`` does not fail on an unrecognised type.
    ///
    /// This value is **decode-only**. A ``DiscoverTVSeriesFilter`` whose
    /// ``DiscoverTVSeriesFilter/withType`` contains it makes
    /// ``DiscoverService/tvSeries(filter:sortedBy:page:language:)`` throw
    /// ``TMDbError/badRequest(_:)``, because it has no type code to send.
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
            try TVSeriesType(rawValue: decoder.singleValueContainer().decode(RawValue.self))
            ?? .unknown
    }

}

extension TVSeriesType {

    ///
    /// The code `/discover/tv`'s `with_type` parameter takes for this type.
    ///
    /// The discover filter numbers the same vocabulary `0`–`6` that `/tv/{id}`
    /// spells out as strings. ``unknown`` has no code; the discover service
    /// rejects it before a request is built.
    ///
    var discoverFilterCode: Int? {
        switch self {
        case .documentary: 0
        case .news: 1
        case .miniseries: 2
        case .reality: 3
        case .scripted: 4
        case .talkShow: 5
        case .video: 6
        case .unknown: nil
        }
    }

}
