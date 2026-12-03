//
//  TMDbReviewService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbReviewService: ReviewService {

    private let apiClient: any APIClient

    init(apiClient: some APIClient) {
        self.apiClient = apiClient
    }

    func details(
        forReview id: Review.ID
    ) async throws(TMDbError) -> Review {
        try Self.validate(id: id)
        let request = ReviewRequest(id: id)

        return try await apiClient.perform(request)
    }

}

extension TMDbReviewService {

    private static func validate(id: Review.ID) throws(TMDbError) {
        try id.validateNotEmpty(message: "Review ID must not be empty")
    }

}
