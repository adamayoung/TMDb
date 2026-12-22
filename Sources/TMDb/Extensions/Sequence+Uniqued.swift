//
//  Sequence+Uniqued.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension Sequence where Element: Hashable, Element: Identifiable {

    func uniqued() -> [Element] {
        uniqued(by: \.id)
    }

}

extension Sequence {

    /// Keeps the first element for each key, in order.
    func uniqued<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert(key($0)).inserted }
    }

}
