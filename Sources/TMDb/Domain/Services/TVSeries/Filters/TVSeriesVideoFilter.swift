//
//  TVSeriesVideoFilter.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A filter for fetching TV series videos.
///
public struct TVSeriesVideoFilter: Sendable {

    ///
    /// A list of language codes to filter videos by.
    ///
    /// Accepts ISO 639-1 language codes (`pt`) or locale codes (`pt-BR`). A locale code
    /// matches only videos for that region; see ``VideoMetadata/countryCode``.
    ///
    public let languages: [String]?

    ///
    /// Creates a TV series video filter.
    ///
    /// - Parameter languages: A list of ISO 639-1 language codes (`pt`) or locale codes (`pt-BR`)
    ///   to filter videos by.
    ///
    public init(languages: [String]? = nil) {
        self.languages = languages
    }

}
