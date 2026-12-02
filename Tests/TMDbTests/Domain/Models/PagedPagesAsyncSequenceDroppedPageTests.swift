//
//  PagedPagesAsyncSequenceDroppedPageTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// A page whose every row was skipped while decoding is a *short* page, not the
/// last page — the sequence yields it and walks on rather than ending (#505).
@Suite(.tags(.models))
struct PagedPagesAsyncSequenceDroppedPageTests {

    typealias MockItem = PagedPagesAsyncSequenceTests.MockItem

    @Test("yields an all-dropped page and continues to the next page")
    func yieldsAllDroppedPageAndContinues() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            page == 2
                ? Self.allDroppedPage(page: page, totalPages: 3)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let pages = try await Self.collect(PagedPagesAsyncSequence(pageFetcher: pageFetcher))

        #expect(pages.map(\.page) == [1, 2, 3])
        #expect(pages.map(\.results.count) == [2, 0, 2])
    }

    @Test("terminates at totalPages when every page is all-dropped")
    func terminatesWhenEveryPageIsAllDropped() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            return Self.allDroppedPage(page: page, totalPages: 4)
        }

        let pages = try await Self.collect(PagedPagesAsyncSequence(pageFetcher: pageFetcher))

        #expect(pages.map(\.page) == [1, 2, 3, 4])
        #expect(await recorder.count == 4)
    }

    @Test("ends on an all-dropped page when totalPages is unknown, so the walk stays bounded")
    func endsOnAllDroppedPageWithUnknownTotal() async throws {
        let recorder = PageFetchRecorder()
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            await recorder.recordStart(page)
            return page == 1
                ? MockItem.mockPageableList(page: page, totalPages: 0, itemsPerPage: 2)
                : Self.allDroppedPage(page: page, totalPages: 0)
        }

        let pages = try await Self.collect(PagedPagesAsyncSequence(pageFetcher: pageFetcher))

        #expect(pages.map(\.page) == [1])
        #expect(await recorder.count == 2)
    }

    @Test("still ends on a genuinely empty page")
    func stillEndsOnGenuinelyEmptyPage() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            page == 2
                ? MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 0)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let pages = try await Self.collect(PagedPagesAsyncSequence(pageFetcher: pageFetcher))

        #expect(pages.map(\.page) == [1])
    }

    @Test("prefetchingNextPage yields an all-dropped page and continues")
    func prefetchYieldsAllDroppedPageAndContinues() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            page == 2
                ? Self.allDroppedPage(page: page, totalPages: 3)
                : MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 2)
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher).prefetchingNextPage()
        let pages = try await Self.collect(sequence)

        #expect(pages.map(\.page) == [1, 2, 3])
    }

    @Test("deduplicating sequence yields an all-dropped page and continues")
    func deduplicatingYieldsAllDroppedPageAndContinues() async throws {
        let pageFetcher: PagedPagesAsyncSequence<MockItem>.PageFetcher = { page in
            page == 1
                ? Self.allDroppedPage(page: page, totalPages: 2)
                : MockItem.mockPageableList(page: page, totalPages: 2, itemsPerPage: 2)
        }

        let sequence = PagedPagesAsyncSequence(pageFetcher: pageFetcher, deduplicatingByID: true)
        let pages = try await Self.collect(sequence)

        #expect(pages.map(\.page) == [1, 2])
        #expect(pages.map(\.results.count) == [0, 2])
    }

}

extension PagedPagesAsyncSequenceDroppedPageTests {

    private static func allDroppedPage(page: Int, totalPages: Int) -> PageableListResult<MockItem> {
        PageableListResult(
            page: page,
            results: [],
            totalResults: totalPages * 2,
            totalPages: totalPages,
            droppedItemCount: 2
        )
    }

    private static func collect(
        _ sequence: PagedPagesAsyncSequence<MockItem>
    ) async throws -> [PageableListResult<MockItem>] {
        var pages: [PageableListResult<MockItem>] = []
        for try await page in sequence {
            pages.append(page)
        }
        return pages
    }

}
