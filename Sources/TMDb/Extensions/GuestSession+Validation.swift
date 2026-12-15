//
//  GuestSession+Validation.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation

extension GuestSession {

    ///
    /// Validates that the guest session's identifier is not empty.
    ///
    /// A ``GuestSession`` is a public value type a caller can construct, so its
    /// identifier is guarded before it is sent as `guest_session_id`: an empty
    /// value would otherwise reach TMDb as an unauthenticated rating write.
    ///
    /// - Throws: ``TMDbError/badRequest(_:)`` if the identifier is empty or
    ///   contains only whitespace.
    ///
    func validate() throws(TMDbError) {
        try guestSessionID.validateNotEmpty(message: "Guest session ID must not be empty")
    }

}
