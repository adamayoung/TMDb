//
//  V4AccountSortByTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct V4AccountSortByTests {

    @Test("createdAt defaults to ascending")
    func createdAtAscending() {
        #expect(V4AccountSortBy.createdAt().description == "created_at.asc")
    }

    @Test("createdAt descending")
    func createdAtDescending() {
        #expect(V4AccountSortBy.createdAt(descending: true).description == "created_at.desc")
    }

}
