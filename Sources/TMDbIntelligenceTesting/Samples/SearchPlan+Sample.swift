//
//  SearchPlan+Sample.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb
import TMDbIntelligence

public extension SearchPlan {

    /// A sample `SearchPlan` for use in tests and previews.
    static var sample: SearchPlan {
        SearchPlan(
            intent: .find,
            isInScope: true,
            mediaType: .movie,
            title: "Star Wars",
            people: [],
            crewRole: nil,
            crew: [],
            genres: [],
            excludeTitles: [],
            companies: [],
            originalLanguage: nil,
            originCountry: nil,
            moodTerm: nil,
            date: nil,
            runtimeMinMinutes: nil,
            runtimeMaxMinutes: nil,
            minRating: nil,
            list: nil
        )
    }

}
