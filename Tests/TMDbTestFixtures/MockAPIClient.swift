//
//  MockAPIClient.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
import TMDb

///
/// An `APIClient` double that records each request and serves stubbed responses
/// in the order they were added.
///
/// State is `NSLock`-guarded, so one instance is safe to drive from many
/// concurrent callers.
///
/// A missing or mistyped stub records a test issue and throws
/// `TMDbError.unknown`, failing only the test that hit it rather than trapping
/// the whole parallel test process.
///
package final class MockAPIClient: APIClient, @unchecked Sendable {

    private let lock = NSLock()
    private var storage = Storage()

    private struct Storage {
        var requests: [any APIRequest] = []
        var responses: [Result<Any, TMDbError>] = []
        var requestIndex = 0
    }

    package init() {}

    /// Every request performed so far, in the order performed.
    package var requests: [any APIRequest] {
        withLock { $0.requests }
    }

    /// The most recently performed request.
    package var lastRequest: (any APIRequest)? {
        withLock { $0.requests.last }
    }

    ///
    /// The number of stubbed responses not yet served.
    ///
    /// Stubs are consumed by call index, so a non-zero count after the code under
    /// test has run means it made fewer calls than the test stubbed for.
    ///
    package var remainingResponseCount: Int {
        withLock { max($0.responses.count - $0.requestIndex, 0) }
    }

    /// Appends a response to serve to the next unserved request.
    package func addResponse(_ result: Result<Any, TMDbError>) {
        withLock { $0.responses.append(result) }
    }

    /// The request performed at `index`, if any.
    package func request(atRequestIndex index: Int) -> (any APIRequest)? {
        withLock { storage in
            guard storage.requests.indices.contains(index) else {
                return nil
            }

            return storage.requests[index]
        }
    }

    private func withLock<R>(_ body: (inout Storage) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&storage)
    }

}

package extension MockAPIClient {

    func perform<Request: APIRequest>(
        _ request: Request
    ) async throws(TMDbError) -> Request.Response {
        let (index, stub) = withLock { storage -> (Int, Result<Any, TMDbError>?) in
            let index = storage.requestIndex
            storage.requestIndex += 1
            storage.requests.append(request)
            let stub = storage.responses.indices.contains(index) ? storage.responses[index] : nil
            return (index, stub)
        }

        guard let stub else {
            Issue.record("MockAPIClient: no response stubbed for request index \(index) (\(Request.self))")
            throw .unknown
        }

        guard let value = try stub.get() as? Request.Response else {
            Issue.record(
                """
                MockAPIClient: the response stubbed for request index \(index) is not a \
                \(String(describing: Request.Response.self)) (\(Request.self))
                """
            )
            throw .unknown
        }

        return value
    }

}

package extension MockAPIClient {

    /// Clears every recorded request and stubbed response.
    func reset() {
        withLock { $0 = Storage() }
    }

}
