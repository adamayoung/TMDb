//
//  SearchPlanExecutorCreatorTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("SearchPlanExecutor (creators)")
struct SearchPlanExecutorCreatorTests {

    private let dataSource = MockNaturalLanguageSearchDataSource()

    private func creators(of title: String, mediaType: SearchPlan.MediaType? = nil) async throws -> [String] {
        try await SearchPlanExecutor(dataSource: dataSource).execute(
            SearchPlan(intent: .crewRole, mediaType: mediaType, title: title, crewRole: "Creator")
        )
        .people.map(\.name)
    }

    @Test("a series' creators are those TMDb lists on the series")
    func series() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1396, name: "Breaking Bad")]
        dataSource.creatorsResult = [NLSFixture.creator(id: 66633, name: "Vince Gilligan")]
        dataSource.tvSeriesCreditsResult = ShowCredits(
            id: 1396,
            cast: [],
            crew: [NLSFixture.crewMember(id: 1, name: "Michelle MacLaren", job: "Director")]
        )

        #expect(try await creators(of: "Breaking Bad") == ["Vince Gilligan"])
        #expect(dataSource.creatorsIDs == [1396])
    }

    @Test("a film has no creator, so its director answers")
    func film() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 578, title: "Jaws")]
        dataSource.movieCreditsResult = ShowCredits(
            id: 578,
            cast: [],
            crew: [
                NLSFixture.crewMember(id: 2, name: "Peter Benchley", job: "Novel"),
                NLSFixture.crewMember(id: 488, name: "Steven Spielberg", job: "Director")
            ]
        )

        #expect(try await creators(of: "Jaws") == ["Steven Spielberg"])
    }

    @Test("a series is preferred to a better-known film of the same name")
    func prefersSeries() async throws {
        dataSource.searchMoviesResult = [NLSFixture.movie(id: 275, title: "Fargo", votes: 9749)]
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 60622, name: "Fargo", votes: 3596)]
        dataSource.creatorsResult = [NLSFixture.creator(id: 1_222_585, name: "Noah Hawley")]

        #expect(try await creators(of: "Fargo") == ["Noah Hawley"])
    }

    @Test("without listed creators, the crew credited as one answers, then the original author", arguments: [
        (["Director", "Comic Book", "Original Series Creator"], "Original Series Creator"),
        (["Director", "Creator"], "Creator"),
        (["Director", "Comic Book"], "Comic Book"),
        (["Director", "Original Story"], "Original Story"),
        (["Director", "Original Concept"], "Original Concept"),
        (["Director", "Author"], "Author")
    ])
    func seriesWithoutCreators(jobs: [String], expected: String) async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1, name: "Attack on Titan")]
        dataSource.tvSeriesCreditsResult = ShowCredits(
            id: 1,
            cast: [],
            crew: jobs.enumerated().map { NLSFixture.crewMember(id: $0, name: $1, job: $1) }
        )

        #expect(try await creators(of: "Attack on Titan") == [expected])
    }

    @Test("a series nobody is credited with creating has no answer")
    func nobody() async throws {
        dataSource.searchTVSeriesResult = [NLSFixture.tvSeries(id: 1, name: "The Kardashians")]
        dataSource.tvSeriesCreditsResult = ShowCredits(
            id: 1,
            cast: [],
            crew: [NLSFixture.crewMember(id: 1, name: "A Director", job: "Director")]
        )

        #expect(try await creators(of: "The Kardashians").isEmpty)
    }

}
