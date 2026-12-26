//
//  DescribedTitleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// The words around a title that say which one is meant. Whether they belong to the
/// title after all ("The New Mutants") is for the executor to find out.
///
@Suite("DescribedTitle")
struct DescribedTitleTests {

    @Test("a year in front is the release year", arguments: [
        ("the 1984 Dune", "Dune", 1984),
        ("The 1977 Suspiria", "Suspiria", 1977),
        ("the 1984 movie Dune", "Dune", 1984)
    ])
    func leadingYear(_ text: String, title: String, year: Int) {
        let described = DescribedTitle.readings(of: text).last

        #expect(described?.title == title)
        #expect(described?.years == year ... year)
    }

    @Test("original, new and remake say which release", arguments: [
        ("the original Suspiria", "Suspiria", DescribedTitle.Release.earliest),
        ("the new Nosferatu", "Nosferatu", .latest),
        ("the remake of Suspiria", "Suspiria", .latest),
        ("the remake of The Thing", "The Thing", .latest),
        ("the original series Shogun", "Shogun", .earliest),
        ("the Suspiria remake", "Suspiria", .latest),
        ("Star Trek the original series", "Star Trek", .earliest),
        ("Star Trek: The Original Series", "Star Trek", .earliest)
    ])
    func release(_ text: String, title: String, release: DescribedTitle.Release) {
        let described = DescribedTitle.readings(of: text).last

        #expect(described?.title == title)
        #expect(described?.release == release)
    }

    @Test("a year and a remake can both be given")
    func yearAndRemake() {
        let described = DescribedTitle.readings(of: "the 2018 remake of Suspiria").last

        #expect(described?.title == "Suspiria")
        #expect(described?.years == 2018 ... 2018)
        #expect(described?.release == .latest)
    }

    @Test("a network and a kind come off the front", arguments: [
        ("the Netflix show Dark", "Dark", SearchPlan.MediaType.tv),
        ("Netflix show Dark", "Dark", .tv),
        ("the HBO series Chernobyl", "Chernobyl", .tv),
        ("the Disney+ series Andor", "Andor", .tv),
        ("the Disney Plus series Andor", "Andor", .tv),
        ("the Apple TV+ show Severance", "Severance", .tv),
        ("the Apple TV show Severance", "Severance", .tv),
        ("the Amazon Prime series The Boys", "The Boys", .tv),
        ("the BBC tv series Sherlock", "Sherlock", .tv),
        ("the Hulu show The Bear", "The Bear", .tv),
        ("the Netflix original series Dark", "Dark", .tv),
        ("the Netflix movie Bird Box", "Bird Box", .movie),
        ("the show Fargo", "Fargo", .tv)
    ])
    func networkAndKind(_ text: String, title: String, mediaType: SearchPlan.MediaType) {
        let described = DescribedTitle.readings(of: text).last

        #expect(described?.title == title)
        #expect(described?.mediaType == mediaType)
        #expect(described?.release == nil)
    }

    @Test("a kind comes off the end", arguments: [
        ("the office tv show", "office", SearchPlan.MediaType.tv),
        ("Fargo the series", "Fargo", .tv),
        ("Fargo (TV series)", "Fargo", .tv),
        ("Fargo (series)", "Fargo", .tv),
        ("Fargo the TV show", "Fargo", .tv),
        ("the Chernobyl series", "Chernobyl", .tv),
        ("The Office the show", "The Office", .tv),
        ("Stranger Things, the show", "Stranger Things", .tv),
        ("the Barbie movie", "Barbie", .movie),
        ("The Barbie movie", "Barbie", .movie),
        ("The Chernobyl Series", "Chernobyl", .tv),
        ("Fargo Series", "Fargo", .tv),
        ("the original Fargo series", "Fargo", .tv),
        ("Dune (1984 film)", "Dune (1984", .movie)
    ])
    func kindAtEnd(_ text: String, title: String, mediaType: SearchPlan.MediaType) {
        let described = DescribedTitle.readings(of: text).last

        #expect(described?.title == title)
        #expect(described?.mediaType == mediaType)
    }

    @Test("a closing again says nothing about the title", arguments: [
        ("Alien again", "Alien"), ("the matrix again?", "the matrix")
    ])
    func again(_ text: String, title: String) {
        #expect(DescribedTitle.readings(of: text).last?.title == title)
    }

    @Test("a decade at the end is when the title was released", arguments: [
        ("Batman 60s", "Batman", 1960), ("Batman the 60s", "Batman", 1960), ("Heat the 1990s", "Heat", 1990)
    ])
    func closingDecade(_ text: String, title: String, decade: Int) {
        let described = DescribedTitle.readings(of: text).last

        #expect(described?.title == title)
        #expect(described?.years == decade ... decade + 9)
    }

    @Test("a decade in front is when the title was released")
    func leadingDecade() {
        let described = DescribedTitle.readings(of: "the 80s Dune").last

        #expect(described?.title == "Dune")
        #expect(described?.years == 1980 ... 1989)
    }

    @Test("a word that may be the title's own is first left in it", arguments: [
        ("New Girl tv show", ["New Girl", "Girl"]),
        ("the Netflix series New Amsterdam", ["New Amsterdam", "Amsterdam"]),
        ("The New Pope tv series", ["New Pope", "Pope"]),
        ("I Love the 80s tv show", ["I Love the 80s", "I Love"]),
        ("the 1984 movie Dune", ["Dune"]),
        ("the original Suspiria", ["Suspiria"])
    ])
    func readings(_ text: String, titles: [String]) {
        #expect(DescribedTitle.readings(of: text).map(\.title) == titles)
    }

    @Test("a title with nothing around it is not described", arguments: [
        "Jaws", "The Truman Show", "Bee Movie", "Never Say Never Again", "New Girl", "Original Sin",
        "2001: A Space Odyssey", "The Amazon", "The 80s", "The New", "the show", "the original", "again", "",
        "the 1984", "Netflix", "That '70s Show", "the remake of"
    ])
    func notDescribed(_ title: String) {
        #expect(DescribedTitle.readings(of: title).isEmpty)
    }

}
