//
//  AuthenticateURLMockBuilder.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb

final class AuthenticateURLMockBuilder: AuthenticateURLBuilding, @unchecked Sendable {

    private let lock = NSLock()
    private var storage: Storage

    private struct Storage {
        var authenticateURLResult: URL
        var lastRequestToken: String?
        var lastRedirectURL: URL?
    }

    var authenticateURLResult: URL {
        get { withLock { $0.authenticateURLResult } }
        set { withLock { $0.authenticateURLResult = newValue } }
    }

    var lastRequestToken: String? {
        withLock { $0.lastRequestToken }
    }

    var lastRedirectURL: URL? {
        withLock { $0.lastRedirectURL }
    }

    init() {
        let authenticateURLResult: URL = {
            guard let url = URL(string: "https://some.domain.com/authenticate") else {
                fatalError()
            }

            return url
        }()
        self.storage = Storage(authenticateURLResult: authenticateURLResult)
    }

    func authenticateURL(with requestToken: String) -> URL {
        authenticateURL(with: requestToken, redirectURL: nil)
    }

    func authenticateURL(with requestToken: String, redirectURL: URL?) -> URL {
        withLock { storage in
            storage.lastRequestToken = requestToken
            storage.lastRedirectURL = redirectURL

            return storage.authenticateURLResult
        }
    }

    private func withLock<R>(_ body: (inout Storage) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&storage)
    }

}
