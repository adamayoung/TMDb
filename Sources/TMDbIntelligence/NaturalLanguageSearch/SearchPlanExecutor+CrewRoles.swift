//
//  SearchPlanExecutor+CrewRoles.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanExecutor {

    /// Whether a TMDb crew `job` satisfies a requested role. TMDb records writing
    /// credits under several jobs ("Screenplay", "Story", …) and music under
    /// "Music"/"Composer", so a single role maps to a set of jobs. The language
    /// model names roles in everyday terms ("Composer", "Screenwriter") that
    /// differ from TMDb's job titles, so those are aliased too.
    static func jobMatches(_ job: String, role: String) -> Bool {
        let job = job.lowercased()
        let role = role.lowercased()
        if job == role {
            return true
        }
        switch role {
        case "writer":
            return ["screenplay", "story", "author", "novel", "screenstory", "writer"].contains(job)
        case "screenwriter":
            return ["screenplay", "screenstory", "writer"].contains(job)
        case "original music composer", "composer":
            return ["music", "composer", "original music composer"].contains(job)
        case "cinematographer":
            return ["director of photography", "cinematography"].contains(job)
        default:
            return false
        }
    }

    /// The crew credited in a role, or all of them when no role is asked for.
    ///
    /// A "Songs" credit goes to whoever wrote or performed a song on the
    /// soundtrack (Kendrick Lamar on Black Panther), so it answers a composer
    /// question only when nobody is credited with the music itself.
    static func crew(_ crew: [CrewMember], in role: String?) -> [CrewMember] {
        guard let role else {
            return crew
        }
        let credited = crew.filter { jobMatches($0.job, role: role) }
        guard credited.isEmpty, jobMatches("Music", role: role) else {
            return credited
        }
        return crew.filter { $0.job.lowercased() == "songs" }
    }

}

// MARK: - The title asked about

extension SearchPlanExecutor {

    func credits(forTitle plan: SearchPlan) async throws -> ShowCredits? {
        switch try await show(for: plan) {
        case .movie(let id): try await dataSource.movieCredits(forMovie: id)
        case .tvSeries(let id): try await dataSource.tvSeriesCredits(forTVSeries: id)
        case nil: nil
        }
    }

    /// The title a cast or crew question is about. A date in the question says which
    /// release is meant ("who directed Dune in 1984").
    func show(
        for plan: SearchPlan,
        preferring preferredType: SearchPlan.MediaType? = nil
    ) async throws -> ResolvedShow? {
        guard let title = plan.title else {
            return nil
        }
        return try await resolveShow(
            title: title,
            mediaType: plan.mediaType,
            preferring: preferredType,
            released: plan.date.map(yearBounds(for:))
        )
    }

}
