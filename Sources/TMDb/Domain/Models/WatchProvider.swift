//
//  WatchProvider.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A model representing a watch provider.
///
public struct WatchProvider: Identifiable, Codable, Equatable, Hashable, Sendable {

    ///
    /// Watch Provider identifier.
    ///
    public let id: Int

    ///
    /// Watch Provider Name.
    ///
    public let name: String

    ///
    /// Watch Provider logo path.
    ///
    /// To generate a full URL see <doc:/TMDb/GeneratingImageURLs>.
    ///
    public let logoPath: URL?

    ///
    /// Display priority for ordering providers.
    ///
    public let displayPriority: Int?

    ///
    /// Display priorities for ordering providers, keyed by ISO 3166-1 country code.
    ///
    /// Returned by the watch provider catalogue (``WatchProviderService/movieWatchProviders(filter:language:)``
    /// and ``WatchProviderService/tvSeriesWatchProviders(filter:language:)``), where a provider's
    /// order differs per country. `nil` where TMDb sends no per-country priorities, such as on a
    /// movie's or TV series' own watch providers.
    ///
    /// To order providers for one country, use ``displayPriority(forCountry:)``.
    ///
    public let displayPriorities: [String: Int]?

    ///
    /// Creates a watch provider object.
    ///
    /// - Parameters:
    ///    - id: Watch Provider identifier.
    ///    - name: Watch Provider name.
    ///    - logoPath: Watch Provider logo path.
    ///    - displayPriority: Display priority for ordering providers.
    ///    - displayPriorities: Display priorities for ordering providers, keyed by ISO 3166-1
    ///      country code.
    ///
    public init(
        id: Int,
        name: String,
        logoPath: URL? = nil,
        displayPriority: Int? = nil,
        displayPriorities: [String: Int]? = nil
    ) {
        self.id = id
        self.name = name
        self.logoPath = logoPath
        self.displayPriority = displayPriority
        self.displayPriorities = displayPriorities
    }

}

public extension WatchProvider {

    ///
    /// Returns the display priority for ordering this provider in a country.
    ///
    /// Uses the country's entry in ``displayPriorities`` when there is one, and falls back to
    /// the global ``displayPriority`` otherwise.
    ///
    /// - Parameter countryCode: An ISO 3166-1 country code, such as `GB`.
    ///
    /// - Returns: The display priority for the country, or `nil` if TMDb sent none.
    ///
    func displayPriority(forCountry countryCode: String) -> Int? {
        displayPriorities?[countryCode] ?? displayPriority
    }

}

extension WatchProvider {

    private enum CodingKeys: String, CodingKey {
        case id = "providerId"
        case name = "providerName"
        case logoPath
        case displayPriority
        case displayPriorities
    }

}
