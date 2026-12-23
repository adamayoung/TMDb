//
//  PagedAsyncSequence.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// An async sequence that yields individual items from paginated API endpoints.
///
/// `PagedAsyncSequence` wraps any paginated endpoint and yields individual items across all pages,
/// fetching pages lazily on demand. This eliminates manual pagination boilerplate and provides a
/// clean, Swift-native iteration pattern.
///
/// ## Example
///
/// ```swift
/// let client = TMDbClient(apiKey: "your-api-key")
///
/// // Iterate through all popular movies across all pages
/// for try await movie in client.movies.allPopular() {
///     print(movie.title)
///     if someCondition {
///         break // Stops fetching additional pages
///     }
/// }
/// ```
///
/// ## Behavior
///
/// - **Lazy fetching**: Pages are fetched only when needed, one at a time
/// - **Automatic termination**: Stops when reaching the last page (based on `totalPages`) or an empty page
/// - **Page limit**: Stops after page 500, the last one TMDb serves on most endpoints, even when it
///   reports a larger `totalPages`. The change lists are read up to page 20,000
/// - **Skipped rows**: A page left empty only because every row on it was skipped while decoding
///   (an unmodelled media type) does not end the sequence while `totalPages` is known — iteration
///   continues with the next page
/// - **Cancellation support**: Throws ``TMDbError/cancelled`` at the next element
///   when the task is cancelled, buffered or not
/// - **Error propagation**: Errors from the page fetcher propagate immediately and stop a
///   `for try await` loop. When driving an iterator by hand, calling `next()` again after an error
///   retries the page that failed
/// - **Early break**: Breaking from the loop stops fetching additional pages
///
/// ## Edge Cases
///
/// - **Empty first page**: Returns immediately with zero items
/// - **Unknown `totalPages` (`0`)**: Continues fetching until receiving an empty `results` array
/// - **Task cancellation**: Throws cancellation error and stops iteration
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public struct PagedAsyncSequence<Element: Codable & Identifiable & Equatable & Hashable & Sendable>:
AsyncSequence, Sendable {

    ///
    /// The type of element produced by this async sequence.
    ///
    public typealias Element = Element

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
    public typealias PageFetcher = @Sendable (Int) async throws -> PageableListResult<Element>

    private let pageFetcher: PageFetcher
    private let maximumPage: Int
    private let prefetchEnabled: Bool
    private let deduplicatesByID: Bool

    ///
    /// Creates a new paged async sequence.
    ///
    /// The sequence never asks for a page past 500, the last one TMDb serves on most endpoints.
    ///
    /// - Parameter pageFetcher: A closure that fetches a single page of results.
    ///
    public init(pageFetcher: @escaping PageFetcher) {
        self.init(pageFetcher: pageFetcher, prefetchEnabled: false, deduplicatesByID: false)
    }

    /// Creates a sequence that can skip items whose `id` an earlier page already yielded.
    ///
    /// With `deduplicatingByID`, a page whose items were *all* yielded before ends the
    /// sequence. That guards endpoints which ignore `page` and serve the same rows for
    /// every page (e.g. `/person/{id}/tagged_images`, #488).
    init(pageFetcher: @escaping PageFetcher, deduplicatingByID: Bool) {
        self.init(pageFetcher: pageFetcher, prefetchEnabled: false, deduplicatesByID: deduplicatingByID)
    }

    /// Creates a sequence for an endpoint that serves a different number of pages
    /// from TMDb's usual ``PagingPolicy/defaultMaximumPage``.
    init(maximumPage: Int, pageFetcher: @escaping PageFetcher) {
        self.init(
            pageFetcher: pageFetcher,
            maximumPage: maximumPage,
            prefetchEnabled: false,
            deduplicatesByID: false
        )
    }

    private init(
        pageFetcher: @escaping PageFetcher,
        maximumPage: Int = PagingPolicy.defaultMaximumPage,
        prefetchEnabled: Bool,
        deduplicatesByID: Bool
    ) {
        self.pageFetcher = pageFetcher
        self.maximumPage = maximumPage
        self.prefetchEnabled = prefetchEnabled
        self.deduplicatesByID = deduplicatesByID
    }

    ///
    /// Returns a copy of this sequence that prefetches the next page.
    ///
    /// With prefetch enabled, the next page begins fetching concurrently as the current page's last
    /// item is consumed, hiding inter-page network latency on long scans. The emitted items are
    /// identical to the default lazy sequence.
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
        Self(
            pageFetcher: pageFetcher,
            maximumPage: maximumPage,
            prefetchEnabled: true,
            deduplicatesByID: deduplicatesByID
        )
    }

    ///
    /// Creates an async iterator to iterate through elements.
    ///
    /// - Returns: An iterator for this sequence.
    ///
    public func makeAsyncIterator() -> Iterator {
        Iterator(
            pageFetcher: pageFetcher,
            maximumPage: maximumPage,
            prefetchEnabled: prefetchEnabled,
            deduplicatesByID: deduplicatesByID
        )
    }

}

