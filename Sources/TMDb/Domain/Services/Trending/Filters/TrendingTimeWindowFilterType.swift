//
//  TrendingTimeWindowFilterType.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// The time window to fetch trending movies, TV series or people over.
///
public enum TrendingTimeWindowFilterType: String, Sendable {

    ///
    /// Day time window filter.
    ///
    case day

    ///
    /// Week time window filter.
    ///
    case week

}
