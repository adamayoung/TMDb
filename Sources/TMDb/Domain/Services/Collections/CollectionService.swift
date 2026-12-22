//
//  CollectionService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining collections from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockCollectionService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol CollectionService: Sendable {

    ///
    /// Returns the primary information about a collection.
    ///
    /// [TMDb API - Collections: Details](https://developer.themoviedb.org/reference/collection-details)
    ///
    /// - Parameters:
    ///    - collectionID: The identifier of the collection.
    ///    - language: ISO 639-1 language code to display results in. Defaults to the client's configured default
    /// language.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The matching collection.
    ///
    func details(
        forCollection collectionID: Collection.ID,
        language: String?
    ) async throws(TMDbError) -> Collection

    ///
    /// Returns the images that belong to a collection.
    ///
    /// [TMDb API - Collections: Images](https://developer.themoviedb.org/reference/collection-images)
    ///
    /// - Parameters:
    ///    - collectionID: The identifier of the collection.
    ///    - languages: ISO 639-1 language codes to filter images. Defaults to all languages. Any
    ///      region suffix (such as the `BR` in `pt-BR`) is dropped; filter the results by
    ///      ``ImageMetadata/countryCode`` to pick regional artwork.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Collection of images for the matching collection.
    ///
    func images(
        forCollection collectionID: Collection.ID,
        languages: [String]?
    ) async throws(TMDbError) -> CollectionImageCollection

    ///
    /// Returns the translations that belong to a collection.
    ///
    /// [TMDb API - Collections: Translations](https://developer.themoviedb.org/reference/collection-translations)
    ///
    /// - Parameter collectionID: The identifier of the collection.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Translations for the matching collection.
    ///
    func translations(forCollection collectionID: Collection.ID) async throws(TMDbError)
        -> [CollectionTranslation]

}
