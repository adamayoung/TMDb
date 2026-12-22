//
//  SearchPlanExecutor+CrewRoles.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

extension SearchPlanExecutor {

    /// Whether a TMDb crew `job` satisfies a requested role. TMDb records writing
    /// credits under several jobs ("Screenplay", "Story", …) and music under
    /// "Music"/"Composer", so a single role maps to a set of jobs. The language
    /// model names roles in everyday terms ("Composer", "Screenwriter") that
    /// differ from TMDb's job titles, so those are aliased too.
    static func jobMatches(_ job: String, role: String) -> Bool {
        let job = job.lowercased()
        let role = role.lowercased()
        if job == role {
            return true
        }
        switch role {
        case "writer":
            return ["screenplay", "story", "author", "novel", "screenstory", "writer"].contains(job)
        case "screenwriter":
            return ["screenplay", "screenstory", "writer"].contains(job)
        case "original music composer", "composer":
            return ["music", "composer", "original music composer", "songs"].contains(job)
        case "cinematographer":
            return ["director of photography", "cinematography"].contains(job)
        default:
            return false
        }
    }

}
