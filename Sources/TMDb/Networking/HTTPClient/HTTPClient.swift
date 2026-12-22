//
//  HTTPClient.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

///
/// An interface for performing network tasks.
///
public protocol HTTPClient: Sendable {

    ///
    /// Performs an HTTP request.
    ///
    /// Custom clients translate `request.method` using its `rawValue`, which
    /// is the supported translation pattern. New methods may be added in
    /// minor releases, so do not switch over it exhaustively.
    ///
    /// - Parameter request: The HTTP request.
    ///
    /// - Throws: `Error`.
    ///
    /// - Returns: An HTTP response object.
    ///
    func perform(request: HTTPRequest) async throws -> HTTPResponse

}
