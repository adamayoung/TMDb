//
//  ImageMetadata.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing image metadata.
///
public struct ImageMetadata: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// Image metadata's identifier (same as `filePath`).
    ///
    public var id: URL {
        filePath
    }

    ///
    /// Path of the image.
    ///
    /// To generate a full URL see <doc:/TMDb/GeneratingImageURLs>.
    ///
    public let filePath: URL

    ///
    /// Image width.
    ///
    public let width: Int

    ///
    /// Image height.
    ///
    public let height: Int

    ///
    /// Aspect ratio.
    ///
    public let aspectRatio: Float

    ///
    /// ISO 639-1 language code.
    ///
    public let languageCode: String?

    ///
    /// ISO 3166-1 country code.
    ///
    /// Together with ``languageCode`` this identifies regional artwork, for example
    /// telling a Brazilian Portuguese (`pt`, `BR`) poster apart from a European
    /// Portuguese (`pt`, `PT`) one. `nil` when the image has no region.
    ///
    public let countryCode: String?

    ///
    /// The average of user votes on this image.
    ///
    public let voteAverage: Float?

    ///
    /// The number of user votes on this image.
    ///
    public let voteCount: Int?

    ///
    /// The file type of the original image TMDb holds, such as `.svg` or `.png`.
    ///
    /// Sent for company and network logos. A logo whose original is a vector (`.svg`) is still
    /// served as a raster image at ``filePath``. `nil` for other image kinds.
    ///
    public let fileType: String?

    ///
    /// Creates an image metadata object.
    ///
    /// - Parameters:
    ///    - filePath: Path of the image.
    ///    - width: Image width.
    ///    - height: Image height.
    ///    - aspectRatio: Aspect ratio.
    ///    - voteAverage: The average of user votes on this image.
    ///    - voteCount: The number of user votes on this image.
    ///    - languageCode: ISO 639-1 language code.
    ///    - countryCode: ISO 3166-1 country code.
    ///    - fileType: The file type of the original image TMDb holds.
    ///
    public init(
        filePath: URL,
        width: Int,
        height: Int,
        aspectRatio: Float,
        voteAverage: Float?,
        voteCount: Int?,
        languageCode: String? = nil,
        countryCode: String? = nil,
        fileType: String? = nil
    ) {
        self.filePath = filePath
        self.width = width
        self.height = height
        self.aspectRatio = aspectRatio
        self.languageCode = languageCode
        self.countryCode = countryCode
        self.voteAverage = voteAverage
        self.voteCount = voteCount
        self.fileType = fileType
    }

}

extension ImageMetadata {

    private enum CodingKeys: String, CodingKey {
        case filePath
        case width
        case height
        case aspectRatio
        case languageCode = "iso6391"
        case countryCode = "iso31661"
        case voteAverage
        case voteCount
        case fileType
    }

}
