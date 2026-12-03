//
//  TMDbPersonService+Translations.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension TMDbPersonService {

    func translations(
        forPerson personID: Person.ID
    ) async throws(TMDbError) -> TranslationCollection<PersonTranslationData> {
        let request = PersonTranslationsRequest(id: personID)

        return try await apiClient.perform(request)
    }

}
