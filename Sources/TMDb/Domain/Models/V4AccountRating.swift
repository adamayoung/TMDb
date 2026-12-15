//
//  V4AccountRating.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing the rating a user gave a movie or TV series, as the v4
/// account endpoints report it.
///
public struct V4AccountRating: Codable, Equatable, Hashable, Sendable {

    ///
    /// The rating the user gave, from 0.5 to 10.
    ///
    public let value: Double

    ///
    /// When the user rated it.
    ///
    public let createdAt: Date?

    ///
    /// Creates an account rating object.
    ///
    /// - Parameters:
    ///    - value: The rating the user gave.
    ///    - createdAt: When the user rated it.
    ///
    public init(value: Double, createdAt: Date? = nil) {
        self.value = value
        self.createdAt = createdAt
    }

}
