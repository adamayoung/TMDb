//
//  PagedAsyncSequenceDroppedPageTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// A page whose every row was skipped while decoding is a *short* page, not the
/// last page — the sequence must walk past it rather than end (#505).
@Suite(.tags(.models))
struct PagedAsyncSequenceDroppedPageTests {

    typealias MockItem = PagedAsyncSequenceTests.MockItem

    @Test("continues past a page whose every row was dropped while decoding")
    func continuesPastAllDroppedPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            page == 2
                ? Self.allDroppedPage(page: page, totalPages: 3)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let items = try await Self.collect(PagedAsyncSequence(pageFetcher: pageFetcher))

        #expect(items.map(\.id) == [1, 2, 5, 6])
    }

    @Test("continues past consecutive all-dropped pages, including the first")
    func continuesPastConsecutiveAllDroppedPages() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            page < 3
                ? Self.allDroppedPage(page: page, totalPages: 3)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let items = try await Self.collect(PagedAsyncSequence(pageFetcher: pageFetcher))

        #expect(items.map(\.id) == [5, 6])
    }

    @Test("terminates at totalPages when every page is all-dropped")
    func terminatesWhenEveryPageIsAllDropped() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            return Self.allDroppedPage(page: page, totalPages: 4)
        }

        let items = try await Self.collect(PagedAsyncSequence(pageFetcher: pageFetcher))

        #expect(items.isEmpty)
        #expect(await recorder.count == 4)
    }

    @Test("ends on an all-dropped page when totalPages is unknown, so the walk stays bounded")
    func endsOnAllDroppedPageWithUnknownTotal() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            return page == 1
                ? MockItem.mockPageableList(page: page, totalPages: 0, itemsPerPage: 2)
                : Self.allDroppedPage(page: page, totalPages: 0)
        }

        let items = try await Self.collect(PagedAsyncSequence(pageFetcher: pageFetcher))

        #expect(items.map(\.id) == [1, 2])
        #expect(await recorder.count == 2)
    }

    @Test("still ends on a genuinely empty page")
    func stillEndsOnGenuinelyEmptyPage() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            return page == 2
                ? MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 0)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let items = try await Self.collect(PagedAsyncSequence(pageFetcher: pageFetcher))

        #expect(items.map(\.id) == [1, 2])
        #expect(await recorder.count == 2)
    }

    @Test("prefetchingNextPage continues past an all-dropped page")
    func prefetchContinuesPastAllDroppedPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            page == 2
                ? Self.allDroppedPage(page: page, totalPages: 3)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher).prefetchingNextPage()
        let items = try await Self.collect(sequence)

        #expect(items.map(\.id) == [1, 2, 5, 6])
    }

    @Test("deduplicating sequence continues past an all-dropped page")
    func deduplicatingContinuesPastAllDroppedPage() async throws {
        let pageFetcher: PagedAsyncSequence<MockItem>.PageFetcher = { page in
            page == 1
                ? Self.allDroppedPage(page: page, totalPages: 2)
                : MockItem.mockPageableList(page: page, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        let items = try await Self.collect(sequence)

        #expect(items.map(\.id) == [3, 4])
    }

}

extension PagedAsyncSequenceDroppedPageTests {

    private static func allDroppedPage(page: Int, totalPages: Int) -> PageableListResult<MockItem> {
        PageableListResult(
            page: page,
            results: [],
            totalResults: totalPages * 2,
            totalPages: totalPages,
            droppedItemCount: 2
        )
    }

    private static func collect(_ sequence: PagedAsyncSequence<MockItem>) async throws -> [MockItem] {
        var items: [MockItem] = []
        for try await item in sequence {
            items.append(item)
        }
        return items
    }

}
