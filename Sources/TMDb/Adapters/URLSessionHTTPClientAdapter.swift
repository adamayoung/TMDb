//
//  URLSessionHTTPClientAdapter.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

final class URLSessionHTTPClientAdapter: HTTPClient, Sendable {

    private let urlSession: URLSession

    /// A second session for user-specific requests, with **no** `URLCache`.
    ///
    /// The shared session installs a 1 GB on-disk `URLCache` that is
    /// process-wide, survives relaunch, and keys on URL alone. A v4 list read
    /// is private to one user yet has the same URL for every user — the token
    /// is in a header — so its response must never be stored there. Bypassing
    /// the *policy* alone is not enough: that stops a stale read, not the
    /// write.
    ///
    /// The configuration is **copied from the injected session** rather than
    /// built fresh, so `protocolClasses`, timeouts and
    /// `waitsForConnectivity` all carry over — without that, tests injecting a
    /// `MockURLProtocol` session would silently reach the live network here.
    ///
    /// The `.copy()` is load-bearing on Linux. On Apple platforms
    /// `URLSession.configuration` is `@NSCopying` and already hands back a
    /// copy, but swift-corelibs-foundation returns the **stored instance** —
    /// so mutating it would unhook the `URLCache` from the primary session too,
    /// disabling caching everywhere.
    private let noCacheURLSession: URLSession

    init(urlSession: URLSession) {
        self.urlSession = urlSession

        let configuration = urlSession.configuration.copy() as? URLSessionConfiguration
            ?? URLSessionConfiguration.default
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.noCacheURLSession = URLSession(configuration: configuration)
    }

    /// Releases the cache-free session this adapter created.
    ///
    /// A `URLSession` holds its delegate queue and connection pool until it is
    /// invalidated, so an app that builds a `TMDbClient` per screen (or a test
    /// suite that builds one per test) would otherwise accumulate them. Only
    /// `noCacheURLSession` is invalidated: the injected session belongs to the
    /// caller, who may still be using it — and invalidating `URLSession.shared`
    /// is not allowed.
    ///
    /// `finishTasksAndInvalidate()` lets any task already in flight complete.
    deinit {
        noCacheURLSession.finishTasksAndInvalidate()
    }

    func perform(request: HTTPRequest) async throws -> HTTPResponse {
        let urlRequest = Self.urlRequest(from: request)

        let (data, response) = try await perform(urlRequest, using: session(for: request))

        return try Self.httpResponse(from: data, response: response)
    }

    ///
    /// The session a request is sent through.
    ///
    /// - Parameter request: The request about to be performed.
    ///
    /// - Returns: The cache-free session for a user-specific request, otherwise
    ///   the shared one.
    ///
    func session(for request: HTTPRequest) -> URLSession {
        request.isUserSpecific ? noCacheURLSession : urlSession
    }

}

extension URLSessionHTTPClientAdapter {

    private static func urlRequest(from httpRequest: HTTPRequest) -> URLRequest {
        var urlRequest = URLRequest(url: httpRequest.url)
        urlRequest.httpMethod = httpRequest.method.rawValue
        urlRequest.httpBody = httpRequest.body
        for header in httpRequest.headers {
            urlRequest.addValue(header.value, forHTTPHeaderField: header.key)
        }

        if httpRequest.isUserSpecific {
            // Belt and braces with `noCacheURLSession`: this stops a *stale*
            // read even if some cache is reachable, while the cache-free
            // session stops the *write*.
            urlRequest.cachePolicy = .reloadIgnoringLocalCacheData
        }

        if httpRequest.ignoresCachedResponse {
            // Policy only, on the caching session: the stored response must not
            // answer this request, but the new one should replace it.
            urlRequest.cachePolicy = .reloadIgnoringLocalCacheData
        }

        return urlRequest
    }

    ///
    /// Converts a `URLSession` result into an ``HTTPResponse``.
    ///
    /// - Parameters:
    ///   - data: The response body.
    ///   - response: The response metadata.
    ///
    /// - Returns: The HTTP response.
    ///
    /// - Throws: `URLError(.badServerResponse)` when the response is not an
    ///   `HTTPURLResponse`. That surfaces as `TMDbAPIError.network` — a
    ///   transport failure with a cause — rather than an invented status code
    ///   that would collapse into a context-free `TMDbAPIError.unknown`.
    ///
    static func httpResponse(from data: Data, response: URLResponse) throws -> HTTPResponse {
        guard let httpURLResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        let statusCode = httpURLResponse.statusCode
        var headers = [String: String]()
        for (key, value) in httpURLResponse.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                headers[key] = value
            }
        }

        return HTTPResponse(statusCode: statusCode, data: data, headers: headers)
    }

}

extension URLSessionHTTPClientAdapter {

    #if canImport(FoundationNetworking)
        /// Starts a data task, unless it has already been cancelled.
        ///
        /// Cancelling a task straight after resuming it can crash the process
        /// in swift-corelibs-foundation, so a request that is cancelled before
        /// it starts is never resumed.
        ///
        /// `@unchecked Sendable` is safe here: `URLSessionDataTask` is itself
        /// thread-safe, and the box's mutable state is fully guarded by
        /// `lock`, so the box can be shared across the cancellation handler
        /// and the continuation closure without a data race.
        private final class DataTaskBox: @unchecked Sendable {
            private let lock = NSLock()
            private var task: URLSessionDataTask?
            private var isCancelled = false

            /// Starts the task, or cancels it unstarted when ``cancel()`` has
            /// already been called. Either way its completion handler runs.
            func start(_ task: URLSessionDataTask) {
                lock.withLock {
                    self.task = task

                    if isCancelled {
                        task.cancel()
                    } else {
                        task.resume()
                    }
                }
            }

            func cancel() {
                lock.withLock {
                    isCancelled = true
                    task?.cancel()
                }
            }
        }

        private func perform(
            _ urlRequest: URLRequest,
            using urlSession: URLSession
        ) async throws -> (Data, URLResponse) {
            let box = DataTaskBox()

            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    let dataTask = urlSession.dataTask(with: urlRequest) { data, response, error in
                        if let error {
                            continuation.resume(throwing: error)
                            return
                        }

                        guard let response else {
                            continuation.resume(
                                throwing: NSError(domain: "uk.co.adam-young.TMDb", code: -1)
                            )
                            return
                        }

                        continuation.resume(returning: (data ?? Data(), response))
                    }

                    box.start(dataTask)
                }
            } onCancel: {
                box.cancel()
            }
        }
    #else
        private func perform(
            _ urlRequest: URLRequest,
            using urlSession: URLSession
        ) async throws -> (Data, URLResponse) {
            try await urlSession.data(for: urlRequest)
        }
    #endif

}
