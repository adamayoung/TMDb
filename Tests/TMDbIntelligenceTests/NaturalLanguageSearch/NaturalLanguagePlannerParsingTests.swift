//
//  NaturalLanguagePlannerParsingTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts the planner used to misread: titles that look like filters or people,
/// and punctuation that keyboards add for the user.
///
@Suite("NaturalLanguageSearchPlanGenerator parsing")
struct NaturalLanguagePlannerParsingTests {

    private let people = MockPersonNameExtractor()

    private func plan(_ prompt: String) -> SearchPlan? {
        NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: people,
            languageDetector: MockPromptLanguageDetector()
        ).confidentPlan(for: prompt)
    }

    // MARK: - Punctuation

    @Test("trailing punctuation does not change a by-person prompt", arguments: [
        "Tom Hanks movies?", "Tom Hanks movies!", "Tom Hanks movies.", "“Tom Hanks movies”"
    ])
    func trailingPunctuationKeepsByPerson(_ prompt: String) {
        people.result = ["Tom Hanks"]
        #expect(plan(prompt)?.intent == .byPerson)
    }

    @Test("a name is recovered structurally despite a trailing question mark")
    func structuralNameWithQuestionMark() {
        #expect(plan("Tom Hanks movies?")?.people == ["Tom Hanks"])
        #expect(plan("movies with denzel?")?.people == ["denzel"])
    }

    @Test("a date before a question mark is still a date")
    func dateBeforeQuestionMark() {
        #expect(plan("Tom Hanks movies from the '90s?")?.date == .decade(1990))
    }

    @Test("a bare title keeps its own punctuation", arguments: ["Mamma Mia!", "What's Up, Doc?"])
    func bareTitleKeepsPunctuation(_ prompt: String) {
        #expect(plan(prompt)?.intent == .find)
        #expect(plan(prompt)?.title == prompt)
    }

    @Test("a title ending in an exclamation mark keeps it")
    func titleKeepsExclamationMark() {
        #expect(plan("cast of Mamma Mia!")?.title == "Mamma Mia!")
        #expect(plan("who's in What's Up, Doc?")?.title == "What's Up, Doc")
    }

    @Test("a curly apostrophe matches the same lead as a straight one")
    func curlyApostropheLead() {
        #expect(plan("Who’s in Dune")?.intent == .castOf)
        #expect(plan("Who’s in Dune")?.title == "Dune")
    }

    @Test("a curly apostrophe inside the title is left alone")
    func curlyApostropheInTitle() {
        #expect(plan("Who’s in Schindler’s List?")?.title == "Schindler’s List")
    }

    // MARK: - Titles containing filter words

    @Test("a filter word inside a title does not cut it", arguments: [
        ("cast of Once Upon a Time in Hollywood", "Once Upon a Time in Hollywood"),
        ("movies like The Man from Earth", "The Man from Earth"),
        ("cast of Lost in Translation", "Lost in Translation"),
        ("cast of Blast from the Past", "Blast from the Past"),
        ("movies like Girl Under the Influence", "Girl Under the Influence"),
        ("who directed 2001: A Space Odyssey", "2001: A Space Odyssey"),
        ("cast of That '70s Show", "That '70s Show"),
        ("cast of The 80s", "The 80s"),
        ("movies like 1917", "1917")
    ])
    func filterWordInsideTitle(_ prompt: String, title: String) {
        #expect(plan(prompt)?.title == title)
    }

    @Test("an acronym title is not cut at the word before it")
    func acronymTitle() {
        #expect(plan("who directed The Man from U.N.C.L.E.")?.title == "The Man from U.N.C.L.E")
    }

    @Test("a year that ends a title stays in it and is not a date filter", arguments: [
        ("movies like Blade Runner 2049", "Blade Runner 2049"),
        ("movies like Wonder Woman 1984", "Wonder Woman 1984"),
        ("movies like 1917", "1917")
    ])
    func trailingYearIsTitle(_ prompt: String, title: String) {
        #expect(plan(prompt)?.title == title)
        #expect(plan(prompt)?.date == nil)
    }

    @Test("a real trailing filter is still cut from the title", arguments: [
        "movies like Heat from the 90s", "movies like Heat from the early 1990s", "movies like Heat 90s",
        "movies like Heat from 1995", "movies like Heat released in 1995", "movies like Heat released since 2010",
        "movies like Heat between 1990 and 2000", "movies like Heat from the last 5 years",
        "movies like Heat released this year", "movies like Heat from the eighties",
        "movies like Heat under 2 hours", "movies like Heat under an hour", "movies like Heat over 90 minutes",
        "movies like Heat less than two hours", "movies like Heat rated R", "movies like Heat rated above 7",
        "movies like Heat from the 90s?"
    ])
    func trailingFilterIsCut(_ prompt: String) {
        #expect(plan(prompt)?.title == "Heat")
    }

    @Test("a date outside the title still filters similar titles")
    func dateOutsideTitle() {
        #expect(plan("movies like Heat from the 90s")?.date == .decade(1990))
        #expect(plan("recent movies like Blade Runner 2049")?.date == .recent)
        #expect(plan("90s movies like Heat")?.date == .decade(1990))
    }

    @Test("a media word inside the title does not pick the media type")
    func mediaWordInsideTitle() {
        #expect(plan("cast of The Truman Show")?.mediaType == nil)
        #expect(plan("cast of the show The Crown")?.mediaType == .tv)
        #expect(plan("shows like Severance")?.mediaType == .tv)
    }

    @Test("a filter word still ends a person's name")
    func filterWordEndsName() {
        #expect(plan("movies with denzel in French")?.people == ["denzel"])
        #expect(plan("movies with denzel 1995")?.people == ["denzel"])
    }

    // MARK: - Titles ending in "Movie"

    @Test("a title ending in Movie is a title search", arguments: [
        "Bee Movie", "The LEGO Movie", "A Minecraft Movie", "The Angry Birds Movie", "Bee Movie?",
        // The capital decides, so this reads as a title too; "Zendaya movie" does not.
        "Zendaya Movie"
    ])
    func movieTitleIsFind(_ prompt: String) {
        #expect(plan(prompt)?.intent == .find)
        #expect(plan(prompt)?.title == prompt)
    }

    @Test("a phrase containing an article is never taken as a name", arguments: [
        "The Rock movies", "The lego movie", "What are the best Tom Hanks movies"
    ])
    func articleIsNotAName(_ prompt: String) {
        #expect(plan(prompt) == nil)
    }

    @Test("an article does not stop a recognised name")
    func recognisedNameWithArticle() {
        people.result = ["Tom Hanks"]
        #expect(plan("the best Tom Hanks movies")?.people == ["Tom Hanks"])
        #expect(plan("the latest Tom Hanks movie")?.people == ["Tom Hanks"])
    }

    @Test("a name before a media word is still a person", arguments: [
        ("Tom Hanks movies", "Tom Hanks"), ("Tom Hanks movie", "Tom Hanks"),
        ("Zendaya movies", "Zendaya"), ("Zendaya movie", "Zendaya")
    ])
    func nameBeforeMediaWord(_ prompt: String, name: String) {
        #expect(plan(prompt)?.intent == .byPerson)
        #expect(plan(prompt)?.people == [name])
    }

    // MARK: - Questions about a title ending in "Movie"

    @Test("a question about a title ending in Movie keeps the whole title", arguments: [
        ("cast of Bee Movie", SearchPlan.Intent.castOf, "Bee Movie"),
        ("cast of The LEGO Movie", .castOf, "The LEGO Movie"),
        ("cast of Scary Movie", .castOf, "Scary Movie"),
        ("cast of Not Another Teen Movie", .castOf, "Not Another Teen Movie"),
        ("cast of Bee Movie?", .castOf, "Bee Movie"),
        ("cast of Bee Movie 2007", .castOf, "Bee Movie 2007"),
        ("cast of Bee Movie from 2007", .castOf, "Bee Movie"),
        ("who directed Bee Movie", .crewRole, "Bee Movie"),
        ("movies like Bee Movie", .similar, "Bee Movie")
    ])
    func questionAboutMovieTitle(_ prompt: String, intent: SearchPlan.Intent, title: String) {
        #expect(plan(prompt)?.intent == intent)
        #expect(plan(prompt)?.title == title)
    }

    @Test("a title question that also names a person's movies is still mixed", arguments: [
        "cast of Tom Hanks movies", "cast of Tom Hanks Movies", "cast of the latest Tom Hanks movie",
        "cast of zendaya movie", "movies with the cast of Bee Movie", "movies by the director of The LEGO Movie",
        "cast of the movie", "cast of the movie from 1995", "cast of the Movie", "cast of The Film from 1995",
        "cast of movies", "who directed movies from the 90s", "stars of films"
    ])
    func mixedTitleAndPersonAbstains(_ prompt: String) {
        #expect(plan(prompt) == nil)
    }

    @Test("a lower-case movie title after who's in is still a title")
    func lowerCaseMovieTitle() {
        #expect(plan("who's in the lego movie")?.title == "the lego movie")
    }

    // MARK: - "the movie" in front of a title

    @Test("the movie or the film in front of a title picks movies", arguments: [
        ("cast of the movie Jaws", "Jaws"),
        ("cast of the film Jaws", "Jaws"),
        ("cast of The movie Jaws", "Jaws"),
        ("who directed the movie Jaws", "Jaws"),
        ("movies like the movie Heat", "Heat"),
        ("cast of the movie Bee Movie", "Bee Movie"),
        ("cast of the movie 1917", "1917"),
        ("cast of the movie In Bruges", "In Bruges"),
        ("cast of the movie Before Sunrise from 1995", "Before Sunrise")
    ])
    func movieFillerPicksMovies(_ prompt: String, title: String) {
        #expect(plan(prompt)?.title == title)
        #expect(plan(prompt)?.mediaType == .movie)
    }

    @Test("a title that starts with the words Movie or Film keeps them", arguments: [
        ("cast of The Movie Emperor", "The Movie Emperor"),
        ("cast of Movie 43", "Movie 43"),
        ("cast of Film Stars Don't Die in Liverpool", "Film Stars Don't Die in Liverpool")
    ])
    func titleStartingWithMovie(_ prompt: String, title: String) {
        #expect(plan(prompt)?.title == title)
        #expect(plan(prompt)?.mediaType == nil)
    }

    @Test("a lead that names no kind does not restrict the title to one")
    func leadWithoutKind() {
        #expect(plan("cast of Breaking Bad")?.title == "Breaking Bad")
        #expect(plan("cast of Breaking Bad")?.mediaType == nil)
    }

    // MARK: - Crew

    @Test("a by lead asks for titles the person made", arguments: [
        "movies by Steven Spielberg", "films by Steven Spielberg",
        "movie by Steven Spielberg", "film by Steven Spielberg"
    ])
    func byLeadIsCrew(_ prompt: String) {
        #expect(plan(prompt)?.crewRole == "Director")
        #expect(plan(prompt)?.isCrewRoleImplied == true)
    }

    @Test("a lead that names a job is not read as implying it", arguments: [
        "movies directed by Stephen King", "movies written by Stephen King", "Stephen King movies"
    ])
    func namedJobIsNotImplied(_ prompt: String) throws {
        #expect(try #require(plan(prompt)).isCrewRoleImplied == false)
    }

    @Test("a more specific crew lead wins over by, and cast leads set no role")
    func otherLeads() {
        #expect(plan("movies written by Nora Ephron")?.crewRole == "Writer")
        #expect(plan("movies with Tom Hanks")?.crewRole == nil)
        #expect(plan("Tom Hanks movies")?.crewRole == nil)
    }

    // MARK: - Dated lists

    @Test("a popular or top-rated list with a date becomes a filtered browse", arguments: [
        ("popular movies from the 90s", SearchPlan.RelativeDate.decade(1990)),
        ("popular movies this year", .thisYear),
        ("popular recent movies", .recent),
        ("trending movies from the 90s", .decade(1990)),
        ("upcoming movies 2027", .exactYear(2027)),
        ("top rated movies from 2019", .exactYear(2019))
    ])
    func datedListIsBrowse(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(plan(prompt)?.intent == .browse)
        #expect(plan(prompt)?.date == date)
        #expect(plan(prompt)?.list == nil)
    }

    @Test("a filtered browse keeps the rating, runtime and media type")
    func browseKeepsOtherSlots() {
        #expect(plan("top rated movies from 2019")?.minRating == 7.0)
        #expect(plan("popular movies from the 90s")?.minRating == nil)
        #expect(plan("popular movies under 90 minutes")?.runtimeMaxMinutes == 90)
        #expect(plan("popular movies under an hour")?.runtimeMaxMinutes == 60)
        #expect(plan("popular shows from the 90s")?.mediaType == .tv)
    }

    @Test("a filter the planner cannot express is deferred, not dropped", arguments: [
        "popular classic movies", "popular actors from the 90s", "popular actors from last year",
        "popular movies over two hours"
    ])
    func inexpressibleFilterAbstains(_ prompt: String) {
        #expect(plan(prompt) == nil)
    }

    @Test("lists that are already about now stay lists", arguments: [
        "new releases", "new releases this year", "upcoming movies this year", "trending movies this year"
    ])
    func currentListsStayLists(_ prompt: String) {
        #expect(plan(prompt)?.intent == .list)
    }

}

