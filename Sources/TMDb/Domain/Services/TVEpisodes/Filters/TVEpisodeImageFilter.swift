//
//  TVEpisodeImageFilter.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A filter for fetching TV episode images.
///
public struct TVEpisodeImageFilter: Sendable {

    ///
    /// A list of ISO 639-1 language codes to filter images by.
    ///
    /// Any region suffix is dropped before the request is sent, so `pt-BR` matches every
    /// Portuguese image (Brazilian and European alike), and images with no language are
    /// always included. To pick regional artwork, filter the results by
    /// ``ImageMetadata/countryCode``.
    ///
    public let languages: [String]?

    ///
    /// Creates a TV episode image filter.
    ///
    /// - Parameter languages: A list of ISO 639-1 language codes to filter images by. Any region
    ///   suffix (such as the `BR` in `pt-BR`) is dropped.
    ///
    public init(languages: [String]? = nil) {
        self.languages = languages
    }

}
