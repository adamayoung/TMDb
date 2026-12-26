//
//  RuntimeRatingBoundsTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

@Suite("RuntimeRatingParser minimums")
struct RuntimeRatingBoundsTests {

    private func runtime(_ prompt: String) -> RuntimeRatingParser.RuntimeBounds {
        RuntimeRatingParser.runtime(SearchPlanLexicon.normalize(prompt))
    }

    private func minRating(_ prompt: String) -> Double? {
        RuntimeRatingParser.minRating(SearchPlanLexicon.normalize(prompt))
    }

    @Test("a runtime a film must be longer than leaves out that runtime itself", arguments: [
        "movies over 2 hours", "movies longer than 2 hours", "movies more than 2 hours long",
        "movies above 2 hours"
    ])
    func exclusiveFloor(_ prompt: String) {
        #expect(runtime(prompt) == .init(min: 121, max: nil))
    }

    @Test("a runtime a film must at least have includes that runtime", arguments: [
        "movies at least 2 hours long", "movies no less than 2 hours", "movies no shorter than 2 hours",
        "movies not under 2 hours", "movies with a minimum of 2 hours", "movies minimum 2 hours",
        "movies 2 hours or more", "movies 2 hours or longer", "movies 2 hours long or more", "movies 2 hours minimum"
    ])
    func inclusiveFloor(_ prompt: String) {
        #expect(runtime(prompt) == .init(min: 120, max: nil))
    }

    @Test("a minimum is read in every form a maximum is", arguments: [
        ("movies at least 2 hrs", 120),
        ("movies at least 2h", 120),
        ("movies at least 90 minutes", 90),
        ("movies at least 90min", 90),
        ("movies at least an hour", 60),
        ("movies at least an hour and a half", 90),
        ("movies at least two and a half hours", 150),
        ("movies at least 2 hours 30 minutes", 150),
        ("movies at least 1 hour and 45 minutes", 105),
        ("movies at least 1.5 hours", 90),
        ("movies two and a half hours or longer", 150)
    ])
    func floorDurations(_ prompt: String, minutes: Int) {
        #expect(runtime(prompt) == .init(min: minutes, max: nil))
    }

    @Test("a comparison with a no in front of it is the opposite one", arguments: [
        "movies no longer than 2 hours", "movies no more than 2 hours", "movies not over 2 hours",
        "movies not longer than 2 hours", "movies not more than 2 hours", "movies that aren't over 2 hours",
        "movies that aren’t longer than 2 hours", "nothing over 2 hours", "movies never longer than 2 hours",
        "movies not much longer than 2 hours"
    ])
    func negatedFloor(_ prompt: String) {
        #expect(runtime(prompt) == .init(min: nil, max: 120))
    }

    @Test("a minimum and a maximum can be given together", arguments: [
        ("movies between 90 minutes and 2 hours", 90, 120),
        ("movies between 90 and 120 minutes", 90, 120),
        ("movies between 2 and 3 hours", 120, 180),
        ("movies between two and three hours long", 120, 180),
        ("movies between 2 and 2 and a half hours", 120, 150),
        ("movies between an hour and a half and 2 hours", 90, 120),
        ("movies between 1 hour and 30 minutes and 2 hours", 90, 120),
        ("movies between 90 minutes and 2 hours and 30 minutes", 90, 150),
        ("movies between 2 hours and 90 minutes", 90, 120),
        ("movies at least 90 minutes but no more than 2 hours", 90, 120),
        ("movies over 90 minutes and under 2 hours", 91, 120),
        ("movies under 2 hours but at least 90 minutes", 90, 120)
    ])
    func range(_ prompt: String, min: Int, max: Int) {
        #expect(runtime(prompt) == .init(min: min, max: max))
    }

    @Test("words that compare something else are not a runtime", arguments: [
        "movies over the last 5 years", "movies between 1990 and 2000", "movies rated over 8",
        "movies with at least 8 stars", "movies with more than 2 sequels", "horror movies", "127 Hours",
        "movies between 90 minutes", "movies over 0 minutes"
    ])
    func notARuntime(_ prompt: String) {
        #expect(runtime(prompt) == .init(min: nil, max: nil))
    }

    @Test("a rating given as a number is the minimum", arguments: [
        ("movies rated over 8", 8),
        ("movies rated above 7.5", 7.5),
        ("movies rated 7 or higher", 7),
        ("movies rated 7 or above", 7),
        ("movies rated 8", 8),
        ("movies rated 8+", 8),
        ("movies rated 8/10 or higher", 8),
        ("movies rated 8 out of 10", 8),
        ("movies rated over 8 stars", 8),
        ("movies rated over 8 2010", 8),
        ("movies rated 4 out of 5", 8),
        ("movies rated 4/5 or higher", 8),
        ("movies rated over 3.5 out of 5", 7),
        ("movies rated at least 7", 7),
        ("movies rated higher than 7", 7),
        ("movies rated no lower than 7", 7),
        ("movies rated over eight", 8),
        ("movies rating above 7.5", 7.5),
        ("movies with a rating above 7.5", 7.5),
        ("movies with a rating of 8 or higher", 8),
        ("movies with a rating of at least 8", 8),
        ("movies with ratings over 8", 8),
        ("movies with a score of at least 8", 8),
        ("top rated movies with a rating over 8.5", 8.5),
        ("highly rated movies rated over 6", 6)
    ])
    func ratingFloor(_ prompt: String, rating: Double) {
        #expect(minRating(prompt) == rating)
    }

    @Test("a number that is not a minimum rating is left alone", arguments: [
        "movies rated under 5", "movies rated 5 or lower", "movies rated 5 or less", "movies rated below 5",
        "movies rated 18", "movies rated PG-13", "movies rated R", "movies rated over 80",
        "movies rated 4 out of 5 or lower", "movies rated 7 out of 5", "movies rated 5 stars",
        "movies rated 4 stars or more", "movies rated 3 out of 4",
        "movies over 2 hours", "The Score over 2 hours", "movies like The Score 2", "movies with a rating"
    ])
    func notARating(_ prompt: String) {
        #expect(minRating(prompt) == nil)
    }

    @Test("a count after highly rated is not a rating", arguments: [
        "top rated 10 movies", "highly rated 8 part series"
    ])
    func countAfterRatingWord(_ prompt: String) {
        #expect(minRating(prompt) == 7)
    }

}
