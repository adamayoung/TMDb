//
//  SearchPlanCreditedPeopleTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb
@testable import TMDbIntelligence

///
/// Prompts that name people with different jobs. "movies with Tom Hanks directed by
/// Steven Spielberg" was read as one name (issue #634).
///
@Suite("By-person plans with a job for each person")
struct SearchPlanCreditedPeopleTests {

    private let extractor = MockPersonNameExtractor()

    private var planner: NaturalLanguageSearchPlanGenerator {
        NaturalLanguageSearchPlanGenerator(
            classifier: RuleBasedIntentClassifier(),
            personExtractor: extractor,
            languageDetector: MockPromptLanguageDetector()
        )
    }

    private static let composer = "Original Music Composer"

    @Test("each person gets the job the prompt gives them", arguments: [
        ("movies with Tom Hanks directed by Steven Spielberg", "Director"),
        ("movies starring Tom Hanks directed by Steven Spielberg", "Director"),
        ("films featuring Tom Hanks, directed by Steven Spielberg", "Director"),
        ("movies with Tom Hanks and directed by Steven Spielberg", "Director"),
        ("movies with Tom Hanks that were directed by Steven Spielberg", "Director"),
        ("movies with Tom Hanks written and directed by Steven Spielberg", "Director"),
        ("Movies With Tom Hanks Directed By Steven Spielberg?", "Director"),
        ("movies with Tom Hanks directed and written by Steven Spielberg", "Director"),
        ("movies with Tom Hanks written by Steven Spielberg", "Writer"),
        ("movies with Tom Hanks music by Steven Spielberg", composer),
        ("movies starring Tom Hanks with music by Steven Spielberg", composer),
        ("movies with Tom Hanks and music by Steven Spielberg", composer),
        ("movies with Tom Hanks scored by Steven Spielberg", composer),
        ("movies directed by Steven Spielberg with Tom Hanks", "Director"),
        ("movies directed by Steven Spielberg and starring Tom Hanks", "Director"),
        ("movies written by Steven Spielberg starring Tom Hanks", "Writer"),
        ("movies with music by Steven Spielberg starring Tom Hanks", composer),
        ("directed by Steven Spielberg starring Tom Hanks", "Director"),
        ("starring Tom Hanks, directed by Steven Spielberg", "Director"),
        ("Tom Hanks movies directed by Steven Spielberg", "Director"),
        ("Tom Hanks films written by Steven Spielberg", "Writer"),
        ("show me movies with Tom Hanks directed by Steven Spielberg", "Director"),
        ("a movie with Tom Hanks directed by Steven Spielberg", "Director"),
        ("I'm looking for movies with Tom Hanks directed by Steven Spielberg", "Director")
    ])
    func jobs(_ prompt: String, role: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            crew: [.init(name: "Steven Spielberg", role: role)]
        ))
    }

    @Test("\"movies by\" somebody only suggests that they directed them", arguments: [
        "movies by Steven Spielberg with Tom Hanks", "Tom Hanks movies by Steven Spielberg"
    ])
    func impliedJob(_ prompt: String) throws {
        let plan = try #require(planner.confidentPlan(for: prompt))

        #expect(plan.people == ["Tom Hanks"])
        #expect(plan.crew.map(\.name) == ["Steven Spielberg"])
        #expect(plan.crew.map(\.role) == ["Director"])
        #expect(plan.crew.map(\.isRoleImplied) == [true])
    }

    @Test("a name before \"movies\" and one after \"with\" are two people without a job", arguments: [
        ("Steven Spielberg movies with Tom Hanks", ["Steven Spielberg", "Tom Hanks"]),
        ("Tom Hanks films starring Meg Ryan", ["Tom Hanks", "Meg Ryan"]),
        ("movies starring Tom Hanks with Meg Ryan", ["Tom Hanks", "Meg Ryan"]),
        ("best Steven Spielberg movies with Tom Hanks", ["best Steven Spielberg", "Tom Hanks"])
    ])
    func noJob(_ prompt: String, people: [String]) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(intent: .byPerson, people: people))
    }

    @Test("two people can each have a job")
    func twoJobs() {
        #expect(planner.confidentPlan(for: "movies written by Aaron Sorkin directed by David Fincher") == SearchPlan(
            intent: .byPerson,
            crew: [.init(name: "Aaron Sorkin", role: "Writer"), .init(name: "David Fincher", role: "Director")]
        ))
    }

    /// Only TMDb can tell whether "and" is part of a name.
    @Test("names joined by \"and\" stay together for the executor")
    func joinedNames() {
        let plan = planner.confidentPlan(for: "movies with Tom Hanks and Meg Ryan directed by Joel Coen and Ethan Coen")

        #expect(plan?.people == ["Tom Hanks and Meg Ryan"])
        #expect(plan?.crew == [.init(name: "Joel Coen and Ethan Coen", role: "Director")])
    }

    // MARK: - Filters

    @Test("a date, runtime or rating is read wherever it is", arguments: [
        ("movies with Tom Hanks directed by Steven Spielberg from the 90s", SearchPlan.RelativeDate.decade(1990)),
        ("movies with Tom Hanks from the 90s directed by Steven Spielberg", .decade(1990)),
        ("Tom Hanks movies from the 90s directed by Steven Spielberg", .decade(1990)),
        ("movies from the 90s with Tom Hanks directed by Steven Spielberg", .decade(1990)),
        ("movies directed by Steven Spielberg with Tom Hanks since 2010", .since(2010))
    ])
    func dates(_ prompt: String, date: SearchPlan.RelativeDate) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            crew: [.init(name: "Steven Spielberg", role: "Director")],
            date: date
        ))
    }

    @Test("a runtime and rating are read")
    func runtimeAndRating() {
        let plan = planner.confidentPlan(
            for: "movies with Tom Hanks directed by Steven Spielberg under 2 hours rated over 7"
        )

        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.crew.map(\.name) == ["Steven Spielberg"])
        #expect(plan?.runtimeMaxMinutes != nil)
        #expect(plan?.minRating == 7)
    }

    @Test("a list word does not hide the people", arguments: [
        "popular movies with Tom Hanks directed by Steven Spielberg",
        "popular movies directed by Steven Spielberg with Tom Hanks",
        "popular Tom Hanks movies directed by Steven Spielberg"
    ])
    func listWord(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            crew: [.init(name: "Steven Spielberg", role: "Director")],
            list: .popular
        ))
    }

    /// The executor reports the phrase as a person nobody has the name of.
    @Test("a phrase that is not a name does not hide the director", arguments: [
        "popular movies with a twist directed by Steven Spielberg",
        "movies with English subtitles directed by Steven Spielberg"
    ])
    func directorAndNoName(_ prompt: String) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.crew == [.init(name: "Steven Spielberg", role: "Director")])
    }

    @Test("a genre does not hide the people")
    func genre() {
        #expect(planner.confidentPlan(for: "war movies with Tom Hanks directed by Steven Spielberg") == SearchPlan(
            intent: .byPerson,
            people: ["Tom Hanks"],
            crew: [.init(name: "Steven Spielberg", role: "Director")],
            genres: ["War"]
        ))
    }

    // MARK: - Capitals

    @Test("a phrase before each name says that it is one, without capitals", arguments: [
        "movies with tom hanks directed by steven spielberg",
        "movies directed by steven spielberg with tom hanks",
        "Movies directed by steven spielberg with tom hanks",
        "I want movies directed by steven spielberg with tom hanks"
    ])
    func withoutCapitals(_ prompt: String) {
        #expect(planner.confidentPlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["tom hanks"],
            crew: [.init(name: "steven spielberg", role: "Director")]
        ))
    }

    @Test("a name before \"movies\" without capitals gets a tentative plan")
    func tentative() {
        let prompt = "tom hanks movies directed by steven spielberg"

        #expect(planner.confidentPlan(for: prompt) == nil)
        #expect(planner.tentativePlan(for: prompt) == SearchPlan(
            intent: .byPerson,
            people: ["tom hanks"],
            crew: [.init(name: "steven spielberg", role: "Director")]
        ))
    }

    // MARK: - Prompts that name one person, or none

    @Test("one person keeps a plan without a crew", arguments: [
        ("movies directed by Steven Spielberg", ["Steven Spielberg"], "Director"),
        ("movies directed by Joel Coen and Ethan Coen", ["Joel Coen and Ethan Coen"], "Director"),
        ("movies with Tom Hanks and Meg Ryan", ["Tom Hanks and Meg Ryan"], nil),
        ("movies directed by Steven Spielberg with good ratings", ["Steven Spielberg"], "Director"),
        ("movies directed by steven spielberg with good ratings", ["steven spielberg"], "Director"),
        ("movies directed by Steven Spielberg with a twist", ["Steven Spielberg"], "Director"),
        ("movies directed by Steven Spielberg with English subtitles", ["Steven Spielberg"], "Director"),
        ("movies directed by steven spielberg with dinosaurs", ["steven spielberg"], "Director"),
        ("movies with music by Hans Zimmer", ["Hans Zimmer"], composer)
    ])
    func onePerson(_ prompt: String, people: [String], crewRole: String?) {
        let plan = planner.confidentPlan(for: prompt)

        #expect(plan?.intent == .byPerson)
        #expect(plan?.people == people)
        #expect(plan?.crewRole == crewRole)
        #expect(plan?.crew == [])
    }

    @Test("other prompts with these words are not read as people", arguments: [
        "Bee Movie with Jerry Seinfeld", "French movies with Omar Sy",
        "movies like Inception directed by Christopher Nolan",
        "shows with Bryan Cranston directed by Vince Gilligan", "movies starring and directed by Clint Eastwood",
        "Dances with Wolves", "Directed by John Ford", "Tom Hanks movies with good ratings",
        "Tom Hanks movies with animals", "I'm looking for movies with Tom Hanks",
        "Please show me movies with Tom Hanks",
        "movies with Tom Hanks that weren't directed by Steven Spielberg",
        "movies with Tom Hanks not directed by Steven Spielberg", "Tom Hanks movies but never with Meg Ryan"
    ])
    func notPeople(_ prompt: String) {
        #expect(CreditedPeople(prompt) == nil)
    }

    // MARK: - Names from name recognition

    @Test("a name only recognition finds is told apart from the one with the job")
    func recognisedNames() {
        extractor.result = ["Tom Hanks", "Steven Spielberg"]

        let plan = planner.confidentPlan(for: "what has Tom Hanks been in that was directed by Steven Spielberg")

        #expect(plan?.people == ["Tom Hanks"])
        #expect(plan?.crewRole == nil)
        #expect(plan?.crew == [.init(name: "Steven Spielberg", role: "Director")])
    }

    @Test("recognised names that share a job stay together")
    func recognisedNamesInOneJob() {
        extractor.result = ["Joel Coen", "Ethan Coen"]

        let plan = planner.confidentPlan(for: "what has been in cinemas directed by Joel Coen and Ethan Coen")

        #expect(plan?.crew.isEmpty ?? true)
    }

}

