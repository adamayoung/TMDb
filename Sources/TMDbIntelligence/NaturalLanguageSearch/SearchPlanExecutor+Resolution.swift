//
//  SearchPlanExecutor+Resolution.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

/// A search result that carries a popularity score, used to rank title matches.
protocol PopularityRanked {
    var popularity: Double? { get }
}

extension MovieListItem: PopularityRanked {}
extension TVSeriesListItem: PopularityRanked {}

// MARK: - Title resolution

extension SearchPlanExecutor {

    /// The resolved identity of a title-bearing query.
    enum ResolvedShow {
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

    /// Resolves a title to a movie or TV series.
    ///
    /// A year at the end can be part of the title ("Blade Runner 2049") or the
    /// release year ("Dune 1984"), so the title is searched as written first. Unless
    /// that finds an exact match, it is searched again without the year, and an
    /// exact match there wins over whatever the first search turned up.
    func resolveShow(title: String, mediaType: SearchPlan.MediaType?) async throws -> ResolvedShow? {
        let asWritten = try await bestCandidate(title: title, year: nil, mediaType: mediaType)
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        guard asWritten?.isExact != true,
              words.count > 1, let last = words.last, SearchPlanLexicon.isYear(last)
        else {
            return asWritten?.show
        }

        let withoutYear = try await bestCandidate(
            title: words.dropLast().joined(separator: " "),
            year: Int(last),
            mediaType: mediaType
        )
        if let withoutYear, withoutYear.isExact {
            return withoutYear.show
        }
        return (asWritten ?? withoutYear)?.show
    }

    private struct Candidate {
        let show: ResolvedShow
        let score: Double

        var isExact: Bool {
            score >= SearchPlanExecutor.exactMatchScore
        }
    }

    /// When the media type is known the matching endpoint is used; when it is
    /// ambiguous (e.g. "cast of Breaking Bad") the best movie and best TV candidate
    /// are compared, preferring an exact title match and then popularity — so
    /// "Breaking Bad" resolves to the series rather than the "El Camino" movie. The
    /// top few results are scanned (not just the first) so an exact match that isn't
    /// the top hit still wins (e.g. "Jaws", where "Cruel Jaws" ranks first).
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
            .map { Candidate(show: .movie($0.id), score: $0.score) }
        let tv = Self.best(tvSeries, query: title, name: \.name)
            .map { Candidate(show: .tvSeries($0.id), score: $0.score) }
        guard let movie, let tv else {
            return movie ?? tv
        }
        // Ties (equal title match and popularity) resolve in favour of the movie.
        return tv.score > movie.score ? tv : movie
    }

    /// The best-scoring candidate among the top results: an exact (case-insensitive)
    /// title match dominates, with popularity as the tie-breaker. Only the top 8
    /// results are scanned — an exact match buried past position 8 by TMDb's own
    /// ordering (possible for titles with many near-homonyms) would be missed.
    private static func best<Item: Identifiable & PopularityRanked>(
        _ items: [Item],
        query: String,
        name: (Item) -> String
    ) -> (id: Item.ID, score: Double)? {
        items.prefix(8)
            .map { (id: $0.id, score: matchScore(title: name($0), query: query, popularity: $0.popularity)) }
            .max { $0.score < $1.score }
    }

    private static let exactMatchScore = 1_000_000.0

    /// Scores a candidate: an exact title match dominates, with popularity as the
    /// tie-breaker.
    static func matchScore(title: String, query: String, popularity: Double?) -> Double {
        (isExactMatch(title: title, query: query) ? exactMatchScore : 0) + (popularity ?? 0)
    }

    /// Compares titles without regard to case, or to punctuation around words:
    /// people type "Once Upon a Time in Hollywood" for "Once Upon a Time in...
    /// Hollywood", and an obscure title without the dots must not beat it.
    private static func isExactMatch(title: String, query: String) -> Bool {
        if title.caseInsensitiveCompare(query) == .orderedSame {
            return true
        }
        let normalized = SearchPlanLexicon.normalize(title)
        return !normalized.isEmpty && normalized == SearchPlanLexicon.normalize(query)
    }

}
