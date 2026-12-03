//
//  TMDbCertificationService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

final class TMDbCertificationService: CertificationService {

    private let apiClient: any APIClient

    init(apiClient: some APIClient) {
        self.apiClient = apiClient
    }

    func movieCertifications() async throws(TMDbError) -> [String: [Certification]] {
        let request = MovieCertificationsRequest()

        return try await apiClient.perform(request).certifications
    }

    func tvSeriesCertifications() async throws(TMDbError) -> [String: [Certification]] {
        let request = TVSeriesCertificationsRequest()

        return try await apiClient.perform(request).certifications
    }

}
