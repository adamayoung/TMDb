//
//  MediaListSummary+Mocks.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

package extension MediaListSummary {

    static func mock(
        id: Int = 1,
        name: String = "Test List",
        description: String? = "Test Description",
        itemCount: Int = 10,
        favoriteCount: Int = 5,
        languageCode: String? = "en",
        countryCode: String? = "US",
        listType: String? = "movie",
        posterPath: URL? = URL(string: "/poster.jpg")
    ) -> MediaListSummary {
        MediaListSummary(
            id: id,
            name: name,
            description: description,
            itemCount: itemCount,
            favoriteCount: favoriteCount,
            languageCode: languageCode,
            countryCode: countryCode,
            listType: listType,
            posterPath: posterPath
        )
    }

}

package extension [MediaListSummary] {

    static var mocks: [MediaListSummary] {
        [
            .mock(id: 1, name: "List 1"),
            .mock(id: 2, name: "List 2"),
            .mock(id: 3, name: "List 3")
        ]
    }

}
