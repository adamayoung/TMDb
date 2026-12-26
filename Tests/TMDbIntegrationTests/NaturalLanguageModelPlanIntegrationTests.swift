//
//  NaturalLanguageModelPlanIntegrationTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Plans as the on-device model writes them, driven through the live TMDb API.
///
/// The model fills in every optional field, so each plan here carries a date, an
/// empty crew role and zeroes that its prompt does not ask for. The plans are
/// fixed, so the suite runs where there is no model.
///
@Suite(
    .integrationGate,
    .serialized,
    .tags(.naturalLanguageSearch),
    .enabled(if: CredentialHelper.shared.hasAPIKey)
)
struct NaturalLanguageModelPlanIntegrationTests {

    private struct Abstains: DeterministicSearchPlanning {
        func confidentPlan(for _: String) -> SearchPlan? {
            nil
        }

        func tentativePlan(for _: String) -> SearchPlan? {
            nil
        }
    }

    private struct FixedPlan: SearchPlanGenerating {
        let availability = NaturalLanguageSearchAvailability.available
        let plan: SearchPlan

        func plan(for _: String) async throws -> SearchPlan {
            plan
        }
    }

    private let executor: SearchPlanExecutor

    init() {
        let client = CredentialHelper.shared.makeClient()
        self.executor = SearchPlanExecutor(dataSource: LiveNaturalLanguageSearchDataSource(
            discover: client.discover,
            search: client.search,
            genres: client.genres,
            movies: client.movies,
            tvSeries: client.tvSeries,
            people: client.people,
            trending: client.trending,
            collections: client.collections
        ))
    }

    private func search(_ prompt: String, modelPlan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        let planner = GatedSearchPlanGenerator(deterministic: Abstains(), fallback: FixedPlan(plan: modelPlan))
        return try await executor.execute(planner.plan(for: prompt), prompt: prompt)
    }

    @Test("a person's films are not limited to this year")
    func person() async throws {
        let result = try await search("tom hanks movies", modelPlan: SearchPlan(
            intent: .byPerson, mediaType: .movie, title: "", people: ["tom hanks"], crewRole: "",
            moodTerm: "", date: .thisYear, runtimeMaxMinutes: 0, minRating: 0
        ))

        #expect(result.movies.contains { $0.title == "Forrest Gump" })
    }

    @Test("a question about a title is not answered with this year's film of a similar name")
    func title() async throws {
        let result = try await search("cast of bee movie", modelPlan: SearchPlan(
            intent: .castOf, mediaType: .movie, title: "bee movie", crewRole: "",
            moodTerm: "", date: .thisYear, runtimeMaxMinutes: 0, minRating: 0
        ))

        #expect(result.people.contains { $0.name == "Jerry Seinfeld" })
    }

    @Test("a decade in the prompt gives films from that decade")
    func decade() async throws {
        let result = try await search("horror movies from the 80s", modelPlan: SearchPlan(
            intent: .browse, mediaType: .movie, title: "", crewRole: "", genres: ["horror"],
            moodTerm: "", date: .lastNYears(5), runtimeMaxMinutes: 0, minRating: 0
        ))

        let years = releaseYears(of: result)
        #expect(!years.isEmpty)
        #expect(years.allSatisfy { (1980 ... 1989).contains($0) })
    }

    @Test("last year gives films from the previous calendar year only")
    func lastYear() async throws {
        let result = try await search("horror movies from last year", modelPlan: SearchPlan(
            intent: .browse, mediaType: .movie, title: "", crewRole: "", genres: ["horror"],
            moodTerm: "", date: .lastNYears(5), runtimeMaxMinutes: 0, minRating: 0
        ))

        let lastYear = Calendar(identifier: .gregorian).component(.year, from: .now) - 1
        #expect(Set(releaseYears(of: result)) == [lastYear])
        #expect(!result.degradations.contains(.relaxedConstraints))
    }

    private func releaseYears(of result: NaturalLanguageSearchResult) -> [Int] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return result.movies.compactMap(\.releaseDate).map { calendar.component(.year, from: $0) }
    }

}
