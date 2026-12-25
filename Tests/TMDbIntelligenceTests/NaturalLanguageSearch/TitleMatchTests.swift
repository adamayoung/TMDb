//
//  TitleMatchTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDbIntelligence

@Suite("TitleMatch")
struct TitleMatchTests {

    @Test("the same title is exact whatever its case, punctuation, accents or spacing", arguments: [
        ("Jaws", "jaws"),
        ("E.T.", "E.T"),
        ("E.T.", "ET"),
        ("Once Upon a Time in... Hollywood", "Once Upon a Time in Hollywood"),
        ("Mamma Mia!", "mamma mia"),
        ("What's Up, Doc?", "What’s Up, Doc"),
        ("The Man from U.N.C.L.E.", "The Man from U.N.C.L.E"),
        ("Léon: The Professional", "Leon the Professional"),
        ("Shōgun", "Shogun"),
        ("WALL·E", "Wall-E"),
        ("Alien³", "Alien 3"),
        ("Spider-Man", "Spiderman"),
        ("M*A*S*H", "MASH"),
        ("Law & Order", "Law and Order"),
        ("Fast and Furious", "Fast & Furious"),
        ("千と千尋の神隠し", "千と千尋の神隠し")
    ])
    func exact(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .exact)
    }

    @Test("a number is the same in digits and Roman numerals", arguments: [
        ("Rocky II", "Rocky 2"),
        ("Die Hard 2", "Die Hard II"),
        ("Rocky V", "Rocky 5"),
        ("Fast X", "Fast 10"),
        ("Apollo 13", "Apollo XIII"),
        ("WrestleMania XXXIX", "WrestleMania 39"),
        ("Friday the 13th Part III", "Friday the 13th Part 3"),
        ("Alien³", "Alien III"),
        ("Rocky Ⅱ", "Rocky 2"),
        ("Rocky II", "Rocky2")
    ])
    func exactNumeral(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .exact)
    }

    @Test("a title with a number in it can also differ by articles or be longer", arguments: [
        ("The Exorcist III", "Exorcist 3", TitleMatch.exactIgnoringArticles),
        ("Star Trek V: The Final Frontier", "Star Trek 5", .startsWith),
        ("Home Alone 2: Lost in New York", "Home Alone II", .startsWith)
    ])
    func numeralInLooserMatch(_ title: String, query: String, match: TitleMatch) {
        #expect(TitleMatch(title: title, query: query) == match)
    }

    @Test("letters that are not a number match only as written", arguments: [
        ("X", "10"),
        ("The X", "10"),
        ("V", "5"),
        ("V for Vendetta", "5 for Vendetta"),
        ("I, Robot", "1 Robot"),
        ("Rocky III", "Rocky 2"),
        ("Rocky IIII", "Rocky 4"),
        ("The Mix", "The 1009"),
        ("Rocky XL", "Rocky 40")
    ])
    func notNumeral(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .other)
    }

    @Test("a title whose letters look like a number still matches as written", arguments: [
        ("I, Robot", "I Robot"),
        ("X-Men", "X Men"),
        ("V for Vendetta", "V for Vendetta"),
        ("Malcolm X", "Malcolm X"),
        ("SpaceX", "Space X"),
        ("A.I.", "A I")
    ])
    func exactLettersLikeNumeral(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .exact)
    }

    @Test("a title that differs only by articles is exact ignoring articles", arguments: [
        ("The Godfather", "Godfather"),
        ("Avengers", "The Avengers"),
        ("The Fast and the Furious", "Fast and Furious"),
        ("The Good, the Bad and the Ugly", "Good the Bad and the Ugly"),
        ("A Star Is Born", "Star Is Born")
    ])
    func exactIgnoringArticles(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .exactIgnoringArticles)
    }

    @Test("a title that begins with the typed words starts with them", arguments: [
        ("E.T. the Extra-Terrestrial", "E.T"),
        ("E.T. the Extra-Terrestrial", "ET"),
        ("Birdman or (The Unexpected Virtue of Ignorance)", "Birdman"),
        ("Léon: The Professional", "Leon"),
        ("The Lord of the Rings: The Fellowship of the Ring", "Lord of the Rings"),
        ("Mamma Mia! Here We Go Again", "Mamma Mia!"),
        ("The E.T. Journals", "E.T"),
        ("A.I. Artificial Intelligence", "AI"),
        ("A.I. Artificial Intelligence", "A.I."),
        ("S.W.A.T.: Under Siege", "SWAT"),
        ("The The", "The")
    ])
    func startsWith(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .startsWith)
    }

    @Test("anything else is other", arguments: [
        ("Aliens", "Alien"),
        ("Cruel Jaws", "Jaws"),
        ("Our School's E.T.", "E.T"),
        ("Game of Thrones", "E.T"),
        ("Jaws", "Jaws 2"),
        ("I, Robot", "A.I."),
        ("Spider-Man: Homecoming", "Spider"),
        ("!!!", "?"),
        ("", "Jaws"),
        ("Jaws", "")
    ])
    func other(_ title: String, query: String) {
        #expect(TitleMatch(title: title, query: query) == .other)
    }

}
