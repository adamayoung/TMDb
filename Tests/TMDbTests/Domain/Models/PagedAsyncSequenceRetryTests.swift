//
//  PagedAsyncSequenceRetryTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

/// Calling `next()` again after it throws must ask for the page that failed,
/// not the one after it (#557).
@Suite(.tags(.models))
struct PagedAsyncSequenceRetryTests {

    typealias MockItem = PagedAsyncSequenceTests.MockItem

    @Test("next() after a failed page fetches that page again", arguments: [1, 2, 3], [false, true])
    func nextAfterFailureRetriesPage(failingPage: Int, prefetches: Bool) async throws {
        let fetcher = FlakyPageFetcher(failingPage: failingPage, failureCount: 2)
        let sequence = PagedAsyncSequence<MockItem> { try await fetcher.fetch($0) }
        var iterator = (prefetches ? sequence.prefetchingNextPage() : sequence).makeAsyncIterator()

        var ids: [Int] = []
        var failures = 0
        while ids.count + failures < 10 {
            do {
                guard let item = try await iterator.next() else {
                    break
                }
                ids.append(item.id)
            } catch {
                failures += 1
            }
        }

        #expect(ids == [1, 2, 3])
        #expect(failures == 2)
    }

}
