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
        // A date on a cast or crew question says which release is meant ("who
        // directed Dune in 1984").
        guard let title = plan.title,
              let show = try await resolveShow(
                  title: title,
                  mediaType: plan.mediaType,
                  released: plan.date.map(yearBounds(for:))
              )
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
    /// release year ("Dune 1984", "Dune (1984)"), so the title is searched as
    /// written first. Unless that finds an exact match, it is searched again
    /// without the year, and an exact match there wins over whatever the first
    /// search turned up.
    ///
    /// If there is still no exact match, a title with a number in it is searched
    /// again in the other spelling, because TMDb's search for "Die Hard II" does not
    /// return "Die Hard 2". A year at the end is left out of that search and picks
    /// the release, as in "Halloween 2 2009".
    ///
    /// - Parameters:
    ///   - title: The title as typed.
    ///   - mediaType: The kind of title asked for, if the prompt said.
    ///   - released: The years the title was released in, if the prompt said.
    func resolveShow(
        title: String,
        mediaType: SearchPlan.MediaType?,
        released: (from: Int, to: Int)? = nil
    ) async throws -> ResolvedShow? {
        var title = title
        var released = released
        var closest = try await bestCandidate(title: title, released: released, mediaType: mediaType)

        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        if closest?.isExact != true, words.count > 1,
           let last = words.last?.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation),
           SearchPlanLexicon.isYear(last), let year = Int(last) {
            title = words.dropLast().joined(separator: " ")
            released = (from: year, to: year)
            let withoutYear = try await bestCandidate(title: title, released: released, mediaType: mediaType)
            if closest == nil || withoutYear?.isExact == true {
                closest = withoutYear
            }
        }

        guard closest?.isExact != true,
              let respelledTitle = TitleNumber.respelling(title),
              let respelled = try await bestCandidate(title: respelledTitle, released: released, mediaType: mediaType)
        else {
            return closest?.show
        }
        guard let closest, respelled.score <= closest.score * Self.typedSpellingAdvantage else {
            return respelled.show
        }
        return closest.show
    }

    /// How many times the score of the typed spelling's result the other spelling's
    /// must have to replace it. TMDb can match a title the result does not carry, so
    /// "Matrix 2" already finds "The Matrix Reloaded" (12,714 votes) and must not
    /// become the obscure "Matrix II" (0). "Die Hard 2" (6,797) still replaces "Die
    /// Hard: With a Vengeance" (7,050).
    private static let typedSpellingAdvantage = 100.0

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
    /// Results from the `released` years are preferred, but years that match none
    /// are ignored.
    private func bestCandidate(
        title: String,
        released: (from: Int, to: Int)?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> Candidate? {
        async let movieResults = mediaType == .tv ? [] : dataSource.searchMovies(query: title)
        async let tvResults = mediaType == .movie ? [] : dataSource.searchTVSeries(query: title)
        var movies = try await movieResults
        var tvSeries = try await tvResults

        if let released {
            let moviesFromYears = filterByYear(movies, bounds: released, date: \.releaseDate)
            let tvSeriesFromYears = filterByYear(tvSeries, bounds: released, date: \.firstAirDate)
            if !moviesFromYears.isEmpty || !tvSeriesFromYears.isEmpty {
                movies = moviesFromYears
                tvSeries = tvSeriesFromYears
            }
        }

        let movie = Self.best(movies, query: title, names: { [$0.title, $0.originalTitle] })
            .map { Candidate(show: .movie($0.id), match: $0.match, score: $0.score) }
        let tv = Self.best(tvSeries, query: title, names: { [$0.name, $0.originalName] })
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
    ///
    /// A result is scored on whichever of its names matches best, so a film typed
    /// by its original title ("La vita è bella") is as exact a match as an
    /// obscure film that has that as its only title.
    private static func best<Item: Identifiable & VoteCounted>(
        _ items: [Item],
        query: String,
        names: (Item) -> [String]
    ) -> (id: Item.ID, match: TitleMatch, score: Double)? {
        var best: (id: Item.ID, match: TitleMatch, score: Double)?
        for item in items.prefix(8) {
            for name in names(item) {
                let match = TitleMatch(title: name, query: query)
                let score = match.score(voteCount: item.voteCount)
                if best.map({ score > $0.score }) ?? true {
                    best = (id: item.id, match: match, score: score)
                }
            }
        }
        return best
    }

}