// MARK: - The on-device model

///
/// The model's plan has one list of people and one crew role, so the prompt says who
/// has the job.
///
@Suite("PromptGrounder crew")
struct PromptGrounderCrewTests {

    private static let modelPlan = SearchPlan(
        intent: .byPerson, people: ["Tom Hanks", "Steven Spielberg"], crewRole: "Director"
    )

    @Test("the person named for the job is the crew", arguments: [
        "tom hanks movies directed by steven spielberg",
        "something with Tom Hanks in it, directed by Steven Spielberg"
    ])
    func crew(_ prompt: String) {
        let plan = PromptGrounder.ground(Self.modelPlan, prompt: prompt)

        #expect(plan.people == ["Tom Hanks"])
        #expect(plan.crewRole == nil)
        #expect(plan.crew.map { $0.name.lowercased() } == ["steven spielberg"])
        #expect(plan.crew.map(\.role) == ["Director"])
    }

    /// The model's names are cleaner than the end of the prompt.
    @Test("the crew has the model's name for a person", arguments: [
        "tom hanks movies directed by steven spielberg please",
        "tom hanks movies directed by steven spielberg about the war"
    ])
    func modelsName(_ prompt: String) {
        let model = SearchPlan(intent: .byPerson, people: ["tom hanks", "steven spielberg"], crewRole: "Director")

        #expect(PromptGrounder.ground(model, prompt: prompt).crew == [
            .init(name: "steven spielberg", role: "Director")
        ])
    }

    @Test("a job of the other person's stays theirs")
    func otherJob() {
        let model = SearchPlan(intent: .byPerson, people: ["Brad Pitt", "Barry Jenkins"], crewRole: "Producer")

        let plan = PromptGrounder.ground(model, prompt: "dramas produced by Brad Pitt and directed by Barry Jenkins")

        #expect(plan.people == ["Brad Pitt"])
        #expect(plan.crewRole == "Producer")
        #expect(plan.crew == [.init(name: "Barry Jenkins", role: "Director")])
    }

    @Test("a question about a title keeps its job")
    func titleQuestion() {
        let model = SearchPlan(
            intent: .crewRole, title: "Jaws", people: ["Roy Scheider"], crewRole: "Composer"
        )

        let plan = PromptGrounder.ground(
            model,
            prompt: "composer of Jaws with Roy Scheider directed by Steven Spielberg"
        )

        #expect(plan.crewRole == "Composer")
        #expect(plan.crew.isEmpty)
    }

    @Test("a person the prompt rules out is not crew")
    func ruledOut() {
        let plan = PromptGrounder.ground(
            Self.modelPlan, prompt: "something with Tom Hanks not directed by Steven Spielberg"
        )

        #expect(plan.crew.isEmpty)
    }

    @Test("a plan the model made for TV series has no crew")
    func modelsTVSeries() {
        var model = Self.modelPlan
        model.mediaType = .tv

        let plan = PromptGrounder.ground(model, prompt: "sitcoms starring Tom Hanks directed by Steven Spielberg")

        #expect(plan.people == ["Tom Hanks", "Steven Spielberg"])
        #expect(plan.crew.isEmpty)
    }

    @Test("two people with the same job keep it")
    func sameJob() {
        let model = SearchPlan(intent: .byPerson, people: ["Joel Coen", "Ethan Coen"], crewRole: "Director")

        let plan = PromptGrounder.ground(model, prompt: "anything directed by Joel Coen and Ethan Coen")

        #expect(plan.people == ["Joel Coen", "Ethan Coen"])
        #expect(plan.crewRole == "Director")
        #expect(plan.crew.isEmpty)
    }

    @Test("TV series have no crew, which TMDb cannot filter them by")
    func tvSeries() {
        let plan = PromptGrounder.ground(
            Self.modelPlan, prompt: "shows with Tom Hanks directed by Steven Spielberg"
        )

        #expect(plan.crew.isEmpty)
        #expect(plan.crewRole == "Director")
    }

}
