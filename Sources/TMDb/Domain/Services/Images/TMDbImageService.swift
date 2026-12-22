//
//  TMDbImageService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbImageService: ImageService {

    private let store: APIConfigurationStore

    init(configurationProvider: some APIConfigurationProvider) {
        self.store = APIConfigurationStore(configurationProvider: configurationProvider)
    }

    func imagesConfiguration() async throws(TMDbError) -> ImagesConfiguration {
        try await store.apiConfiguration().images
    }

    @discardableResult
    func refresh() async throws(TMDbError) -> ImagesConfiguration {
        try await store.refresh().images
    }

}
