//
//  CertificationService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining certification data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockCertificationService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol CertificationService: Sendable {

    ///
    /// Returns an up to date list of the officially supported movie certifications on TMDB.
    ///
    /// [TMDb API - Certifications: Movie
    /// Certifications](https://developer.themoviedb.org/reference/certification-movie-list)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A dictionary of movie certifications.
    ///
    func movieCertifications() async throws(TMDbError) -> [String: [Certification]]

    ///
    /// Returns an up to date list of the officially supported TV certifications on TMDB.
    ///
    /// [TMDb API - Certifications: TV
    /// Certifications](https://developer.themoviedb.org/reference/certifications-tv-list)
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A dictionary of TV series certifications.
    ///
    func tvSeriesCertifications() async throws(TMDbError) -> [String: [Certification]]

}
