//
//  TMDbChangesServicePaginationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.services, .changes))
struct TMDbChangesServicePaginationTests {

    var service: TMDbChangesService!
    var apiClient: MockAPIClient!

    init() {
        self.apiClient = MockAPIClient()
        self.service = TMDbChangesService(apiClient: apiClient)
    }

    // MARK: - allMovieChanges

    @Test("allMovieChanges yields items from multiple pages and caps at totalPages")
    func allMovieChangesYieldsItemsFromMultiplePages() async throws {
        let page1 = ChangedIDCollection.mock(page: 1, totalPages: 2)
        let page2 = ChangedIDCollection.mock(page: 2, totalPages: 2)
        apiClient.addResponse(.success(page1))
        apiClient.addResponse(.success(page2))

        var items: [ChangedID] = []
        for try await item in service.allMovieChanges() {
            items.append(item)
        }

        #expect(items.count == page1.results.count + page2.results.count)
        #expect(apiClient.requests.count == 2)
        #expect(apiClient.lastRequest is MovieChangesListRequest)
    }

    @Test("allMovieChangesPages yields page objects mapping every field")
    func allMovieChangesPagesYieldsPageObjects() async throws {
        // Distinct page/totalPages/totalResults so a field-swap in the
        // ChangedIDCollection -> PageableListResult adapter can't pass.
        let firstResult = ChangedID(id: 99, adult: false)
        apiClient.addResponse(.success(
            ChangedIDCollection.mock(results: [firstResult], page: 1, totalPages: 2, totalResults: 7)
        ))
        apiClient.addResponse(.success(ChangedIDCollection.mock(page: 2, totalPages: 2)))

        var pages: [PageableListResult<ChangedID>] = []
        for try await page in service.allMovieChangesPages() {
            pages.append(page)
        }

        #expect(pages.count == 2)
        let firstPage = try #require(pages.first)
        #expect(firstPage.page == 1)
        #expect(firstPage.totalPages == 2)
        #expect(firstPage.totalResults == 7)
        #expect(firstPage.results.first?.id == 99)
    }

    // MARK: - allTVSeriesChanges

    @Test("allTVSeriesChanges yields items from multiple pages")
    func allTVSeriesChangesYieldsItemsFromMultiplePages() async throws {
        let page1 = ChangedIDCollection.mock(page: 1, totalPages: 2)
        let page2 = ChangedIDCollection.mock(page: 2, totalPages: 2)
        apiClient.addResponse(.success(page1))
        apiClient.addResponse(.success(page2))

        var items: [ChangedID] = []
        for try await item in service.allTVSeriesChanges() {
            items.append(item)
        }

        #expect(items.count == page1.results.count + page2.results.count)
        #expect(apiClient.lastRequest is TVSeriesChangesListRequest)
    }

    @Test("allTVSeriesChangesPages yields page objects")
    func allTVSeriesChangesPagesYieldsPageObjects() async throws {
        apiClient.addResponse(.success(ChangedIDCollection.mock(page: 1, totalPages: 1)))

        var pages: [PageableListResult<ChangedID>] = []
        for try await page in service.allTVSeriesChangesPages() {
            pages.append(page)
        }

        #expect(pages.count == 1)
    }

    // MARK: - allPersonChanges

    @Test("allPersonChanges yields items from multiple pages")
    func allPersonChangesYieldsItemsFromMultiplePages() async throws {
        let page1 = ChangedIDCollection.mock(page: 1, totalPages: 2)
        let page2 = ChangedIDCollection.mock(page: 2, totalPages: 2)
        apiClient.addResponse(.success(page1))
        apiClient.addResponse(.success(page2))

        var items: [ChangedID] = []
        for try await item in service.allPersonChanges() {
            items.append(item)
        }

        #expect(items.count == page1.results.count + page2.results.count)
        #expect(apiClient.lastRequest is PersonChangesListRequest)
    }

    @Test("allPersonChangesPages yields page objects")
    func allPersonChangesPagesYieldsPageObjects() async throws {
        apiClient.addResponse(.success(ChangedIDCollection.mock(page: 1, totalPages: 1)))

        var pages: [PageableListResult<ChangedID>] = []
        for try await page in service.allPersonChangesPages() {
            pages.append(page)
        }

        #expect(pages.count == 1)
    }

    // MARK: - ChangedID Identifiable

    @Test("ChangedID id is the changed media identifier")
    func changedIDIdentifiableIDIsMediaID() {
        let changedID = ChangedID(id: 42, adult: false)

        #expect(changedID.id == 42)
    }

    // MARK: - Page limit

    /// Unlike other endpoints, the change lists serve pages past 500 — a busy
    /// two-week movie window fills over 2,000 — up to page 20,000 (#558).
    @Test("change lists are read up to page 20,000")
    func changeListsAreReadUpToPage20000() async throws {
        let responses = (1 ... 20000).map { ChangedIDCollection.mock(page: $0, totalPages: 20001) }

        for sequence in [
            service.allMovieChangesPages(),
            service.allTVSeriesChangesPages(),
            service.allPersonChangesPages()
        ] {
            apiClient.reset()
            responses.forEach { apiClient.addResponse(.success($0)) }

            for try await _ in sequence {}

            #expect(apiClient.requests.count == 20000)
        }

        for sequence in [
            service.allMovieChanges(),
            service.allTVSeriesChanges(),
            service.allPersonChanges()
        ] {
            apiClient.reset()
            responses.forEach { apiClient.addResponse(.success($0)) }

            for try await _ in sequence {}

            #expect(apiClient.requests.count == 20000)
        }
    }

}
