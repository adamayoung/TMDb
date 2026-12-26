//
//  MockNaturalLanguageSearchDataSource+Collections.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

// MARK: - Collections

extension MockNaturalLanguageSearchDataSource {

    var searchCollectionsResult: [CollectionListItem] {
        get { withLock { $0.searchCollectionsResult } }
        set { withLock { $0.searchCollectionsResult = newValue } }
    }

    /// The films of each collection. One that is not here has none.
    var collectionMovies: [Collection.ID: [MovieListItem]] {
        get { withLock { $0.collectionMovies } }
        set { withLock { $0.collectionMovies = newValue } }
    }

    var searchCollectionsQueries: [String] {
        withLock { $0.searchCollectionsQueries }
    }

    var collectionIDs: [Collection.ID] {
        withLock { $0.collectionIDs }
    }

    func searchCollections(query: String) async throws -> [CollectionListItem] {
        withLock { storage in
            storage.searchCollectionsQueries.append(query)
            return storage.searchCollectionsResult
        }
    }

    func movies(inCollection id: Collection.ID) async throws -> [MovieListItem] {
        withLock { storage in
            storage.collectionIDs.append(id)
            return storage.collectionMovies[id] ?? []
        }
    }

}
