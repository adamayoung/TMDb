//
//  V4ListIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
import TMDb

///
/// Live coverage of the v4 list lifecycle, against the real API.
///
/// The suite creates **one** list, exercises the whole lifecycle against it,
/// and deletes it. Two things learned the hard way while probing this API
/// shaped that:
///
/// - **TMDb rate-limits list creation.** Fourteen quick creates named
///   `probe <random>` were all rejected with `status_code` 18, "Content is
///   suspected to be spam". So this creates once per test, with a name a person
///   might plausibly use. A rejection is deliberately **not** turned into a
///   skip: a green run that created nothing looks exactly like one that worked.
///   It fails, and the failure names itself so an upstream limit can be told
///   apart from real drift.
/// - **Cleanup cannot rely on a remembered identifier.** A probe script's
///   `EXIT` trap never fired and orphaned four lists on the account. Teardown
///   here enumerates the account's lists and deletes any left over from a
///   previous run, so an interrupted run self-heals on the next one.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.list),
    .enabled(
        if: CredentialHelper.shared.hasAccessToken
            && CredentialHelper.shared.hasUserAccessToken
    )
)
final class V4ListIntegrationTests {

    private static let listName = "TMDb Swift integration"

    private let client: TMDbClient
    private let token: String
    private var listID: Int?

    init() {
        self.client = TMDbClient(
            bearerToken: CredentialHelper.shared.tmdbAccessToken,
            configuration: TMDbConfiguration(retry: .default)
        )
        self.token = CredentialHelper.shared.tmdbUserAccessToken
    }

    deinit {
        guard let listID else {
            return
        }
        let client = client
        let token = token
        Task {
            try? await client.v4Lists.delete(list: listID, accessToken: token)
        }
    }

    /// Creates the suite's list, or skips the test when TMDb's spam filter
    /// declines. Also clears anything a previous interrupted run left behind.
    private func makeList() async throws -> Int {
        try await deleteLeftoverLists()

        do {
            let result = try await client.v4Lists.create(
                name: Self.listName,
                attributes: V4ListAttributes(
                    description: "Created by the TMDb Swift package's integration tests",
                    isPublic: false,
                    languageCode: "en",
                    countryCode: "GB"
                ),
                accessToken: token
            )
            listID = result.id
            return result.id
        } catch let error {
            // TMDb rate-limits list creation and answers "Content is suspected
            // to be spam". This is deliberately NOT swallowed into a skip: a
            // green run that quietly created nothing would be indistinguishable
            // from one that worked. It fails, loudly, and the failure names
            // itself so `/fix-integration-failures` can tell an upstream limit
            // from real drift.
            // Rethrow only — `Issue.record` here as well would report one cause
            // twice. The context lives in the suite documentation instead:
            // a `status_code` 18 / "Content is suspected to be spam" body means
            // TMDb is rate-limiting list creation, not that the library broke.
            throw error
        }
    }

    /// Deletes every list this suite has ever created that is still around.
    ///
    /// Walks **all** pages: the `deinit` cleanup is a detached `Task` that the
    /// runtime can drop at process exit, so the final test's list routinely
    /// survives to the next run and leftovers can accumulate past page one.
    private func deleteLeftoverLists() async throws {
        guard let accountObjectID = CredentialHelper.shared.v4AccountObjectID else {
            return
        }

        var page = 1
        while true {
            let lists = try await client.v4Lists.lists(
                forAccount: accountObjectID, page: page, accessToken: token
            )
            for list in lists.results where list.name == Self.listName {
                try? await client.v4Lists.delete(list: list.id, accessToken: token)
            }
            guard page < lists.totalPages else {
                return
            }
            page += 1
        }
    }

    /// Reads the list's details, re-reading until `condition` holds — v4 writes
    /// are not read-after-write consistent (#477). See ``eventually(timeout:pollInterval:_:until:)``.
    private func details(
        of listID: Int,
        until condition: (V4List) -> Bool
    ) async throws -> V4List {
        try await eventually {
            try await client.v4Lists.details(forList: listID, accessToken: token)
        } until: { condition($0) }
    }

