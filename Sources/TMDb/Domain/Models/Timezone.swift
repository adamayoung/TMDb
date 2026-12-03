//
//  Timezone.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a timezone.
///
public struct Timezone: Codable, Equatable, Hashable, Sendable {

    ///
    /// ISO 3166-1 country code.
    ///
    public let countryCode: String

    ///
    /// Timezone zone names.
    ///
    public let zones: [String]

    ///
    /// Creates a timezone object.
    ///
    /// - Parameters:
    ///   - countryCode: ISO 3166-1 country code.
    ///   - zones: Timezone zone names.
    ///
    public init(countryCode: String, zones: [String]) {
        self.countryCode = countryCode
        self.zones = zones
    }

}

extension Timezone {

    /// `.convertFromSnakeCase` hands the decoder the camelCased key, so this raw
    /// value must be spelled that way — `iso31661`, not `iso_3166_1`.
    private enum CodingKeys: String, CodingKey {
        case countryCode = "iso31661"
        case zones
    }

}
