//
//  PagedAsyncSequenceDeduplicationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// `deduplicatingByID` semantics of the item-level auto-pagination sequence (#488).
///
/// Split from `PagedAsyncSequenceTests` to keep both files under the
/// 400-line limit. `MockItem` is shared from there.
///
@Suite(.tags(.models))
struct PagedAsyncSequenceDeduplicationTests {

    private typealias MockItem = PagedAsyncSequenceTests.MockItem

    @Test("deduplicating sequence yields each item once when the endpoint repeats a page")
    func deduplicatingYieldsEachItemOnceWhenPageRepeats() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            // Ignores `page`, like `/person/{id}/tagged_images`.
            return MockItem.mockPageableList(page: 1, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var items: [MockItem] = []

        for try await item in sequence {
            items.append(item)
        }

        #expect(items.map(\.id) == [1, 2])
        // Page 2 adds nothing new, so the sequence stops there rather than walking to page 3.
        #expect(await recorder.startedPages == [1, 2])
    }

    @Test("deduplicating sequence yields only the unseen items of a partially repeated page")
    func deduplicatingYieldsOnlyUnseenItemsOfPartiallyRepeatedPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            let ids = page == 1 ? [1, 2, 3] : [2, 3, 4]
            return PageableListResult(
                page: page,
                results: ids.map { MockItem(id: $0, name: "Item \($0)") },
                totalResults: 6,
                totalPages: 2
            )
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var items: [MockItem] = []

        for try await item in sequence {
            items.append(item)
        }

        #expect(items.map(\.id) == [1, 2, 3, 4])
    }

    @Test("deduplicating sequence yields every item of distinct pages")
    func deduplicatingYieldsEveryItemOfDistinctPages() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var items: [MockItem] = []

        for try await item in sequence {
            items.append(item)
        }

        #expect(items.map(\.id) == [1, 2, 3, 4, 5, 6])
    }

    @Test("deduplicating sequence starts afresh on each iteration")
    func deduplicatingStartsAfreshOnEachIteration() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { _ in
            MockItem.mockPageableList(page: 1, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var first: [MockItem] = []
        var second: [MockItem] = []

        for try await item in sequence {
            first.append(item)
        }
        for try await item in sequence {
            second.append(item)
        }

        #expect(first.map(\.id) == [1, 2])
        #expect(second.map(\.id) == [1, 2])
    }

    @Test("deduplicating survives prefetchingNextPage")
    func deduplicatingSurvivesPrefetchingNextPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { _ in
            MockItem.mockPageableList(page: 1, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
            .prefetchingNextPage()
        var items: [MockItem] = []

        for try await item in sequence {
            items.append(item)
        }

        #expect(items.map(\.id) == [1, 2])
    }

    @Test("default sequence does not deduplicate a repeated page")
    func defaultDoesNotDeduplicateRepeatedPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { _ in
            MockItem.mockPageableList(page: 1, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher)
        var items: [MockItem] = []

        for try await item in sequence {
            items.append(item)
        }

        #expect(items.map(\.id) == [1, 2, 1, 2])
    }

}