    @Test("the full list lifecycle: create, add, comment, read, remove, clear")
    func listLifecycle() async throws {
        let listID = try await makeList()

        // Create — a private list, which v3 lists cannot express.
        let created = try await client.v4Lists.details(forList: listID, accessToken: token)
        #expect(created.name == Self.listName)
        #expect(created.isPublic == false)
        #expect(created.items.isEmpty)

        // Add one movie and one TV series — the mixed list v4 exists for.
        let added = try await client.v4Lists.addItems(
            [.movie(550), .tvSeries(1399)], toList: listID, accessToken: token
        )
        #expect(added.allItemsSucceeded)

        let withItems = try await details(of: listID) { list in
            [550, 1399].allSatisfy { id in list.items.contains { $0.id == id } }
        }
        #expect(withItems.items.count == withItems.itemCount)
        let movie = try #require(withItems.items.first { $0.id == 550 })
        let tvSeries = try #require(withItems.items.first { $0.id == 1399 })
        guard case .movie = movie.media, case .tvSeries = tvSeries.media else {
            Issue.record("expected one movie and one TV series in the list")
            return
        }

        // itemStatus, both ways round.
        let moviePresent = try await eventually {
            try await client.v4Lists.itemStatus(
                forMedia: 550, ofType: .movie, inList: listID, accessToken: token
            )
        } until: { $0 }
        #expect(moviePresent)
        let absent = try await client.v4Lists.itemStatus(
            forMedia: 680, ofType: .movie, inList: listID, accessToken: token
        )
        #expect(absent == false)

        // Comments only stick through updateItems, never through addItems.
        let commented = try await client.v4Lists.updateItems(
            [.movie(550, comment: "Integration test comment")],
            inList: listID,
            accessToken: token
        )
        #expect(commented.allItemsSucceeded)

        let withComment = try await details(of: listID) { list in
            list.items.first { $0.id == 550 }?.comment == "Integration test comment"
        }
        let commentedMovie = try #require(withComment.items.first { $0.id == 550 })
        #expect(commentedMovie.comment == "Integration test comment")

        // Remove one, then clear the rest.
        let removed = try await client.v4Lists.removeItems(
            [.movie(550)], fromList: listID, accessToken: token
        )
        #expect(removed.allItemsSucceeded)

        let cleared = try await client.v4Lists.clear(list: listID, accessToken: token)
        #expect(cleared.itemsDeleted >= 1)

        // TMDb v4 writes are not read-after-write consistent: a read straight
        // after `clear` has been seen to still return items (#477).
        let empty = try await details(of: listID) { $0.items.isEmpty }
        #expect(empty.items.isEmpty)
    }

    @Test("removing an item that is not in the list reports a per-item failure")
    func removingAbsentItemReportsFailure() async throws {
        // Overall success with a failed item — the case that makes checking
        // `success` alone insufficient.
        let listID = try await makeList()

        let result = try await client.v4Lists.removeItems(
            [.movie(680)], fromList: listID, accessToken: token
        )

        #expect(result.success)
        #expect(result.allItemsSucceeded == false)
        #expect(result.failures.count == 1)
    }

    @Test("update renames a list and changes its sort order")
    func updateChangesListProperties() async throws {
        let listID = try await makeList()

        try await client.v4Lists.update(
            list: listID,
            attributes: V4ListAttributes(
                description: "Updated by the integration tests",
                sortBy: .title(descending: true)
            ),
            accessToken: token
        )

        let updated = try await details(of: listID) {
            $0.description == "Updated by the integration tests" && $0.sortBy == "title.desc"
        }
        #expect(updated.description == "Updated by the integration tests")
        #expect(updated.sortBy == "title.desc")
    }

    @Test("the account lists endpoint returns the list, with its own wire types")
    func accountListsIncludesTheList() async throws {
        let listID = try await makeList()
        let accountObjectID = try #require(CredentialHelper.shared.v4AccountObjectID)

        let lists = try await eventually {
            try await client.v4Lists.lists(forAccount: accountObjectID, accessToken: token)
        } until: { page in page.results.contains { $0.id == listID } }

        let summary = try #require(lists.results.first { $0.id == listID })
        #expect(summary.name == Self.listName)
        // This endpoint sends `public` as 0/1 and `runtime` as a string; the
        // model maps both, so a decode regression shows up here.
        #expect(summary.isPublic == false)
        #expect(summary.runtime >= 0)
    }

    @Test("reading a public list needs no user token")
    func publicListReadableWithoutUserToken() async throws {
        // List 1 is a long-standing public TMDb list.
        let list = try await client.v4Lists.details(forList: 1)

        #expect(list.id == 1)
        #expect(list.isPublic)
    }

}
