//
//  ListIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(
    .integrationGate,
    .serialized,
    .tags(.list),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct ListIntegrationTests {

    var listService: (any ListService)!

    init() {
        self.listService = CredentialHelper.shared.makeClient().lists
    }

    @Test("details")
    func details() async throws {
        let listID = 1

        let list = try await listService.details(forList: listID, page: nil)

        #expect(list.id == listID)
        #expect(list.name == "The Marvel Universe")
        #expect(list.description != nil)
        #expect(list.createdBy == "Travis Bell")
        #expect(list.languageCode == "en")
        #expect(list.itemCount > 0)
    }

    @Test("items")
    func items() async throws {
        let listID = 1

        let result = try await listService.items(forList: listID, page: nil)

        #expect(!result.results.isEmpty)
        #expect(result.page >= 1)
        #expect(result.totalResults >= 1)
        #expect(result.totalPages >= 1)
        #expect(result.droppedItemCount == 0)
    }

    /// A v3 list holds movies and TV series together, and TMDb gives a TV row
    /// `name`/`original_name`/`first_air_date` with none of the movie keys. Both
    /// of these calls threw outright on any such list until `MediaListItem`
    /// learned the TV shape — and list 1, the one every other test here uses, is
    /// movie-only, so nothing caught it.
    ///
    /// This asserts *shape*, never content: list 8679585 is a third-party user
    /// list that can be edited or deleted at any time, and TMDb publishes no
    /// stable mixed-media list.
    @Test("details and items decode a list holding both movies and TV series")
    func mixedMediaListDecodes() async throws {
        let listID = 8_679_585

        let list = try await listService.details(forList: listID, page: nil)

        #expect(!list.items.isEmpty)
        #expect(list.droppedItemCount == 0)
        for item in list.items {
            #expect(!item.title.isEmpty)
        }

        let page = try await listService.items(forList: listID, page: nil)

        #expect(!page.results.isEmpty)
        #expect(page.droppedItemCount == 0)
        for item in page.results {
            #expect(!item.title.isEmpty)
        }
    }

    @Test("itemStatus")
    func itemStatus() async throws {
        let listID = 1
        let movieID = 550

        let status = try await listService.itemStatus(forMedia: movieID, inList: listID)

        #expect(status.id == listID)
        #expect(status.isPresent == false || status.isPresent == true)
    }

    /// Creates its own list and deletes it again, so it never touches a list it
    /// did not make. TMDb rejects frequent list creation as spam, so the whole
    /// lifecycle shares the one list.
    ///
    /// The read-back goes through `account.lists` because the list is private,
    /// and `ListService.details` sends no session.
    @Test(
        "the full list lifecycle: create, add, clear, remove, delete",
        .enabled(if: CredentialHelper.shared.hasCredential)
    )
    func listLifecycle() async throws {
        let session = try await TMDbSessionHelper.shared.createSession()

        do {
            let result = try await listService.create(
                name: "TMDb Swift integration v3",
                description: "Created by the TMDb Swift package's integration tests",
                language: "fr",
                isPublic: false,
                session: session
            )
            #expect(result.success)

            do {
                try await verifyCreateAddClearAndRemove(listID: result.listID, session: session)
            } catch {
                try? await listService.delete(list: result.listID, session: session)
                throw error
            }

            try await listService.delete(list: result.listID, session: session)

            let deleted = try await eventually {
                try await accountList(withID: result.listID, session: session)
            } until: { $0 == nil }
            #expect(deleted == nil)
        } catch {
            try? await TMDbSessionHelper.shared.delete(session: session)
            throw error
        }

        try? await TMDbSessionHelper.shared.delete(session: session)
    }

    @Test("create with empty name throws bad request")
    func createWithEmptyNameThrowsBadRequest() async throws {
        let session = Session(success: true, sessionID: "test-session")

        await #expect(throws: TMDbError.self) {
            _ = try await listService.create(
                name: "",
                description: nil,
                language: nil,
                isPublic: nil,
                session: session
            )
        }
    }

}

private extension ListIntegrationTests {

    func verifyCreateAddClearAndRemove(listID: Int, session: Session) async throws {
        let movieID = 550

        let created = try await eventually {
            try await accountList(withID: listID, session: session)
        } until: { $0 != nil }
        #expect(created?.languageCode == "fr")
        #expect(created?.itemCount == 0)

        try await listService.addItem(mediaID: movieID, toList: listID, session: session)
        #expect(try await itemCount(ofList: listID, reaches: 1, session: session) == 1)

        try await listService.clear(list: listID, session: session)
        #expect(try await itemCount(ofList: listID, reaches: 0, session: session) == 0)

        try await listService.addItem(mediaID: movieID, toList: listID, session: session)
        #expect(try await itemCount(ofList: listID, reaches: 1, session: session) == 1)

        try await listService.removeItem(mediaID: movieID, fromList: listID, session: session)
        #expect(try await itemCount(ofList: listID, reaches: 0, session: session) == 0)
    }

    func itemCount(ofList listID: Int, reaches expected: Int, session: Session) async throws -> Int? {
        try await eventually {
            try await accountList(withID: listID, session: session)?.itemCount
        } until: { $0 == expected }
    }

    func accountList(withID listID: Int, session: Session) async throws -> MediaListSummary? {
        let accountService = CredentialHelper.shared.makeClient().account
        let accountID = try await accountService.details(session: session).id

        var page = 1
        while true {
            let lists = try await accountService.lists(page: page, accountID: accountID, session: session)
            if let list = lists.results.first(where: { $0.id == listID }) {
                return list
            }
            guard page < lists.totalPages else {
                return nil
            }
            page += 1
        }
    }

}
