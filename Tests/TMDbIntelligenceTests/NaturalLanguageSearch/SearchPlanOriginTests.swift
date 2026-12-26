//
//  SearchPlanOriginTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// "French films" and "British tv shows": where the titles come from.
///
@Suite("Origins")
struct SearchPlanOriginTests {

    private let planner = NaturalLanguageSearchPlanGenerator(
        classifier: RuleBasedIntentClassifier(),
        personExtractor: MockPersonNameExtractor(),
        languageDetector: MockPromptLanguageDetector()
    )

    @Test("a language in front of \"movies\" filters by it", arguments: [
        ("French films", "fr"),
        ("french movies", "fr"),
        ("Korean movies", "ko"),
        ("Japanese films", "ja"),
        ("show me Spanish films", "es"),
        ("Bollywood movies", "hi"),
        ("French-language films", "fr")
    ])
    func language(_ prompt: String, code: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .browse, originalLanguage: code))
    }

    @Test("any other nationality filters by country", arguments: [
        ("British films", "GB"),
        ("Indian movies", "IN"),
        ("american movies", "US"),
        ("Hong Kong films", "HK"),
        ("New Zealand movies", "NZ")
    ])
    func country(_ prompt: String, code: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .browse, originCountry: code))
    }

    @Test("\"best\" asks for a high rating", arguments: [
        ("Best Korean movies", SearchPlan(intent: .browse, originalLanguage: "ko", minRating: 7)),
        ("the best French films", SearchPlan(intent: .browse, originalLanguage: "fr", minRating: 7)),
        ("best Spanish language movies", SearchPlan(intent: .browse, originalLanguage: "es", minRating: 7)),
        ("best New Zealand movies", SearchPlan(intent: .browse, originCountry: "NZ", minRating: 7))
    ])
    func best(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("the rest of the prompt still counts")
    func slots() {
        #expect(planner.confidentPlan(for: "British tv shows from the 90s") == SearchPlan(
            intent: .browse, mediaType: .tv, originCountry: "GB", date: .decade(1990)
        ))
        #expect(planner.confidentPlan(for: "British television shows") == SearchPlan(
            intent: .browse, mediaType: .tv, originCountry: "GB"
        ))
        #expect(planner.confidentPlan(for: "French movies under 90 minutes") == SearchPlan(
            intent: .browse, originalLanguage: "fr", runtimeMaxMinutes: 90
        ))
    }

    @Test("name recognition does not make a person of the word")
    func recognisedName() {
        let extractor = MockPersonNameExtractor()
        extractor.result = ["French"]
        let planner = NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        )

        #expect(planner.confidentPlan(for: "French films")?.people == [])
    }

    @Test("a name or title that contains the word is left alone", arguments: [
        ("French Stewart movies", SearchPlan(intent: .byPerson, people: ["French Stewart"])),
        ("movies with Dawn French", SearchPlan(intent: .byPerson, people: ["Dawn French"])),
        ("American Movie", SearchPlan(intent: .find, title: "American Movie")),
        ("Body Language movies", SearchPlan(intent: .byPerson, people: ["Body Language"])),
        ("American Pie movies", SearchPlan(intent: .byPerson, people: ["American Pie"]))
    ])
    func namesAndTitles(_ prompt: String, plan: SearchPlan) {
        #expect(planner.confidentPlan(for: prompt) == plan)
    }

    @Test("the origin reaches the movie query, with nothing else to go on")
    func movieQuery() async throws {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]
        let executor = SearchPlanExecutor(dataSource: dataSource)

        let french = try await executor.execute(SearchPlan(intent: .browse, originalLanguage: "fr"))
        #expect(french.movies.map(\.id) == [1])
        #expect(dataSource.lastMovieFilter?.originalLanguage == "fr")

        _ = try await executor.execute(SearchPlan(intent: .browse, originCountry: "GB"))
        #expect(dataSource.lastMovieFilter?.withOriginCountry == "GB")
    }

    @Test("the origin reaches the TV query, with nothing else to go on")
    func seriesQuery() async throws {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverTVSeriesResult = [NLSFixture.tvSeries(id: 1)]
        let executor = SearchPlanExecutor(dataSource: dataSource)

        _ = try await executor.execute(SearchPlan(intent: .browse, mediaType: .tv, originalLanguage: "ko"))
        #expect(dataSource.lastTVFilter?.originalLanguage == "ko")

        _ = try await executor.execute(SearchPlan(intent: .browse, mediaType: .tv, originCountry: "GB"))
        #expect(dataSource.lastTVFilter?.withOriginCountry == "GB")
    }

    @Test("a blank origin does not reach the query")
    func blankOrigin() async throws {
        let dataSource = MockNaturalLanguageSearchDataSource()
        dataSource.discoverMoviesResult = [NLSFixture.movie(id: 1)]

        _ = try await SearchPlanExecutor(dataSource: dataSource).execute(
            SearchPlan(intent: .browse, originalLanguage: " ", originCountry: "", minRating: 7)
        )

        #expect(dataSource.lastMovieFilter?.originalLanguage == nil)
        #expect(dataSource.lastMovieFilter?.withOriginCountry == nil)
    }

}
