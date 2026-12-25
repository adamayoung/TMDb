//
//  SeriesCreditsTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// A series' credits are read from every season. Names, IDs and episode counts
/// are The Office's (2316) and Breaking Bad's (1396), trimmed.
///
@Suite("ShowCredits from a series' aggregate credits")
struct SeriesCreditsTests {

    private static func cast(id: Int, name: String, episodes: Int) -> AggregateCastMember {
        AggregateCastMember(
            id: id, name: name, originalName: name, gender: .unknown, profilePath: nil,
            roles: [CastRole(creditID: "r\(id)", character: "Character", episodeCount: episodes)],
            knownForDepartment: "Acting", isAdultOnly: false, totalEpisodeCount: episodes, popularity: nil
        )
    }

    private static func crew(
        id: Int,
        name: String,
        jobs: [(String, Int)],
        department: String? = nil,
        knownFor: String? = nil
    ) -> AggregateCrewMember {
        AggregateCrewMember(
            id: id, name: name, originalName: name, gender: .unknown, profilePath: nil,
            jobs: jobs.map { CrewJob(creditID: "j\(id)\($0.0)", job: $0.0, episodeCount: $0.1) },
            department: department, knownForDepartment: knownFor, isAdultOnly: false,
            totalEpisodeCount: jobs.map(\.1).reduce(0, +), popularity: nil
        )
    }

    @Test("the cast keeps the order TMDb returns")
    func castKeepsOrder() {
        let credits = ShowCredits(TVSeriesAggregateCredits(
            id: 2316,
            cast: [
                Self.cast(id: 11678, name: "Rainn Wilson", episodes: 186),
                Self.cast(id: 4495, name: "Steve Carell", episodes: 140)
            ],
            crew: []
        ))

        #expect(credits.id == 2316)
        #expect(credits.cast.map(\.name) == ["Rainn Wilson", "Steve Carell"])
        #expect(credits.cast.map(\.order) == [0, 1])
    }

    @Test("each job a crew member held is a credit of its own")
    func eachJobIsACredit() {
        let credits = ShowCredits(TVSeriesAggregateCredits(
            id: 1396,
            cast: [],
            crew: [Self.crew(id: 66633, name: "Vince Gilligan", jobs: [("Writer", 13), ("Director", 5)])]
        ))

        #expect(credits.crew.map(\.job) == ["Writer", "Director"])
        #expect(credits.crew.map(\.id) == [66633, 66633])
    }

    @Test("a credit's department is the one it was made in, not the one the person is known for")
    func departmentIsTheCredits() {
        let credits = ShowCredits(TVSeriesAggregateCredits(
            id: 1396,
            cast: [],
            crew: [
                Self.crew(
                    id: 17419, name: "Bryan Cranston", jobs: [("Director", 3)],
                    department: "Directing", knownFor: "Acting"
                ),
                Self.crew(id: 2, name: "Michelle MacLaren", jobs: [("Director", 11)], knownFor: "Directing"),
                Self.crew(id: 3, name: "Adam Bernstein", jobs: [("Director", 8)])
            ]
        ))

        #expect(credits.crew.map(\.name) == ["Michelle MacLaren", "Adam Bernstein", "Bryan Cranston"])
        #expect(credits.crew.map(\.department) == ["Directing", "", "Directing"])
        #expect(credits.crew.map(\.knownForDepartment) == ["Directing", nil, "Acting"])
    }

    @Test("crew are ordered by the episodes they worked on in that job")
    func crewOrderedByEpisodes() {
        let credits = ShowCredits(TVSeriesAggregateCredits(
            id: 1396,
            cast: [],
            crew: [
                Self.crew(id: 1, name: "Rian Johnson", jobs: [("Director", 3)]),
                Self.crew(id: 2, name: "Michelle MacLaren", jobs: [("Director", 11)]),
                Self.crew(id: 3, name: "Adam Bernstein", jobs: [("Director", 8)]),
                Self.crew(id: 4, name: "Colin Bucksey", jobs: [("Director", 3)])
            ]
        ))

        #expect(credits.crew.map(\.name) == [
            "Michelle MacLaren", "Adam Bernstein", "Rian Johnson", "Colin Bucksey"
        ])
    }

}
