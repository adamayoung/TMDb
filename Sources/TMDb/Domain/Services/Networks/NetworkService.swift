//
//  NetworkService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining TV network data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockNetworkService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol NetworkService: Sendable {

    ///
    /// Returns a TV network's details.
    ///
    /// [TMDb API - Networks: Details](https://developer.themoviedb.org/reference/network-details)
    ///
    /// - Parameter id: The identifier of the TV network.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The matching TV network.
    ///
    func details(forNetwork id: Network.ID) async throws(TMDbError) -> Network

    ///
    /// Returns a TV network's alternative names.
    ///
    /// [TMDb API - Networks: Alternative Names](https://developer.themoviedb.org/reference/details-copy)
    ///
    /// - Parameter id: The identifier of the TV network.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The alternative names for the TV network.
    ///
    func alternativeNames(
        forNetwork id: Network.ID
    ) async throws(TMDbError) -> [NetworkAlternativeName]

    ///
    /// Returns a TV network's logos.
    ///
    /// [TMDb API - Networks: Images](https://developer.themoviedb.org/reference/alternative-names-copy)
    ///
    /// - Parameter id: The identifier of the TV network.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The logos for the TV network.
    ///
    func images(forNetwork id: Network.ID) async throws(TMDbError) -> [NetworkLogo]

}
