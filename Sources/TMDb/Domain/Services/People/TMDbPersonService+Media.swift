//
//  TMDbPersonService+Media.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension TMDbPersonService {

    func taggedImages(
        forPerson personID: Person.ID,
        page: Int?
    ) async throws(TMDbError) -> TaggedImagePageableList {
        let request = PersonTaggedImagesRequest(
            id: personID, page: page
        )

        return try await apiClient.perform(request)
    }

}
