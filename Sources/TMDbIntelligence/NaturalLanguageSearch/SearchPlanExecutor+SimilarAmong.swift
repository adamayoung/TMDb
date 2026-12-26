//
//  SearchPlanExecutor+SimilarAmong.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension WeighedNames {

    /// Whether the plan has a part that TMDb's recommendations cannot be checked for.
    var needsDiscover: Bool {
        !plan.people.isEmpty || !plan.crew.isEmpty || !studioIDs.isEmpty
            || SearchPlanExecutor.nonBlank(plan.originalLanguage) != nil
            || SearchPlanExecutor.nonBlank(plan.originCountry) != nil
    }

}

extension SearchPlanExecutor {

    /// Answers "movies like Inception with Tom Hanks": finds his films, and puts those
    /// first that have the most genres in common with the title.
    ///
    /// TMDb recommends some 40 titles for one, which leaves nobody's films among them.
    ///
    /// - Returns: The titles, or `nil` when nobody has any of the names, as in "serial
    ///   killer movies like Se7en". The names are then in `degradations`.
    func executeSimilar(
        to show: ResolvedShow,
        among names: WeighedNames,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult? {
        var plan = names.plan
        plan.mediaType = plan.mediaType ?? show.mediaType
        var notes: [SearchDegradation] = []
        var inputs = try await resolveInputs(for: plan, names: names, into: &notes)
        guard inputs.hasSubject else {
            degradations += notes.filter { if case .unresolvedPerson = $0 { true } else { false } }
            return nil
        }
        degradations += [.similarityApproximated] + notes

        // Horror has no equivalent among the genres of TV series.
        let genreIDs = try await traits(of: show).genreIDs
        let isSameKind = plan.mediaType == show.mediaType
        let shared: ([Genre.ID]) -> Int = {
            isSameKind ? Set($0).intersection(genreIDs).count : GenreLexicon.sharedCount($0, genreIDs)
        }
        if inputs.genreIDs.isEmpty {
            inputs.similarGenreIDs = isSameKind
                ? genreIDs : GenreLexicon.equivalents(of: genreIDs, for: plan.mediaType ?? .movie)
        }

        var movies: [MovieListItem] = []
        var tvSeries: [TVSeriesListItem] = []
        if plan.mediaType == .tv {
            // Discover cannot find series by who is in them.
            if !inputs.personIDs.isEmpty, !degradations.contains(.relaxedConstraints) {
                degradations.append(.relaxedConstraints)
            }
            tvSeries = try await discoverTVSeries(for: plan, relaxing: inputs, into: &degradations)
        } else {
            movies = try await discoverMovies(for: plan, relaxing: inputs, into: &degradations)
        }
        movies = applyExclusions(
            movies.filter { show != .movie($0.id) }, plan: plan, name: \.title, into: &degradations
        )
        tvSeries = applyExclusions(
            tvSeries.filter { show != .tvSeries($0.id) }, plan: plan, name: \.name, into: &degradations
        )
        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            movies: cap(ranked(dedupe(movies), by: shared)),
            tvSeries: cap(ranked(dedupe(tvSeries), by: shared)),
            degradations: degradations
        )
    }

    /// Puts the titles first that share the most genres.
    func ranked<Item: ListedShow>(_ items: [Item], by sharedCount: ([Genre.ID]) -> Int) -> [Item] {
        items.enumerated()
            .map { (item: $1, offset: $0, shared: sharedCount($1.genreIDs)) }
            .sorted { ($1.shared, $0.offset) < ($0.shared, $1.offset) }
            .map(\.item)
    }

    func traits(of show: ResolvedShow) async throws -> TitleTraits {
        switch show {
        case .movie(let id): try await dataSource.traits(ofMovie: id)
        case .tvSeries(let id): try await dataSource.traits(ofTVSeries: id)
        }
    }

}
