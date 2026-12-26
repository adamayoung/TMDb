//
//  SearchPlanExecutor+Creators.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanExecutor {

    /// Jobs that stand in for a series' creators when TMDb lists none, best first.
    /// Most of those series are anime, credited to the author of the comic.
    private static let creatorJobs: [Set<String>] = [
        ["Creator", "Original Series Creator"],
        ["Original Concept", "Original Story", "Comic Book", "Author"]
    ]

    /// Finds who created the plan's title.
    ///
    /// Only TV series have creators, so a series is preferred to a film of the same
    /// name, and a film's director answers for it.
    func executeCreators(_ plan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        let people: [PersonListItem] = switch try await show(for: plan, preferring: .tv) {
        case .movie(let id):
            try await Self.crew(dataSource.movieCredits(forMovie: id).crew, in: "Director").map(person(from:))

        case .tvSeries(let id):
            try await creators(ofTVSeries: id)

        case nil:
            []
        }
        return NaturalLanguageSearchResult(interpretation: plan.title, people: cap(dedupe(people)))
    }

    private func creators(ofTVSeries id: TVSeries.ID) async throws -> [PersonListItem] {
        let creators = try await dataSource.creators(ofTVSeries: id)
        guard creators.isEmpty else {
            return creators.map(person(from:))
        }

        let crew = try await dataSource.tvSeriesCredits(forTVSeries: id).crew
        return Self.creatorJobs.lazy
            .map { jobs in crew.filter { jobs.contains($0.job) } }
            .first { !$0.isEmpty }?
            .map(person(from:)) ?? []
    }

    private func person(from creator: Creator) -> PersonListItem {
        PersonListItem(
            id: creator.id,
            name: creator.name,
            originalName: creator.originalName,
            gender: creator.gender,
            profilePath: creator.profilePath
        )
    }

}
