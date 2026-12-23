//
//  PagingPolicy.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

/// Shared decision for when a page walk ends in ``PagedAsyncSequence`` and
/// ``PagedPagesAsyncSequence``, keeping the termination rule in one place for
/// both the walk itself and its opt-in lookahead prefetch.
enum PagingPolicy {

    /// The last page TMDb serves on most endpoints.
    ///
    /// A page past it answers HTTP 400, even though `total_pages` is reported
    /// above it: `/discover/movie` reports 1,001 (#558).
    static let defaultMaximumPage = 500

    /// The last page TMDb serves on the change lists (`/movie/changes`,
    /// `/tv/changes` and `/person/changes`), which go further than the rest.
    static let changesMaximumPage = 20000

    ///
    /// Whether there is another page worth asking for.
    ///
    /// - Parameters:
    ///    - page: The last page fetched, or `0` before the first.
    ///    - totalPages: The reported total page count, or `nil` when unknown,
    ///      in which case an empty page ends the walk.
    ///    - maximumPage: The last page the endpoint serves, whatever total it
    ///      reports.
    ///
    /// - Returns: `true` if the next page should be fetched.
    ///
    static func hasNextPage(after page: Int, totalPages: Int?, maximumPage: Int) -> Bool {
        page < min(totalPages ?? maximumPage, maximumPage)
    }

}
