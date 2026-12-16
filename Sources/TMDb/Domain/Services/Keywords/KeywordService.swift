//
//  KeywordService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// Provides an interface for obtaining keyword data from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockKeywordService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol KeywordService: Sendable {

    ///
    /// Returns a keyword's details.
    ///
    /// [TMDb API - Keywords: Details](https://developer.themoviedb.org/reference/keyword-details)
    ///
    /// - Parameter keywordID: The identifier of the keyword.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Matching keyword.
    ///
    func details(forKeyword keywordID: Keyword.ID) async throws(TMDbError) -> Keyword

    ///
    /// Returns a list of movies for a keyword.
    ///
    /// [TMDb API - Keywords: Movies](https://developer.themoviedb.org/reference/keyword-movies)
    ///
    /// - Important: TMDb has deprecated this endpoint and may remove it. Use
    ///   ``DiscoverService/movies(filter:sortedBy:page:language:)`` with a
    ///   ``DiscoverMovieFilter`` whose ``DiscoverMovieFilter/keywords`` holds the
    ///   keyword identifier instead.
    ///
    /// - Parameters:
    ///   - keywordID: The identifier of the keyword.
    ///   - page: The page of results to return.
    ///   - language: ISO 639-1 language code to display results in. Defaults to `en`.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of movies.
    ///
    @available(
        *,
        deprecated,
        message: "Deprecated by TMDb. Use DiscoverService.movies(filter:) with DiscoverMovieFilter.keywords."
    )
    func movies(
        forKeyword keywordID: Keyword.ID,
        page: Int?,
        language: String?
    ) async throws(TMDbError) -> MoviePageableList

}

public extension KeywordService {

    ///
    /// Returns a list of movies for a keyword.
    ///
    /// [TMDb API - Keywords: Movies](https://developer.themoviedb.org/reference/keyword-movies)
    ///
    /// - Important: TMDb has deprecated this endpoint and may remove it. Use
    ///   ``DiscoverService/movies(filter:sortedBy:page:language:)`` with a
    ///   ``DiscoverMovieFilter`` whose ``DiscoverMovieFilter/keywords`` holds the
    ///   keyword identifier instead.
    ///
    /// - Parameter keywordID: The identifier of the keyword.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A pageable list of movies.
    ///
    @available(
        *,
        deprecated,
        message: "Deprecated by TMDb. Use DiscoverService.movies(filter:) with DiscoverMovieFilter.keywords."
    )
    func movies(forKeyword keywordID: Keyword.ID) async throws(TMDbError) -> MoviePageableList {
        try await movies(forKeyword: keywordID, page: nil, language: nil)
    }

}
