//
//  NaturalLanguageSearchFixtures.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
@testable import TMDb
@testable import TMDbIntelligence

enum NLSFixture {

    static func date(year: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar.date(from: DateComponents(year: year, month: 6, day: 1)) ?? Date()
    }

    static func movie(
        id: Int,
        title: String = "Movie",
        originalTitle: String? = nil,
        genreIDs: [Genre.ID] = [],
        year: Int? = nil,
        votes: Int? = nil,
        rating: Double? = nil,
        popularity: Double? = nil,
        isAdultOnly: Bool? = nil
    ) -> MovieListItem {
        MovieListItem(
            id: id, title: title, originalTitle: originalTitle ?? title, originalLanguage: "en",
            overview: "", genreIDs: genreIDs, releaseDate: year.map { date(year: $0) },
            popularity: popularity, voteAverage: rating, voteCount: votes, isAdultOnly: isAdultOnly
        )
    }

    static func tvSeries(
        id: Int,
        name: String = "Series",
        originalName: String? = nil,
        genreIDs: [Genre.ID] = [],
        year: Int? = nil,
        votes: Int? = nil,
        popularity: Double? = nil
    ) -> TVSeriesListItem {
        TVSeriesListItem(
            id: id, name: name, originalName: originalName ?? name, originalLanguage: "en",
            overview: "", genreIDs: genreIDs, firstAirDate: year.map { date(year: $0) },
            originCountries: [], popularity: popularity, voteCount: votes
        )
    }

    static func collection(id: Int, name: String, originalName: String? = nil) -> CollectionListItem {
        CollectionListItem(
            id: id, title: name, originalTitle: originalName ?? name, originalLanguage: "en", overview: ""
        )
    }

    static func person(
        id: Int,
        name: String = "Person",
        knownFor department: String? = nil,
        popularity: Double? = nil
    ) -> PersonListItem {
        PersonListItem(
            id: id, name: name, originalName: name, knownForDepartment: department, gender: .unknown,
            popularity: popularity
        )
    }

    static func company(id: Int, name: String) -> ProductionCompany {
        ProductionCompany(id: id, name: name, originCountry: "US")
    }

    static func genre(id: Int, name: String) -> Genre {
        Genre(id: id, name: name)
    }

    static func castMember(id: Int, name: String, order: Int = 0) -> CastMember {
        CastMember(id: id, creditID: "c\(id)", name: name, character: "Character", order: order)
    }

    static func crewCredit(movie id: Int, job: String, department: String) -> MovieCrewCredit {
        MovieCrewCredit(
            id: id, title: "Movie", originalTitle: "Movie", originalLanguage: "en", overview: "", genreIDs: [],
            job: job, department: department, creditID: "\(id)-\(job)"
        )
    }

    static func creator(id: Int, name: String) -> Creator {
        Creator(id: id, creditID: "r\(id)", name: name, originalName: name)
    }

    static func crewMember(id: Int, name: String, job: String) -> CrewMember {
        CrewMember(id: id, creditID: "w\(id)", name: name, job: job, department: job)
    }

}
