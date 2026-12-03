//
//  TMDbImageService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbImageService: ImageService {

    private let store: APIConfigurationStore

    init(configurationService: some ConfigurationService) {
        self.store = APIConfigurationStore(configurationService: configurationService)
    }

    func imagesConfiguration() async throws(TMDbError) -> ImagesConfiguration {
        try await store.apiConfiguration().images
    }

    @discardableResult
    func refresh() async throws(TMDbError) -> ImagesConfiguration {
        try await store.refresh().images
    }

}