@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public extension PagedAsyncSequence {

    ///
    /// An iterator that yields individual items from paginated results.
    ///
    struct Iterator: AsyncIteratorProtocol {

        private let pageFetcher: PageFetcher
        private let maximumPage: Int
        private let prefetchEnabled: Bool
        private var currentPage = 0
        private var totalPages: Int?
        private var buffer: [Element] = []
        private var bufferIndex = 0
        private var finished = false
        private var prefetchTask: Task<PageableListResult<Element>, Error>?
        private var prefetchedPage: Int?
        private let deduplicatesByID: Bool
        private var seenIDs: Set<Element.ID> = []

        init(
            pageFetcher: @escaping PageFetcher,
            maximumPage: Int,
            prefetchEnabled: Bool,
            deduplicatesByID: Bool
        ) {
            self.pageFetcher = pageFetcher
            self.maximumPage = maximumPage
            self.prefetchEnabled = prefetchEnabled
            self.deduplicatesByID = deduplicatesByID
        }

        ///
        /// Produces the next element in the sequence.
        ///
        /// - Returns: The next element, or `nil` if the sequence is exhausted.
        /// - Throws: ``TMDbError/cancelled`` when the task is cancelled;
        ///   otherwise whatever the page fetcher throws. A page fetcher supplied
        ///   by the caller keeps its own error type — only cancellation the
        ///   sequence itself observes is normalised.
        ///
        public mutating func next() async throws -> Element? {
            // If we're finished, return nil
            if finished {
                return nil
            }

            // Checked before the buffer is served, not just before a fetch:
            // otherwise a cancelled consumer keeps receiving up to a full page of
            // already-buffered items and never learns it was cancelled.
            guard !Task.isCancelled else {
                throw TMDbError.cancelled
            }

            // If buffer has remaining items, return the next one
            if bufferIndex < buffer.count {
                defer {
                    bufferIndex += 1
                    startPrefetchIfNeeded()
                }
                return buffer[bufferIndex]
            }

            guard var results = try await fetchNextNonEmptyPage() else {
                finished = true
                return nil
            }

            // Drop items an earlier page already yielded. A page that adds nothing
            // new means the endpoint is repeating itself, so end the sequence.
            if deduplicatesByID {
                results = results.filter { seenIDs.insert($0.id).inserted }
                guard !results.isEmpty else {
                    finished = true
                    return nil
                }
            }

            // Load the buffer with new items
            buffer = results
            bufferIndex = 0

            // Return the first item from the buffer
            defer {
                bufferIndex += 1
                startPrefetchIfNeeded()
            }
            return buffer[bufferIndex]
        }

        /// Fetches pages until one has results, returning `nil` when the walk ends.
        ///
        /// A page whose every row was skipped while decoding (an unmodelled
        /// `media_type`, counted in `droppedItemCount`) is *short*, not final, so
        /// the walk continues past it — otherwise one such page silently discards
        /// every later page (#505). It only continues while the endpoint reports
        /// `totalPages`, which keeps the walk bounded; with no reported total an
        /// all-dropped page still ends the sequence.
        private mutating func fetchNextNonEmptyPage() async throws -> [Element]? {
            while true {
                guard !Task.isCancelled else {
                    throw TMDbError.cancelled
                }

                guard hasNextPage else {
                    return nil
                }

                // Awaits an in-flight prefetch when present.
                let page = try await fetchNextPage()

                // Update total pages if not yet set. A non-positive `totalPages`
                // means the endpoint did not report a total, so leave the cap unset
                // and continue fetching until an empty page.
                if totalPages == nil, page.totalPages > 0 {
                    totalPages = page.totalPages
                }

                if !page.results.isEmpty {
                    return page.results
                }

                let isShortPage = page.droppedItemCount > 0 && totalPages != nil
                guard isShortPage else {
                    return nil
                }
            }
        }

        /// Whether the endpoint has a page after the last one fetched.
        private var hasNextPage: Bool {
            PagingPolicy.hasNextPage(after: currentPage, totalPages: totalPages, maximumPage: maximumPage)
        }

        /// Fetches the next page, consuming an in-flight prefetch if one exists.
        ///
        /// `currentPage` moves on only once the fetch has succeeded, so calling
        /// `next()` again after a failure asks for the same page (#557).
        private mutating func fetchNextPage() async throws -> PageableListResult<Element> {
            if let task = prefetchTask, let prefetchedPage {
                prefetchTask = nil
                self.prefetchedPage = nil
                // Forward consumer cancellation into the in-flight prefetch.
                let page = try await withTaskCancellationHandler {
                    try await task.value
                } onCancel: {
                    task.cancel()
                }
                currentPage = prefetchedPage
                return page
            }

            let nextPage = currentPage + 1
            let page = try await pageFetcher(nextPage)
            currentPage = nextPage
            return page
        }

        /// Starts a one-page lookahead once the current buffer's last item is served.
        private mutating func startPrefetchIfNeeded() {
            guard prefetchEnabled,
                  prefetchTask == nil,
                  !finished,
                  !buffer.isEmpty,
                  bufferIndex == buffer.count,
                  hasNextPage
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
