//
//  TMDbPersonServicePaginationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.services, .people))
struct TMDbPersonServicePaginationTests {

    var service: TMDbPersonService!
    var apiClient: MockAPIClient!

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbPersonService(apiClient: apiClient)
    }

    // MARK: - allPopular

    @Test("allPopular yields items from multiple pages")
    func allPopularYieldsItemsFromMultiplePages() async throws {
        apiClient.addResponse(.success(PersonPageableList.mock(page: 1, totalPages: 2)))
        apiClient.addResponse(.success(PersonPageableList.mock(page: 2, totalPages: 2)))

        var items: [PersonListItem] = []
        for try await item in service.allPopular() {
            items.append(item)
        }

        #expect(items.count == 8) // 4 per page × 2 pages
    }

    @Test("allPopularPages yields page objects")
    func allPopularPagesYieldsPageObjects() async throws {
        apiClient.addResponse(.success(PersonPageableList.mock(page: 1, totalPages: 1)))

        var pages: [PersonPageableList] = []
        for try await page in service.allPopularPages() {
            pages.append(page)
        }

        #expect(pages.count == 1)
    }

    // MARK: - allTaggedImages

    @Test("allTaggedImages yields items from multiple pages")
    func allTaggedImagesYieldsItemsFromMultiplePages() async throws {
        let personID = 1
        let page1: [TaggedImage] = [.mock(id: "a"), .mock(id: "b")]
        let page2: [TaggedImage] = [.mock(id: "c")]
        apiClient.addResponse(.success(TaggedImagePageableList.mock(page: 1, results: page1, totalPages: 2)))
        apiClient.addResponse(.success(TaggedImagePageableList.mock(page: 2, results: page2, totalPages: 2)))

        var items: [TaggedImage] = []
        for try await item in service.allTaggedImages(forPerson: personID) {
            items.append(item)
        }

        #expect(items.map(\.id) == ["a", "b", "c"])
    }

    @Test("allTaggedImages yields each image once when TMDb ignores the page parameter")
    func allTaggedImagesYieldsEachImageOnceWhenPageIgnored() async throws {
        let personID = 1
        // TMDb serves the same rows for every `page` on this endpoint (#488).
        let images: [TaggedImage] = [.mock(id: "a"), .mock(id: "b"), .mock(id: "c")]
        for _ in 0 ..< 3 {
            apiClient.addResponse(.success(TaggedImagePageableList.mock(page: 0, results: images, totalPages: 3)))
        }

        var items: [TaggedImage] = []
        for try await item in service.allTaggedImages(forPerson: personID) {
            items.append(item)
        }

        #expect(items.map(\.id) == ["a", "b", "c"])
        #expect(apiClient.requests.count == 2)
    }

    @Test("allTaggedImagesPages stops at a page that repeats an earlier one")
    func allTaggedImagesPagesStopsAtRepeatedPage() async throws {
        let personID = 1
        let images: [TaggedImage] = [.mock(id: "a"), .mock(id: "b")]
        for _ in 0 ..< 3 {
            apiClient.addResponse(.success(TaggedImagePageableList.mock(page: 0, results: images, totalPages: 3)))
        }

        var pages: [TaggedImagePageableList] = []
        for try await page in service.allTaggedImagesPages(forPerson: personID) {
            pages.append(page)
        }

        #expect(pages.count == 1)
        #expect(apiClient.requests.count == 2)
    }

    @Test("allTaggedImagesPages yields page objects")
    func allTaggedImagesPagesYieldsPageObjects() async throws {
        let personID = 1
        apiClient.addResponse(.success(TaggedImagePageableList.mock(page: 1, totalPages: 1)))

        var pages: [TaggedImagePageableList] = []
        for try await page in service.allTaggedImagesPages(forPerson: personID) {
            pages.append(page)
        }

        #expect(pages.count == 1)
    }

}
