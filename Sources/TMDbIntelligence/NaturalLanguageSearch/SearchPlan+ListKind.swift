//
//  SearchPlan+ListKind.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

public extension SearchPlan {

    ///
    /// A top-level curated list.
    ///
    /// TMDb adds curated lists over time, so this is a struct with static members
    /// rather than an enum: a new list kind can ship in a **minor** release
    /// without breaking a `switch` you have already written. Match the kinds you
    /// handle and cover the rest with a `default:`.
    ///
    struct ListKind: Sendable, Equatable, Hashable, CustomStringConvertible {

        enum Kind: Hashable {
            case trending
            case trendingThisWeek
            case popular
            case topRated
            case nowPlaying
            case upcoming
            case airingToday
        }

        let kind: Kind

        private init(kind: Kind) {
            self.kind = kind
        }

        /// Titles trending today.
        public static let trending = ListKind(kind: .trending)

        /// Titles trending over the last seven days.
        public static let trendingThisWeek = ListKind(kind: .trendingThisWeek)

        /// Popular titles.
        public static let popular = ListKind(kind: .popular)

        /// Top-rated titles.
        public static let topRated = ListKind(kind: .topRated)

        /// Movies now playing in cinemas.
        public static let nowPlaying = ListKind(kind: .nowPlaying)

        /// Movies not released yet, or TV series that have not started.
        public static let upcoming = ListKind(kind: .upcoming)

        /// TV series airing today.
        public static let airingToday = ListKind(kind: .airingToday)

        ///
        /// A textual representation of the list kind.
        ///
        public var description: String {
            switch kind {
            case .trending: "trending"
            case .trendingThisWeek: "trendingThisWeek"
            case .popular: "popular"
            case .topRated: "topRated"
            case .nowPlaying: "nowPlaying"
            case .upcoming: "upcoming"
            case .airingToday: "airingToday"
            }
        }

    }

}
