//
//  TMDbCreditService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbCreditService: CreditService {

    private let apiClient: any APIClient

    init(apiClient: some APIClient) {
        self.apiClient = apiClient
    }

    func details(forCredit id: Credit.ID) async throws(TMDbError) -> Credit {
        try Self.validate(id: id)
        let request = CreditRequest(id: id)

        return try await apiClient.perform(request)
    }

}

extension TMDbCreditService {

    private static func validate(id: Credit.ID) throws(TMDbError) {
        try id.validateNotEmpty(message: "Credit ID must not be empty")
    }

}
