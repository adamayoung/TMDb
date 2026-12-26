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

    /// Resolves a title to a movie or TV series.
    ///
    /// A year at the end can be part of the title ("Blade Runner 2049") or the
    /// release year ("Dune 1984", "Dune (1984)"), so the title is searched as
    /// written first. Unless that finds an exact match, it is searched again
    /// without the year, and an exact match there wins over whatever the first
    /// search turned up.
    ///
    /// If there is still no exact match, a title with a number in it is searched
    /// again with the number in digits and then in Roman numerals, because TMDb's
    /// search for "Die Hard II" does not return "Die Hard 2". A year at the end is
    /// left out of those searches and picks the release, as in "Halloween 2 2009".
    /// Respelled results are compared with each other on score alone.
    ///
    /// - Parameters:
    ///   - title: The title as typed.
    ///   - mediaType: The kind of title asked for, if the prompt said.
    ///   - preferredType: The kind to choose when both kinds have a known title of
    ///     this name. Unlike `mediaType` it rules nothing out.
    ///   - released: The years the title was released in, if the prompt said.
    func resolveShow(
        title: String,
        mediaType: SearchPlan.MediaType?,
        preferring preferredType: SearchPlan.MediaType? = nil,
        released: (from: Int, to: Int)? = nil
    ) async throws -> ResolvedShow? {
        var title = title
        var released = released

        func bestMatch(for title: String, released: (from: Int, to: Int)?) async throws -> Candidate? {
            let best = try await bestCandidates(title: title, released: released, mediaType: mediaType)
            return Self.choose(movie: best.movie, tvSeries: best.tvSeries, preferring: preferredType)
        }

        var closest = try await bestMatch(for: title, released: released)

        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        if closest?.isExact != true, words.count > 1,
           let last = words.last?.trimmingCharacters(in: SearchPlanLexicon.edgePunctuation),
           SearchPlanLexicon.isYear(last), let year = Int(last) {
            title = words.dropLast().joined(separator: " ")
            released = (from: year, to: year)
            let withoutYear = try await bestMatch(for: title, released: released)
            if closest == nil || withoutYear?.isExact == true {
                closest = withoutYear
            }
        }

        let scoreToBeat = (closest?.score ?? 0) * Self.typedSpellingAdvantage
        for respelledTitle in TitleNumber.respellings(of: title) {
            guard closest?.isExact != true else {
                break
            }
            let respelled = try await bestMatch(for: respelledTitle, released: released)
            if let respelled, respelled.score > max(scoreToBeat, closest?.score ?? 0) {
                closest = respelled
            }
        }
        return closest?.show
    }

    /// How many times the score of the typed spelling's result another spelling's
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
            match.isExact
        }
    }

    /// The best movie and the best TV series for a title, or only one of them when
    /// the media type is known.
    ///
    /// Results from the `released` years are preferred, but years that match none
    /// are ignored.
    private func bestCandidates(
        title: String,
        released: (from: Int, to: Int)?,
        mediaType: SearchPlan.MediaType?
    ) async throws -> (movie: Candidate?, tvSeries: Candidate?) {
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
        return (movie, tv)
    }

    /// Chooses between a movie and a TV series, so "Breaking Bad" resolves to the
    /// series rather than the "El Camino" movie. A tie goes to the movie.
    ///
    /// An exact title of the preferred kind is kept unless the other is far better
    /// known: "shows like Fargo" means the series (3,596 votes, against 9,749 for
    /// the film), and "movies like Stranger Things" does not mean the 2013 film (86,
    /// against 22,369).
    private static func choose(
        movie: Candidate?,
        tvSeries: Candidate?,
        preferring preferredType: SearchPlan.MediaType?
    ) -> Candidate? {
        guard let movie, let tvSeries else {
            return movie ?? tvSeries
        }
        let movieAdvantage = preferredType == .movie && movie.isExact ? preferredTypeAdvantage : 1
        let tvAdvantage = preferredType == .tv && tvSeries.isExact ? preferredTypeAdvantage : 1
        return tvSeries.score * tvAdvantage > movie.score * movieAdvantage ? tvSeries : movie
    }

    /// Twenty keeps the series "Limitless", with a twelfth of the film's votes, and
    /// lets go of the film "Bates Motel", with a twentieth of the series'.
    private static let preferredTypeAdvantage = 20.0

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
