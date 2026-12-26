//
//  SearchPlanExecutor+Titles.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// What a title search found, in TMDb's order. At most one of the two has any.
struct TitleSearch {

    var movies: [MovieListItem] = []
    var tvSeries: [TVSeriesListItem] = []

    var isEmpty: Bool {
        movies.isEmpty && tvSeries.isEmpty
    }

    /// Keeps the titles that pass a filter, or all of them when none does.
    ///
    /// - Returns: Whether any title passed.
    mutating func narrow(
        movies isMovieIncluded: (MovieListItem) -> Bool,
        tvSeries isSeriesIncluded: (TVSeriesListItem) -> Bool
    ) -> Bool {
        let narrowed = TitleSearch(
            movies: movies.filter(isMovieIncluded),
            tvSeries: tvSeries.filter(isSeriesIncluded)
        )
        guard !narrowed.isEmpty else {
            return false
        }
        self = narrowed
        return true
    }

}

extension SearchPlanExecutor {

    /// Searches for the kind of title a plan asks for, which is a film unless it
    /// says TV.
    func searchTitles(_ query: String, mediaType: SearchPlan.MediaType?) async throws -> TitleSearch {
        mediaType == .tv
            ? try await TitleSearch(tvSeries: dataSource.searchTVSeries(query: query))
            : try await TitleSearch(movies: dataSource.searchMovies(query: query))
    }

    /// Answers a plan with the titles found for the names in it.
    ///
    /// These come from a search, which takes no filters, so the others are applied here
    /// one after another, each dropped if it would leave nothing. The people are first
    /// and then the date, as the prompt names those most precisely.
    func result(
        for titles: TitleSearch,
        names: WeighedNames,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let plan = names.plan
        var titles = titles
        // Nothing found by a search says these.
        var isRelaxed = plan.moodTerm != nil || !plan.companies.isEmpty || !names.studioIDs.isEmpty

        let people = try await films(ofPeopleIn: names, into: &degradations)
        isRelaxed = isRelaxed || people.isInAnotherJob
        for films in people.films {
            let isNarrowed = titles.narrow(movies: { films.contains($0.id) }, tvSeries: { _ in false })
            isRelaxed = isRelaxed || !isNarrowed
        }
        let isFiltered = try await narrow(&titles, by: plan, into: &degradations)
        if isRelaxed || !isFiltered {
            degradations.append(.relaxedConstraints)
        }

        let movies = applyExclusions(titles.movies, plan: plan, name: \.title, into: &degradations)
        let tvSeries = applyExclusions(titles.tvSeries, plan: plan, name: \.name, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            tvSeries: cap(dedupe(tvSeries)),
            degradations: degradations
        )
    }

    /// Keeps the titles that pass each of a plan's filters.
    ///
    /// - Returns: Whether some titles passed every one.
    private func narrow(
        _ titles: inout TitleSearch,
        by plan: SearchPlan,
        into degradations: inout [SearchDegradation]
    ) async throws -> Bool {
        var isMet = true
        if let bounds = bounds(for: plan) {
            isMet = titles.narrow(
                movies: { isReleased($0.releaseDate, within: bounds) },
                tvSeries: { isReleased($0.firstAirDate, within: bounds) }
            )
        }
        if let window = releaseWindow(for: plan) {
            let isAsked = titles.tvSeries.isEmpty ? { _ in true } : try await isTVSeriesAsked(for: plan)
            isMet = titles.narrow(movies: { window.contains($0.releaseDate) }, tvSeries: isAsked) && isMet
        }
        let genreIDs = try await resolveGenres(plan.genres, mediaType: plan.mediaType, into: &degradations)
        isMet = titles.narrow(
            movies: { genreIDs.allSatisfy($0.genreIDs.contains) },
            tvSeries: { genreIDs.allSatisfy($0.genreIDs.contains) }
        ) && isMet
        if let language = Self.nonBlank(plan.originalLanguage) {
            isMet = titles.narrow(
                movies: { $0.originalLanguage == language },
                tvSeries: { $0.originalLanguage == language }
            ) && isMet
        }
        if let country = Self.nonBlank(plan.originCountry) {
            isMet = titles.narrow(
                movies: { $0.originCountry?.contains(country) == true },
                tvSeries: { $0.originCountries.contains(country) }
            ) && isMet
        }
        let minRating = Self.sanitizedRating(plan.minRating) ?? 0
        isMet = titles.narrow(
            movies: { $0.voteAverage ?? 0 >= minRating },
            tvSeries: { $0.voteAverage ?? 0 >= minRating }
        ) && isMet
        return try await narrowRuntime(of: &titles, by: plan) && isMet
    }

    func narrowRuntime(of titles: inout TitleSearch, by plan: SearchPlan) async throws -> Bool {
        var inputs = ResolvedInputs()
        inputs.runtimeMin = Self.sanitizedRuntime(plan.runtimeMinMinutes)
        inputs.runtimeMax = Self.sanitizedRuntime(plan.runtimeMaxMinutes)
        guard inputs.hasRuntime else {
            return true
        }
        // Each runtime is a request, so no more are read than fit in the result.
        let matching = try await Set(matchingRuntime(cap(dedupe(titles.movies)), inputs: inputs).map(\.id))
        return titles.narrow(movies: { matching.contains($0.id) }, tvSeries: { _ in false })
    }

    /// The films each person in a plan has the part in that it asks for. A film has to
    /// be in all of them.
    ///
    /// - Returns: The films, and whether they are from another job than the one asked for,
    ///   because nobody named has done that.
    private func films(
        ofPeopleIn names: WeighedNames,
        into degradations: inout [SearchDegradation]
    ) async throws -> (films: [Set<Movie.ID>], isInAnotherJob: Bool) {
        guard !names.plan.people.isEmpty || !names.plan.crew.isEmpty else {
            return ([], false)
        }
        let named = try await namedPeople(in: names.plan, known: names.people, into: &degradations)
        let crew = try await limit(crewFilms(of: named.crew), to: named.castOrCrew)
        let made = crew.inJob.flatMap { $0.isEmpty ? nil : $0 } ?? crew.inAnyJob
        var films = made.map { [$0.asked.isEmpty ? $0.others : $0.asked] } ?? []
        for person in named.cast {
            try await films.append(dataSource.movieIDs(withCastMember: person.id))
        }
        return (films, crew.inJob?.isEmpty == true && crew.inAnyJob?.isEmpty == false)
    }

}
