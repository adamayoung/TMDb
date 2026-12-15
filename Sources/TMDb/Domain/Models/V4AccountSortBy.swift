//
//  V4AccountSortBy.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// A sort order for the items in a v4 account's favourites, watchlist or
/// ratings.
///
/// TMDb accepts only one field here: when the item was added.
///
public enum V4AccountSortBy: CustomStringConvertible, Equatable, Hashable, Sendable {

    ///
    /// By when the item was added to the favourites, watchlist or ratings.
    ///
    case createdAt(descending: Bool = false)

    ///
    /// A textual representation of this sort, as TMDb expects it.
    ///
    public var description: String {
        switch self {
        case .createdAt(let descending):
            "created_at.\(descending ? "desc" : "asc")"
        }
    }

}
