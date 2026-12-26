//
//  NumberedTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDbIntelligence

@Suite("NumberedTitle")
struct NumberedTitleTests {

    @Test("a title that does not end in a sequel's number is not a numbered title", arguments: [
        "Thor", "Thor 1", "Thor One", "Thor I", "3", "The 3", "Three", "3 Avengers", "Dune 1984", "Studio 100", ""
    ])
    func notNumberedTitle(_ title: String) {
        #expect(NumberedTitle(title) == nil)
    }

    @Test("a title that begins with the series' title is of the same series", arguments: [
        ("Thor 3", "Thor: Ragnarok"),
        ("Thor III", "Thor: Ragnarok"),
        ("Thor Three", "Thor: Ragnarok"),
        ("The Avengers 3", "Avengers: Infinity War"),
        ("Shrek 3", "Shrek the Third"),
        ("Shrek 3", "Shrek 3-D"),
        ("Shrek 3", "Shrek 3"),
        ("Spider-Man 4", "Spider-Man: Brand New Day"),
        ("Spiderman 4", "Spider-Man: Brand New Day"),
        ("Wonder Woman 2", "Wonder Woman 1984"),
        ("Mission Impossible 7", "Mission: Impossible - Dead Reckoning Part One")
    ])
    func sameSeries(_ typed: String, title: String) throws {
        let numberedTitle = try #require(NumberedTitle(typed))

        #expect(numberedTitle.relation(to: title) == .sameSeries)
    }

    @Test("the series' title alone or with another number is a different film", arguments: [
        ("Thor 3", "Thor"),
        ("Avengers 3", "The Avengers"),
        ("Shrek 3", "Shrek 2"),
        ("Rocky 3", "Rocky II"),
        ("Toy Story 4", "Toy Story Two"),
        ("Home Alone 3", "Home Alone 2: Lost in New York")
    ])
    func differentFilm(_ typed: String, title: String) throws {
        let numberedTitle = try #require(NumberedTitle(typed))

        #expect(numberedTitle.relation(to: title) == .differentFilm)
    }

    @Test("any other title is unrelated", arguments: [
        ("X-Men 2", "X2"),
        ("Predator 3", "Predators"),
        ("Shrek 3", "Puss in Boots: The Three Diablos"),
        ("Avengers 3", "3 Avengers"),
        ("Thor 3", "")
    ])
    func unrelated(_ typed: String, title: String) throws {
        let numberedTitle = try #require(NumberedTitle(typed))

        #expect(numberedTitle.relation(to: title) == .unrelated)
    }

}
