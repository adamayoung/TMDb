//
//  SearchPlanExecutorCrewRoleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor (crew roles)")
struct SearchPlanExecutorCrewRoleTests {

    @Test("a composer plan returns the original music composer")
    func composerPlanReturnsComposer() async throws {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 157_336, title: "Interstellar")]
        dataSource.movieCreditsResult = ShowCredits(
            id: 157_336,
            cast: [],
            crew: [
                NLSFixture.crewMember(id: 947, name: "Hans Zimmer", job: "Original Music Composer"),
                NLSFixture.crewMember(id: 525, name: "Christopher Nolan", job: "Director")
            ]
        )

        // What the on-device model is instructed to produce for "composer of Interstellar".
        let result = try await SearchPlanExecutor(dataSource: dataSource).execute(
            SearchPlan(
                intent: .crewRole, mediaType: .movie, title: "Interstellar", crewRole: "Composer"
            )
        )

        #expect(result.people.map(\.id) == [947])
    }

    @Test(
        "a role matches the TMDb jobs it is credited under",
        arguments: [
            ("Composer", "Original Music Composer"),
            ("composer", "Music"),
            ("Original Music Composer", "Composer"),
            ("Screenwriter", "Screenplay"),
            ("screenwriter", "Writer"),
            ("Writer", "Novel"),
            ("Cinematographer", "Director of Photography"),
            ("cinematographer", "Cinematography"),
            ("Director", "Director")
        ]
    )
    func roleMatchesJob(role: String, job: String) {
        #expect(SearchPlanExecutor.jobMatches(job, role: role))
    }

    @Test(
        "a role does not match an unrelated TMDb job",
        arguments: [
            ("Composer", "Director"),
            ("Screenwriter", "Novel"),
            ("Cinematographer", "Director"),
            ("Director", "Director of Photography")
        ]
    )
    func roleDoesNotMatchJob(role: String, job: String) {
        #expect(!SearchPlanExecutor.jobMatches(job, role: role))
    }

}
