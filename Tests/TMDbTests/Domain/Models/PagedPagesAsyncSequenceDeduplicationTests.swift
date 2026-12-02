//
//  PagedPagesAsyncSequenceDeduplicationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

///
/// `deduplicatingByID` semantics of the page-level auto-pagination sequence (#488).
///
/// Split from `PagedPagesAsyncSequenceTests` to keep both files under the
/// 400-line limit. `MockItem` is shared from there.
///
@Suite(.tags(.models))
struct PagedPagesAsyncSequenceDeduplicationTests {

    private typealias MockItem = PagedPagesAsyncSequenceTests.MockItem

    @Test("deduplicating sequence stops at a page that adds no new results")
    func deduplicatingStopsAtPageAddingNoNewResults() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            // Ignores `page`, like `/person/{id}/tagged_images`.
            return MockItem.mockPageableList(page: 1, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var pages: [PageableListResult<MockItem>] = []

        for try await page in sequence {
            pages.append(page)
        }

        #expect(pages.count == 1)
        #expect(pages.first?.results.map(\.id) == [1, 2])
        #expect(await recorder.startedPages == [1, 2])
    }

    @Test("deduplicating sequence yields a page that adds at least one new result")
    func deduplicatingYieldsPageAddingNewResult() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            let ids = page == 1 ? [1, 2] : [2, 3]
            return PageableListResult(
                page: page,
                results: ids.map { MockItem(id: $0, name: "Item \($0)") },
                totalResults: 4,
                totalPages: 2
            )
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var pages: [PageableListResult<MockItem>] = []

        for try await page in sequence {
            pages.append(page)
        }

        #expect(pages.count == 2)
    }

    @Test("deduplicating sequence starts afresh on each iteration")
    func deduplicatingStartsAfreshOnEachIteration() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { _ in
            MockItem.mockPageableList(page: 1, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        var firstCount = 0
        var secondCount = 0

        for try await _ in sequence {
            firstCount += 1
        }
        for try await _ in sequence {
            secondCount += 1
        }

        #expect(firstCount == 1)
        #expect(secondCount == 1)
    }

    @Test("default sequence yields a repeated page")
    func defaultYieldsRepeatedPage() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { _ in
            MockItem.mockPageableList(page: 1, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher)
        var count = 0

        for try await _ in sequence {
            count += 1
        }

        #expect(count == 2)
    }

}
