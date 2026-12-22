//
//  APIConfigurationProvider.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Supplies the API configuration to `APIConfigurationStore`.
///
/// Separate from the public ``ConfigurationService`` so that the store can ask
/// for a fetch no HTTP cache answers, without adding that choice to the public
/// API.
///
package protocol APIConfigurationProvider: Sendable {

    ///
    /// Returns the API configuration.
    ///
    /// - Parameter ignoringCachedResponse: Whether the configuration must come
    ///   from TMDb even if an HTTP cache holds a response that is still fresh.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The API configuration.
    ///
    func apiConfiguration(ignoringCachedResponse: Bool) async throws(TMDbError) -> APIConfiguration

}