@Suite("PromptGrounder punctuation")
struct PromptGrounderPunctuationTests {

    @Test("keeps a name that is followed by punctuation in the prompt")
    func nameBeforeQuestionMark() {
        let raw = SearchPlan(intent: .mood, people: ["Florence Pugh"], moodTerm: "scary")
        let grounded = PromptGrounder.ground(raw, prompt: "something scary with Florence Pugh?")
        #expect(grounded.people == ["Florence Pugh"])
    }

    @Test("keeps a title whichever side carries its punctuation", arguments: [
        ("Mamma Mia!", "something like mamma mia"),
        ("Mamma Mia", "something like Mamma Mia!"),
        ("What's Up, Doc?", "films similar to what’s up doc"),
        ("The Man from U.N.C.L.E.", "who is in The Man from U.N.C.L.E?")
    ])
    func titlePunctuation(_ title: String, prompt: String) {
        let grounded = PromptGrounder.ground(SearchPlan(intent: .similar, title: title), prompt: prompt)
        #expect(grounded.title == title)
    }

    @Test("still drops a value that is only part of another word")
    func partialWordIsDropped() {
        let grounded = PromptGrounder.ground(SearchPlan(intent: .find, title: "Us"), prompt: "good music?")
        #expect(grounded.title == nil)
    }

}
