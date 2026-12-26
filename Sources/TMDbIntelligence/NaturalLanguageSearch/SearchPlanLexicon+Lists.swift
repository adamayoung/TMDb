//
//  SearchPlanLexicon+Lists.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The vocabulary of TMDb's curated lists.
///
extension SearchPlanLexicon {

    private static let listKinds: [(phrases: [String], kind: SearchPlan.ListKind)] = [
        (["trending"], .trending),
        // Before the cinema phrases, which only say where: "upcoming movies in cinemas".
        (["upcoming", "coming soon"], .upcoming),
        (["now playing", "in cinemas", "in theaters", "in theatres", "new releases", "out now"], .nowPlaying),
        (["airing today", "on tv today", "on air today"], .airingToday),
        (["top rated", "highly rated", "best rated"], .topRated),
        (["most popular", "popular"], .popular)
    ]

    /// Every phrase that names a list, as words.
    static let listPhrases = listKinds.flatMap(\.phrases).map { $0.split(separator: " ").map(String.init) }

    /// Phrases that ask for a week's trending titles rather than today's.
    private static let weekPhrases = ["this week", "the week", "weekly", "past week"]

    static func listKind(in text: String) -> SearchPlan.ListKind? {
        let kind = listKinds.first { contains(text, anyOf: $0.phrases) }?.kind
        return kind == .trending && contains(text, anyOf: weekPhrases) ? .trendingThisWeek : kind
    }

    /// Whether a list prompt also asks for something a curated list cannot do.
    ///
    /// TMDb's curated lists take no date, runtime or rating, so "popular movies from
    /// the 90s" has to be answered another way. The trending, now-playing, upcoming
    /// and airing-today lists are already about the present, so "this year" adds
    /// nothing to them and only an explicit date counts.
    static func isFilteredList(_ text: String) -> Bool {
        guard let kind = listKind(in: text) else {
            return false
        }
        if hasRuntimeCue(text) || RuntimeRatingParser.numericRating(text) != nil {
            return true
        }
        let date = RelativeDateParser.parse(text)
        if kind == .popular || kind == .topRated {
            return date != nil || hasDateCue(text)
        }
        switch date {
        case .decade, .exactYear, .between, .lastYear, .lastNYears, .since, .upTo: return true
        case .thisYear, .recent, .none: return false
        }
    }

}
