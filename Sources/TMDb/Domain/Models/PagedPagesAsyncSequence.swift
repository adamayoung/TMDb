//
//  PagedPagesAsyncSequence.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// An async sequence that yields entire pages from paginated API endpoints.
///
/// `PagedPagesAsyncSequence` wraps any paginated endpoint and yields entire `PageableListResult<Result>`
/// pages, fetching pages lazily on demand. This is useful when you need access to page metadata
/// (page number, total results, etc.) in addition to the items.
///
/// ## Example
///
/// ```swift
/// let client = TMDbClient(apiKey: "your-api-key")
///
/// // Iterate through pages of popular movies
/// for try await page in client.movies.allPopularPages() {
///     print("Page \(page.page ?? 0) of \(page.totalPages ?? 0)")
///     print("Total results: \(page.totalResults ?? 0)")
///     for movie in page.results {
///         print("  - \(movie.title)")
///     }
/// }
/// ```
///
/// ## Behavior
///
/// - **Lazy fetching**: Pages are fetched only when needed, one at a time
/// - **Automatic termination**: Stops when reaching the last page (based on `totalPages`) or an empty page
/// - **Skipped rows**: A page left empty only because every row on it was skipped while decoding
///   (an unmodelled media type) is yielded, empty, and does not end the sequence while `totalPages`
///   is known
/// - **Cancellation support**: Throws ``TMDbError/cancelled`` at the next page
///   boundary when the task is cancelled
/// - **Error propagation**: Errors from the page fetcher propagate immediately and stop iteration
/// - **Early break**: Breaking from the loop stops fetching additional pages
///
/// ## Edge Cases
///
/// - **Empty first page**: Returns immediately with zero pages
/// - **Nil totalPages**: Continues fetching until receiving an empty `results` array
/// - **Task cancellation**: Throws cancellation error and stops iteration
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public struct PagedPagesAsyncSequence<
    Result: Codable & Identifiable & Equatable & Hashable & Sendable
>: AsyncSequence, Sendable {

    ///
    /// The type of element produced by this async sequence.
    ///
    public typealias Element = PageableListResult<Result>

    ///
    /// The type of async iterator used to iterate through elements.
    ///
    public typealias AsyncIterator = Iterator

    ///
    /// A closure that fetches a single page of results.
    ///
    /// - Parameter page: The page number to fetch (1-based).
    /// - Returns: A `PageableListResult` containing the requested page.
    /// - Throws: Any error encountered during the fetch operation.
    ///
    public typealias PageFetcher = @Sendable (Int) async throws -> PageableListResult<Result>

    private let pageFetcher: PageFetcher
    private let prefetchEnabled: Bool
    private let deduplicatesByID: Bool

    ///
    /// Creates a new paged pages async sequence.
    ///
    /// - Parameter pageFetcher: A closure that fetches a single page of results.
    ///
    public init(pageFetcher: @escaping PageFetcher) {
        self.init(pageFetcher: pageFetcher, prefetchEnabled: false, deduplicatesByID: false)
    }

    /// Creates a sequence that can stop at a page adding no result an earlier page lacked.
    ///
    /// With `deduplicatingByID`, a page whose results were *all* seen on earlier pages ends
    /// the sequence instead of being yielded. That guards endpoints which ignore `page` and
    /// serve the same rows for every page (e.g. `/person/{id}/tagged_images`, #488). Pages
    /// that are yielded are passed through unchanged.
    init(pageFetcher: @escaping PageFetcher, deduplicatingByID: Bool) {
        self.init(pageFetcher: pageFetcher, prefetchEnabled: false, deduplicatesByID: deduplicatingByID)
    }

    private init(pageFetcher: @escaping PageFetcher, prefetchEnabled: Bool, deduplicatesByID: Bool) {
        self.pageFetcher = pageFetcher
        self.prefetchEnabled = prefetchEnabled
        self.deduplicatesByID = deduplicatesByID
    }

    ///
    /// Returns a copy of this sequence that prefetches the next page.
    ///
    /// With prefetch enabled, the next page begins fetching concurrently as soon as the current page
    /// is yielded, hiding inter-page network latency on long scans. The emitted pages are identical
    /// to the default lazy sequence.
    ///
    /// - Important: Prefetch is opt-in because it trades up to **one** speculative request for lower
    /// latency. On an early `break` at most one in-flight prefetch may run to completion (the
    /// value-type iterator has no `deinit` to cancel it on drop). The sequence must be iterated by a
    /// **single consumer** — the standard `AsyncIteratorProtocol` contract; sharing one iterator
    /// across tasks is not supported.
    ///
    /// - Returns: A sequence that prefetches one page ahead while iterating.
    ///
    public func prefetchingNextPage() -> Self {
        Self(pageFetcher: pageFetcher, prefetchEnabled: true, deduplicatesByID: deduplicatesByID)
    }

    ///
    /// Creates an async iterator to iterate through pages.
    ///
    /// - Returns: An iterator for this sequence.
    ///
    public func makeAsyncIterator() -> Iterator {
        Iterator(pageFetcher: pageFetcher, prefetchEnabled: prefetchEnabled, deduplicatesByID: deduplicatesByID)
    }

}

