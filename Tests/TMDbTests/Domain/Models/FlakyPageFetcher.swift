//
//  FlakyPageFetcher.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb

/// Serves three one-item pages, failing one of them a set number of times first.
actor FlakyPageFetcher {

    typealias MockItem = PagedAsyncSequenceTests.MockItem

    private let failingPage: Int
    private var remainingFailures: Int

    init(failingPage: Int, failureCount: Int) {
        self.failingPage = failingPage
        self.remainingFailures = failureCount
    }

    func fetch(_ page: Int) throws -> PageableListResult<MockItem> {
        if page == failingPage, remainingFailures > 0 {
            remainingFailures -= 1
            throw TMDbError.unknown
        }

        return MockItem.mockPageableList(page: page, totalPages: 3, itemsPerPage: 1)
    }

}
