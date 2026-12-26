//
//  SearchPlanExecutor+Minimums.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

// MARK: - What TMDb's own runtime and rating filters let through

extension SearchPlanExecutor {

    /// How many votes a rating needs to mean something. TMDb's own top rated lists
    /// ask for as many, and without it "rated over 8" finds films with one vote.
    static let ratedVoteCount = 200

    /// How many do when nothing has ``ratedVoteCount``, as with the films of a small
    /// country or an early decade.
    static let fewestRatedVotes = 20

    /// A movie's rating, or nil when too few people have voted for it to count.
    static func rating(_ movie: MovieListItem, minVotes: Int) -> Double? {
        (movie.voteCount ?? 0) >= minVotes ? movie.voteAverage : nil
    }

    /// A series' rating, or nil when too few people have voted for it to count.
    static func rating(_ series: TVSeriesListItem, minVotes: Int) -> Double? {
        (series.voteCount ?? 0) >= minVotes ? series.voteAverage : nil
    }

    /// A runtime ceiling on its own also matches every title whose runtime TMDb
    /// does not know, which it stores as 0. One minute keeps those out.
    static func runtimeFloor(for inputs: ResolvedInputs) -> Duration? {
        (inputs.runtimeMin ?? inputs.runtimeMax.map { _ in 1 }).map(RuntimeMinutes.duration(fromMinutes:))
    }

    /// Finds movies with discover, and drops those it lets through that the release
    /// window and runtime rule out.
    func discoverMovies(for plan: SearchPlan, inputs: ResolvedInputs) async throws -> [MovieListItem] {
        let filter = movieFilter(plan: plan, inputs: inputs)
        if let films = inputs.crewFilms {
            let movies = try await discoverMovies(filter: filter, among: films, releasedIn: inputs.releaseWindow)
            // Each runtime is a request, so no more are read than fit in the result.
            return inputs.hasRuntime ? try await matchingRuntime(cap(movies), inputs: inputs) : movies
        }
        let movies = try await dataSource.discoverMovies(filter: filter, sortedBy: nil)
            .filter { inputs.releaseWindow?.contains($0.releaseDate) ?? true }
        return try await matchingRuntime(movies, inputs: inputs)
    }

    /// Keeps the movies whose own runtime is one the plan asks for.
    ///
    /// Discover matches the runtime of any translation of a movie. *Sully* is 96
    /// minutes and its Slovak translation 125, so discover has it among the movies
    /// over 2 hours.
    private func matchingRuntime(_ movies: [MovieListItem], inputs: ResolvedInputs) async throws -> [MovieListItem] {
        guard inputs.hasRuntime else {
            return movies
        }
        let dataSource = dataSource
        let matching = try await withThrowingTaskGroup(of: Movie.ID?.self) { group in
            for movie in movies {
                group.addTask {
                    guard let runtime = try await dataSource.runtime(ofMovie: movie.id) else {
                        return nil
                    }
                    return inputs.accepts(runtimeMinutes: RuntimeMinutes.minutes(from: runtime)) ? movie.id : nil
                }
            }
            return try await group.reduce(into: Set<Movie.ID>()) { ids, id in
                if let id {
                    ids.insert(id)
                }
            }
        }
        return movies.filter { matching.contains($0.id) }
    }

}

private extension SearchPlanExecutor.ResolvedInputs {

    func accepts(runtimeMinutes minutes: Int) -> Bool {
        minutes >= runtimeMin ?? 1 && minutes <= runtimeMax ?? .max
    }

}
