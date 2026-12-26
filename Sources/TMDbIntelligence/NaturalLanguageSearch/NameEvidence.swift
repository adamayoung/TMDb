//
//  NameEvidence.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// How strongly each reading of the name in "X movies" is meant, so that the
/// strongest can be chosen.
///
/// TMDb has a person for nearly any word, so finding one proves little: "Rocky"
/// finds Rocky Carroll, and "Marvel" Elizabeth Marvel. What tells the readings
/// apart is how well known each is. Titles and studios have votes for that. People
/// only have a popularity, which is converted to the same scale. ADR-0036 has the
/// names each number was chosen by.
///
enum NameEvidence {

    /// Evidence no studio is worth looking up against. A studio needs a fifth film
    /// with three times these votes to beat it.
    static let decisive = 5000.0

    /// How many votes a person's popularity is worth. Series get about a quarter of
    /// the votes films do.
    private static func votesPerPopularity(for mediaType: SearchPlan.MediaType?) -> Double {
        mediaType == .tv ? 150 : 600
    }

    /// The least that counts beside a list word, which is a person of popularity 1.
    /// "popular X movies" can be answered with the popular list, and that is better
    /// than somebody nobody knows.
    static func minimumBesideListWord(for mediaType: SearchPlan.MediaType?) -> Double {
        votesPerPopularity(for: mediaType)
    }

    /// How well known a person is, counted in votes.
    ///
    /// Having the whole name counts ten times as much as sharing a part of it, so
    /// "Cher" is Cher while "Lucy" is not Lucy Liu.
    static func person(_ person: PersonListItem, name: String, mediaType: SearchPlan.MediaType?) -> Double {
        let hasWholeName = [person.name, person.originalName].contains { TitleMatch(title: $0, query: name) == .exact }
        return (person.popularity ?? 0) * votesPerPopularity(for: mediaType) * (hasWholeName ? 10 : 1)
    }

    /// The votes of the best known title of this name, or nil when no title has it.
    ///
    /// A title that only begins with the name counts for a third of its votes,
    /// which is what keeps "Prince" from being *Prince of Persia*.
    static func titles(_ titles: TitleSearch, name: String) -> Double? {
        let movies = titles.movies.compactMap {
            votes($0.voteCount, titles: [$0.title, $0.originalTitle], name: name)
        }
        let tvSeries = titles.tvSeries.compactMap {
            votes($0.voteCount, titles: [$0.name, $0.originalName], name: name)
        }
        return (movies + tvSeries).max()
    }

    private static func votes(_ voteCount: Int?, titles: [String], name: String) -> Double? {
        let votes = Double(voteCount ?? 0)
        return titles.compactMap { title in
            switch TitleMatch(title: title, query: name) {
            case .exact, .exactIgnoringArticles: votes
            case .startsWith: votes / 3
            case .other: nil
            }
        }
        .max()
    }

    /// A third of the votes of a studio's fifth best known title, or nil when it
    /// has not made five.
    ///
    /// Many film-makers have a company of their own name with one or two well-known
    /// films. A studio people ask for by name has a row of them.
    static func studio(voteCounts: [Int?]) -> Double? {
        let ranked = voteCounts.map { $0 ?? 0 }.sorted(by: >)
        guard ranked.count >= 5, ranked[4] > 0 else {
            return nil
        }
        return Double(ranked[4]) / 3
    }

}
