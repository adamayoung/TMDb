//
//  TMDbAPIClientTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

@Suite(.tags(.networking))
struct TMDbAPIClientTests {

    var apiClient: TMDbAPIClient!
    var apiKey: String!
    var baseURL: URL!
    var serialiser: TMDbJSONSerialiser!
    var httpClient: HTTPMockClient!

    init() async {
        self.apiKey = "abc123"
        self.baseURL = URL(string: "https://some.domain.com/path")
        self.serialiser = TMDbJSONSerialiser()
        let configuration = URLSessionConfiguration.default
        configuration.protocolClasses = [MockURLProtocol.self]
        self.httpClient = await HTTPMockClient()
        self.apiClient = TMDbAPIClient(
            credential: .apiKey(apiKey),
            baseURL: baseURL,
            serialiser: serialiser,
            httpClient: httpClient
        )
    }

    @Test("perform when invalid path throws error")
    @MainActor
    func performWhenInvalidPathThrowsError() async throws {
        let path = ""
        let stubRequest = APIStubRequest<String, String>(path: path)
        httpClient.result = .success(HTTPResponse())

        var error: TMDbAPIError?
        do {
            _ = try await apiClient.perform(stubRequest)
        } catch let err {
            error = err as? TMDbAPIError
        }

        #expect(error == .invalidURL(path))
    }

    @Test("perform has correct URL")
    @MainActor
    func performHasCorrectURL() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint")
        let expectedURL = try #require(URL(string: "https://some.domain.com/path/endpoint"))
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(stubRequest)

        let request = try #require(httpClient.lastRequest)

        #expect(request.url.absoluteString.starts(with: expectedURL.absoluteString))
    }

    @Test("perform builds query items sorted by name for a canonical URL")
    @MainActor
    func performBuildsQueryItemsSortedByNameForCanonicalURL() async throws {
        let stubRequest = APIStubRequest<String, String>(
            path: "/endpoint",
            queryItems: ["zebra": "1", "alpha": "2", "mango": "3"]
        )
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(stubRequest)

        let request = try #require(httpClient.lastRequest)
        let components = try #require(
            URLComponents(url: request.url, resolvingAgainstBaseURL: false)
        )
        let names = try #require(components.queryItems).map(\.name)

        #expect(names == names.sorted())
    }

    @Test("perform builds the same URL regardless of query item insertion order")
    @MainActor
    func performBuildsSameURLRegardlessOfQueryItemInsertionOrder() async throws {
        let firstRequest = APIStubRequest<String, String>(
            path: "/endpoint",
            queryItems: ["zebra": "1", "alpha": "2", "mango": "3"]
        )
        let secondRequest = APIStubRequest<String, String>(
            path: "/endpoint",
            queryItems: ["alpha": "2", "mango": "3", "zebra": "1"]
        )
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(firstRequest)
        let firstURL = try #require(httpClient.lastRequest).url

        _ = try? await apiClient.perform(secondRequest)
        let secondURL = try #require(httpClient.lastRequest).url

        #expect(firstURL.absoluteString == secondURL.absoluteString)
    }

    @Test("perform when GET method")
    @MainActor
    func performWhenGetMethod() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint", method: .get)
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(stubRequest)

        let request = try #require(httpClient.lastRequest)

        #expect(request.method == .get)
    }

    @Test("perform when POST method")
    @MainActor
    func performWhenPostMethod() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint", method: .post)
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(stubRequest)

        let request = try #require(httpClient.lastRequest)

        #expect(request.method == .post)
    }

    @Test("perform when DELETE method")
    @MainActor
    func performWhenDeleteMethod() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint", method: .delete)
        httpClient.result = .success(HTTPResponse())

        _ = try? await apiClient.perform(stubRequest)

        let request = try #require(httpClient.lastRequest)

        #expect(request.method == .delete)
    }

    @Test("perform when successful returns decoded response")
    @MainActor
    func performWhenSuccessfulReturnsDecodedResponse() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint")
        let expectedResponse = "Hello, World!"
        let responseData = try JSONEncoder().encode(expectedResponse)
        httpClient.result = .success(HTTPResponse(statusCode: 200, data: responseData))

        let response = try await apiClient.perform(stubRequest)

        #expect(response == expectedResponse)
    }

    @Test("perform when network error throws network error")
    @MainActor
    func performWhenNetworkErrorThrowsNetworkError() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint")
        let networkError = URLError(.notConnectedToInternet)
        httpClient.result = .failure(networkError)

        var thrownError: TMDbAPIError?
        do {
            _ = try await apiClient.perform(stubRequest)
        } catch let error as TMDbAPIError {
            thrownError = error
        }

        #expect(thrownError == .network(networkError))
    }

    @Test("perform when success response has no data throws decode error")
    @MainActor
    func performWhenSuccessResponseHasNoDataThrowsDecodeError() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint")
        httpClient.result = .success(HTTPResponse(statusCode: 200, data: nil))

        var thrownError: TMDbAPIError?
        do {
            _ = try await apiClient.perform(stubRequest)
        } catch let error as TMDbAPIError {
            thrownError = error
        }

        guard case .decode(let underlyingError) = thrownError else {
            Issue.record("Expected decode error but got \(String(describing: thrownError))")
            return
        }
        guard case .dataCorrupted = underlyingError as? DecodingError else {
            Issue.record("Expected DecodingError.dataCorrupted but got \(underlyingError)")
            return
        }
    }

    @Test("perform when decode fails throws decode error")
    @MainActor
    func performWhenDecodeFailsThrowsDecodeError() async throws {
        let stubRequest = APIStubRequest<String, String>(path: "/endpoint")
        let invalidData = Data("not valid json".utf8)
        httpClient.result = .success(HTTPResponse(statusCode: 200, data: invalidData))

        var thrownError: TMDbAPIError?
        do {
            _ = try await apiClient.perform(stubRequest)
        } catch let error as TMDbAPIError {
            thrownError = error
        }

        guard case .decode = thrownError else {
            Issue.record("Expected decode error but got \(String(describing: thrownError))")
            return
        }
    }

    @Test("perform when body encode fails throws encode error")
    @MainActor
    func performWhenBodyEncodeFailsThrowsEncodeError() async throws {
        let stubRequest = APIStubRequest<UnencodableValue, String>(
            path: "/endpoint",
            method: .post,
            body: UnencodableValue()
        )
        httpClient.result = .success(HTTPResponse(statusCode: 200, data: Data()))

        var thrownError: TMDbAPIError?
        do {
            _ = try await apiClient.perform(stubRequest)
        } catch let error as TMDbAPIError {
            thrownError = error
        }

        guard case .encode = thrownError else {
            Issue.record("Expected encode error but got \(String(describing: thrownError))")
            return
        }
    }

}

private struct UnencodableValue: Encodable, Equatable {

    func encode(to encoder: Encoder) throws {
        throw EncodingError.invalidValue(
            self,
            EncodingError.Context(
                codingPath: [],
                debugDescription: "Cannot encode UnencodableValue"
            )
        )
    }

}
