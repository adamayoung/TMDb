//
//  NetworkLogo.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a TV network logo.
///
public struct NetworkLogo: Codable, Equatable, Hashable, Sendable {

    ///
    /// The file path for the logo image.
    ///
    /// To generate a full URL see <doc:/TMDb/GeneratingImageURLs>.
    ///
    public let filePath: URL

    ///
    /// The aspect ratio of the logo image.
    ///
    public let aspectRatio: Double

    ///
    /// The file type of the original logo TMDb holds, such as `.svg` or `.png`.
    ///
    /// A logo whose original is a vector (`.svg`) is still served as a raster image at
    /// ``filePath``.
    ///
    public let fileType: String?

    ///
    /// Creates a TV network logo.
    ///
    /// - Parameters:
    ///    - filePath: The file path for the logo image.
    ///    - aspectRatio: The aspect ratio of the logo image.
    ///    - fileType: The file type of the original logo TMDb holds.
    ///
    public init(filePath: URL, aspectRatio: Double, fileType: String? = nil) {
        self.filePath = filePath
        self.aspectRatio = aspectRatio
        self.fileType = fileType
    }

}
