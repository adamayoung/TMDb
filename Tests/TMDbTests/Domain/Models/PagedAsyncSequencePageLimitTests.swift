//
//  PagedAsyncSequencePageLimitTests.swift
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
struct PagedAsyncSequencePageLimitTests {

    typealias MockItem = PagedAsyncSequenceTests.MockItem

    /// `0` is how an endpoint that reports no total arrives.
    @Test(
        "finishes at the last page TMDb serves",
        arguments: [1001, 0], [false, true]
    )
    func finishesAtLastServedPage(totalPages: Int, prefetches: Bool) async throws {
        let recorder = PageFetchRecorder()
        let sequence = PagedAsyncSequence<MockItem> { page in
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
        let sequence = PagedAsyncSequence<MockItem>(maximumPage: 600) { page in
            await recorder.recordStart(page)
            return try Self.page(page, totalPages: 700, lastServedPage: 600)
        }

        let count = try await Self.count(prefetches ? sequence.prefetchingNextPage() : sequence)

        #expect(count == 600)
        #expect(await recorder.count == 600)
    }

}

extension PagedAsyncSequencePageLimitTests {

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

    private static func count(_ sequence: PagedAsyncSequence<MockItem>) async throws -> Int {
        try await sequence.reduce(0) { count, _ in count + 1 }
    }

}
