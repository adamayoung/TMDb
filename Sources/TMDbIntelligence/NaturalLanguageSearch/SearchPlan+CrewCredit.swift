//
//  SearchPlan+CrewCredit.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

public extension SearchPlan {

    ///
    /// Somebody a prompt names for the job they did, such as Steven Spielberg in
    /// "movies with Tom Hanks directed by Steven Spielberg".
    ///
    struct CrewCredit: Sendable, Equatable, Hashable {

        ///
        /// The person's name, resolved to an identifier during execution.
        ///
        public let name: String

        ///
        /// The job they did, for example `"Director"`.
        ///
        public let role: String

        /// Whether `role` is only what "movies by X" suggests, as with
        /// `isCrewRoleImplied`.
        var isRoleImplied = false

        ///
        /// Creates a crew credit.
        ///
        /// - Parameters:
        ///   - name: The person's name.
        ///   - role: The job they did, for example `"Director"`.
        ///
        public init(name: String, role: String) {
            self.name = name
            self.role = role
        }

    }

}
