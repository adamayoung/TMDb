//
//  PagedPagesAsyncSequencePageLimitTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// TMDb rejects pages past 500 on most endpoints, yet reports a larger
/// `total_pages` (#558). The walk must finish there rather than throw.
@Suite(.tags(.models))
struct PagedPagesAsyncSequencePageLimitTests {

    typealias MockItem = PagedAsyncSequenceTests.MockItem

    /// `0` is how an endpoint that reports no total arrives.
    @Test(
        "finishes at the last page TMDb serves",
        arguments: [1001, 0], [false, true]
    )
    func finishesAtLastServedPage(totalPages: Int, prefetches: Bool) async throws {
        let recorder = PageFetchRecorder()
        let sequence = PagedPagesAsyncSequence<MockItem> { page in
            await recorder.recordStart(page)
            return try Self.page(page, totalPages: totalPages, lastServedPage: 500)
        }

        let count = try await Self.count(prefetches ? sequence.prefetchingNextPage() : sequence)

        #expect(count == 500)
        #expect(await recorder.startedPages == Array(1 ... 500))
    }

    @Test("honours a different limit for an endpoint that serves more pages", arguments: [false, true])
    func honoursCustomLimit(prefetches: Bool) async throws {
        let recorder = PageFetchRecorder()
        let sequence = PagedPagesAsyncSequence<MockItem>(maximumPage: 600) { page in
            await recorder.recordStart(page)
            return try Self.page(page, totalPages: 700, lastServedPage: 600)
        }

        let count = try await Self.count(prefetches ? sequence.prefetchingNextPage() : sequence)

        #expect(count == 600)
        #expect(await recorder.count == 600)
    }

    @Test("leaves the reported totalPages as TMDb sent it")
    func leavesReportedTotalPagesUnchanged() async throws {
        let sequence = PagedPagesAsyncSequence<MockItem> { page in
            try Self.page(page, totalPages: 1001, lastServedPage: 500)
        }

        var iterator = sequence.makeAsyncIterator()
        let firstPage = try #require(try await iterator.next())

        #expect(firstPage.totalPages == 1001)
    }

}

extension PagedPagesAsyncSequencePageLimitTests {

    private static func page(
        _ page: Int,
        totalPages: Int,
        lastServedPage: Int
    ) throws -> PageableListResult<MockItem> {
        guard page <= lastServedPage else {
            throw TMDbError.badRequest()
        }

        return MockItem.mockPageableList(page: page, totalPages: totalPages, itemsPerPage: 1)
    }

    private static func count(_ sequence: PagedPagesAsyncSequence<MockItem>) async throws -> Int {
        try await sequence.reduce(0) { count, _ in count + 1 }
    }

}
