//
//  SearchPlanExecutor+Resolution.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// A search result that carries a vote count, used to rank title matches.
protocol VoteCounted {
    var voteCount: Int? { get }
}

extension MovieListItem: VoteCounted {}
extension TVSeriesListItem: VoteCounted {}

// MARK: - Title resolution

extension SearchPlanExecutor {

    /// The resolved identity of a title-bearing query.
    enum ResolvedShow: Equatable {
        case movie(Movie.ID)
        case tvSeries(TVSeries.ID)
    }

    /// Answers a "by person" TV query from the person's TV credits, since TMDb's
    /// discover/tv cannot filter by person. Credits arrive ranked by relevance
    /// (episode count) from the data source, so that order is preserved.
    func executeByPersonTVSeries(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let personIDs = try await resolvePeople(plan.people, into: &degradations)
        guard !personIDs.isEmpty else {
            return try await executeUnderspecified(plan, degradations: &degradations)
        }

        var series: [TVSeriesListItem] = []
        for id in personIDs {
            series += try await dataSource.tvSeriesCredits(forPerson: id)
        }

        let bounds = plan.date.map(yearBounds(for:))
        series = filterByYear(series, bounds: bounds, date: { $0.firstAirDate })
        series = applyExclusions(series, plan: plan, name: { $0.name }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            tvSeries: cap(dedupe(series)),
            degradations: degradations
        )
    }

    func credits(forTitle plan: SearchPlan) async throws -> ShowCredits? {
        guard let title = plan.title,
              let show = try await resolveShow(title: title, mediaType: plan.mediaType)
        else {
            return nil
        }

        switch show {
        case .movie(let id): return try await dataSource.movieCredits(forMovie: id)
        case .tvSeries(let id): return try await dataSource.tvSeriesCredits(forTVSeries: id)
        }
    }

    /// Resolves a title to a movie or TV series, trying each way of searching for it
    /// until one finds an exact match. If none does, the earliest to find anything
    /// decides.
    func resolveShow(title: String, mediaType: SearchPlan.MediaType?) async throws -> ResolvedShow? {
        var closest: ResolvedShow?
        for (title, year) in Self.searches(forTitle: title) {
            guard let candidate = try await bestCandidate(title: title, year: year, mediaType: mediaType) else {
                continue
            }
            if candidate.isExact {
                return candidate.show
            }
            closest = closest ?? candidate.show
        }
        return closest
    }

    /// The searches that could find a title, most literal first:
    ///
    /// - The title as written.
    /// - Without a year at the end, which can be part of the title ("Blade Runner
    ///   2049") or the release year ("Dune 1984").
    /// - With its number in the other spelling, because TMDb's search for "Die Hard
    ///   II" does not return "Die Hard 2".
    private static func searches(forTitle title: String) -> [(title: String, year: Int?)] {
        var searches: [(title: String, year: Int?)] = [(title, nil)]
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.count > 1, let last = words.last, SearchPlanLexicon.isYear(last) {
            searches.append((words.dropLast().joined(separator: " "), Int(last)))
        }
        if let (title, year) = searches.last, let respelled = TitleNumber.respelling(title) {
            searches.append((respelled, year))
        }
        return searches
    }

    private struct Candidate {
        let show: ResolvedShow
        let match: TitleMatch
        let score: Double

        var isExact: Bool {
            match == .exact || match == .exactIgnoringArticles
        }
    }

    /// When the media type is known the matching endpoint is used; when it is
    /// ambiguous (e.g. "cast of Breaking Bad") the best movie and best TV candidate
    /// are compared, so "Breaking Bad" resolves to the series rather than the "El
    /// Camino" movie.
    ///
    /// Results from `year` are preferred, but a year that matches none is ignored.
    private func bestCandidate(
        title: String,
        year: Int?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> Candidate? {
        async let movieResults = mediaType == .tv ? [] : dataSource.searchMovies(query: title)
        async let tvResults = mediaType == .movie ? [] : dataSource.searchTVSeries(query: title)
        var movies = try await movieResults
        var tvSeries = try await tvResults

        if let year {
            let bounds = (from: year, to: year)
            let moviesFromYear = filterByYear(movies, bounds: bounds, date: \.releaseDate)
            let tvSeriesFromYear = filterByYear(tvSeries, bounds: bounds, date: \.firstAirDate)
            if !moviesFromYear.isEmpty || !tvSeriesFromYear.isEmpty {
                movies = moviesFromYear
                tvSeries = tvSeriesFromYear
            }
        }

        let movie = Self.best(movies, query: title, name: \.title)
            .map { Candidate(show: .movie($0.id), match: $0.match, score: $0.score) }
        let tv = Self.best(tvSeries, query: title, name: \.name)
            .map { Candidate(show: .tvSeries($0.id), match: $0.match, score: $0.score) }
        guard let movie, let tv else {
            return movie ?? tv
        }
        // A tie resolves in favour of the movie.
        return tv.score > movie.score ? tv : movie
    }

    /// The best-scoring candidate among the top results, by `TitleMatch.score(voteCount:)`.
    /// Equal scores keep TMDb's order. Only the top 8 results are scanned, so a
    /// title TMDb ranks lower than that is missed.
    private static func best<Item: Identifiable & VoteCounted>(
        _ items: [Item],
        query: String,
        name: (Item) -> String
    ) -> (id: Item.ID, match: TitleMatch, score: Double)? {
        var best: (id: Item.ID, match: TitleMatch, score: Double)?
        for item in items.prefix(8) {
            let match = TitleMatch(title: name(item), query: query)
            let score = match.score(voteCount: item.voteCount)
            if best.map({ score > $0.score }) ?? true {
                best = (id: item.id, match: match, score: score)
            }
        }
        return best
    }

}
