//
//  ReleaseDateRange.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the range of release dates a list of movies covers.
///
public struct ReleaseDateRange: Codable, Equatable, Hashable, Sendable {

    ///
    /// Earliest release date in the range.
    ///
    public let minimum: Date

    ///
    /// Latest release date in the range.
    ///
    public let maximum: Date

    ///
    /// Creates a release date range object.
    ///
    /// - Parameters:
    ///    - minimum: Earliest release date in the range.
    ///    - maximum: Latest release date in the range.
    ///
    public init(minimum: Date, maximum: Date) {
        self.minimum = minimum
        self.maximum = maximum
    }

}