@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public extension PagedPagesAsyncSequence {

    ///
    /// An iterator that yields entire pages from paginated results.
    ///
    struct Iterator: AsyncIteratorProtocol {

        private let pageFetcher: PageFetcher
        private let prefetchEnabled: Bool
        private var currentPage = 0
        private var totalPages: Int?
        private var finished = false
        private var prefetchTask: Task<PageableListResult<Result>, Error>?
        private var prefetchedPage: Int?
        private let deduplicatesByID: Bool
        private var seenIDs: Set<Result.ID> = []

        init(pageFetcher: @escaping PageFetcher, prefetchEnabled: Bool, deduplicatesByID: Bool) {
            self.pageFetcher = pageFetcher
            self.prefetchEnabled = prefetchEnabled
            self.deduplicatesByID = deduplicatesByID
        }

        ///
        /// Produces the next page in the sequence.
        ///
        /// - Returns: The next page, or `nil` if the sequence is exhausted.
        /// - Throws: ``TMDbError/cancelled`` when the task is cancelled;
        ///   otherwise whatever the page fetcher throws. A page fetcher supplied
        ///   by the caller keeps its own error type — only cancellation the
        ///   sequence itself observes is normalised.
        ///
        public mutating func next() async throws -> PageableListResult<Result>? {
            // If we're finished, return nil
            if finished {
                return nil
            }

            // Check for cancellation before fetching the next page
            guard !Task.isCancelled else {
                throw TMDbError.cancelled
            }

            // Check if we've reached the last page
            if let totalPages, currentPage >= totalPages {
                finished = true
                return nil
            }

            // Fetch the next page (awaiting an in-flight prefetch when present)
            let page = try await fetchNextPage()

            // Update total pages if not yet set. A non-positive `totalPages`
            // means the endpoint did not report a total, so leave the cap unset
            // and continue fetching until an empty page.
            if totalPages == nil, page.totalPages > 0 {
                totalPages = page.totalPages
            }

            // An empty page ends the walk, unless it is empty only because every
            // row on it was skipped while decoding: that page is short, not final,
            // so yield it and carry on (#505). Only while the endpoint reports
            // `totalPages`, which keeps the walk bounded.
            let isShortPage = page.droppedItemCount > 0 && totalPages != nil
            if page.results.isEmpty, !isShortPage {
                finished = true
                return nil
            }

            // A page that adds no result an earlier page lacked means the endpoint
            // is repeating itself, so end the sequence instead of yielding it. A
            // short page (above) has no results to compare, so it passes through.
            if deduplicatesByID, !page.results.isEmpty {
                let newResults = page.results.filter { seenIDs.insert($0.id).inserted }
                guard !newResults.isEmpty else {
                    finished = true
                    return nil
                }
            }

            // Prefetch the next page as this one is yielded.
            startPrefetchIfNeeded()
            return page
        }

        /// Fetches the next page, consuming an in-flight prefetch if one exists.
        private mutating func fetchNextPage() async throws -> PageableListResult<Result> {
            if let task = prefetchTask, let prefetchedPage {
                prefetchTask = nil
                self.prefetchedPage = nil
                currentPage = prefetchedPage
                // Forward consumer cancellation into the in-flight prefetch.
                return try await withTaskCancellationHandler {
                    try await task.value
                } onCancel: {
                    task.cancel()
                }
            }

            currentPage += 1
            return try await pageFetcher(currentPage)
        }

        /// Starts a one-page lookahead as the current page is yielded.
        private mutating func startPrefetchIfNeeded() {
            guard prefetchEnabled,
                  prefetchTask == nil,
                  !finished,
                  PrefetchPolicy.shouldPrefetchNext(currentPage: currentPage, totalPages: totalPages)
            else {
                return
            }

            let nextPage = currentPage + 1
            let fetcher = pageFetcher
            prefetchedPage = nextPage
            prefetchTask = Task { try await fetcher(nextPage) }
        }

    }

}
