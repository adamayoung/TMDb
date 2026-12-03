//
//  CompanyService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining company data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockCompanyService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol CompanyService: Sendable {

    ///
    /// Returns a company's details
    ///
    /// [TMDb API - Companies: Details](https://developer.themoviedb.org/reference/company-details)
    ///
    /// - Parameter id: The identifier of the company.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Matching company.
    ///
    func details(forCompany id: Company.ID) async throws(TMDbError) -> Company

    ///
    /// Returns a company's alternative names.
    ///
    /// [TMDb API - Companies: Alternative Names](https://developer.themoviedb.org/reference/company-alternative-names)
    ///
    /// - Parameter id: The identifier of the company.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Matching company's alternative names.
    ///
    func alternativeNames(
        forCompany id: Company.ID
    ) async throws(TMDbError) -> CompanyAlternativeNameCollection

    ///
    /// Returns a company's images (logos).
    ///
    /// [TMDb API - Companies: Images](https://developer.themoviedb.org/reference/company-images)
    ///
    /// - Parameter id: The identifier of the company.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Matching company's image collection.
    ///
    func images(
        forCompany id: Company.ID
    ) async throws(TMDbError) -> CompanyImageCollection

}
