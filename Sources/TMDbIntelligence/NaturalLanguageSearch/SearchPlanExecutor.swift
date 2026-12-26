//
//  SearchPlanExecutor.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// Executes a ``SearchPlan`` deterministically against TMDb services.
///
/// The executor performs all name-to-identifier resolution, filtering, and
/// shaping in code. It never invokes the language model, so its behaviour is
/// fully testable.
///
struct SearchPlanExecutor {

    let dataSource: any NaturalLanguageSearchDataSource

    /// Finds a name inside one that nobody has. Nil where the platform has no name
    /// recognition.
    let personExtractor: (any PersonNameExtracting)?

    let now: @Sendable () -> Date
    let resultLimit: Int

    init(
        dataSource: some NaturalLanguageSearchDataSource,
        personExtractor: (any PersonNameExtracting)? = nil,
        resultLimit: Int = 20,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.dataSource = dataSource
        self.personExtractor = personExtractor
        self.now = now
        self.resultLimit = resultLimit
    }

    ///
    /// Executes a plan and returns the matching entities.
    ///
    /// - Parameters:
    ///   - plan: The plan to execute.
    ///   - prompt: The prompt it was made from, which can say more about a name than
    ///     the plan does: "movies starring Elvis" are not the films called Elvis.
    ///
    /// - Throws: ``NaturalLanguageSearchError/outOfScope`` if the plan is not in
    ///   scope; otherwise an error from the underlying data source.
    ///
    /// - Returns: The matching movies, TV series, and people.
    ///
    func execute(_ rawPlan: SearchPlan, prompt: String? = nil) async throws -> NaturalLanguageSearchResult {
        guard rawPlan.isInScope else {
            throw NaturalLanguageSearchError.outOfScope
        }

        let plan = Self.normalize(rawPlan).answeringFilteredList()
        if let prompt = plan.promptAsTitle {
            return try await executeQuestion(plan, unlessTitled: prompt)
        }
        var degradations: [SearchDegradation] = []

        // Switched over the internal representation, not the public `Intent`, so
        // the compiler still requires an arm for every intent we model.
        switch plan.intent.kind {
        case .find:
            return try await executeFind(plan)

        case .castOf:
            return try await executeCastOf(plan)

        case .crewRole where plan.title != nil && plan.crewRole?.lowercased() == "creator":
            return try await executeCreators(plan)

        case .crewRole where plan.title != nil:
            return try await executeCrewRole(plan)

        case .similar where plan.title != nil:
            let names = try await weighNames(in: plan, prompt: prompt, into: &degradations)
            if let titles = names.titles {
                degradations.append(.relaxedConstraints)
                return try await result(for: titles, names: names, degradations: &degradations)
            }
            return try await executeSimilar(names, degradations: &degradations)

        case .list:
            return try await executeList(plan)

        case .byPerson:
            var names = try await weighNames(in: plan, prompt: prompt, into: &degradations)
            if let titles = names.titles {
                return try await result(for: titles, names: names, degradations: &degradations)
            }
            if names.plan.people.isEmpty, names.plan.crew.isEmpty, names.studioIDs.isEmpty {
                names.plan.intent = .browse
            }
            return try await executeDiscover(names, degradations: &degradations)

        // `.crewRole` / `.similar` without a title can't look up credits or
        // recommendations, so they deliberately fall through to the discover path.
        case .browse, .mood, .crewRole, .similar:
            return try await executeDiscover(WeighedNames(plan: plan), degradations: &degradations)
        }
    }

    ///
    /// Repairs a common planner mistake: a person query (e.g. "Brad Pitt
    /// movies") is often tagged `find`/`browse` while the person is still
    /// correctly placed in `people`. Since only `byPerson` uses `people`, a
    /// populated `people` field means the request is really `byPerson`.
    ///
    static func normalize(_ plan: SearchPlan) -> SearchPlan {
        // A person query ("Brad Pitt movies", "films Bruce Willis has been in") is
        // often tagged find/browse, with the person in `people` and the title either
        // empty or echoing the prompt (e.g. title="popular films bruce willis has
        // been in"). A genuine bare-title find ("Fight Club") has a clean title that
        // does NOT mention the listed people (any `people` there is an invented cast,
        // which find ignores). So coerce to byPerson only when there is a real person
        // name and the title is empty or contains one of those names.
        let names = plan.people.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !names.isEmpty, plan.intent == .find || plan.intent == .browse else {
            return plan
        }

        let title = (plan.title ?? "").trimmingCharacters(in: .whitespaces)
        let titleEchoesPerson = names.contains { title.localizedCaseInsensitiveContains($0) }
        guard title.isEmpty || titleEchoesPerson else {
            return plan
        }

        return SearchPlan(
            intent: .byPerson,
            isInScope: plan.isInScope,
            mediaType: plan.mediaType,
            // byPerson ignores `title`; drop the (often junk) echoed title so the
            // interpretation surfaced to callers isn't misleading.
            title: nil,
            people: names,
            crewRole: plan.crewRole,
            crew: plan.crew,
            genres: plan.genres,
            excludeTitles: plan.excludeTitles,
            companies: plan.companies,
            originalLanguage: plan.originalLanguage,
            originCountry: plan.originCountry,
            moodTerm: plan.moodTerm,
            date: plan.date,
            runtimeMinMinutes: plan.runtimeMinMinutes,
            runtimeMaxMinutes: plan.runtimeMaxMinutes,
            minRating: plan.minRating,
            list: plan.list
        )
    }

}

// MARK: - Find (direct title/name lookup)

extension SearchPlanExecutor {

    private func executeFind(_ plan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        let query = plan.title ?? ""
        guard !query.isEmpty else {
            return NaturalLanguageSearchResult(interpretation: plan.title)
        }

        let found = try await dataSource.searchAll(query: query)

        // "Something Like Summer" is a film, and "Something Like The Matrix" is not.
        if let similar = SimilarPrompt.fromSomethingLike(query),
           !Self.names(of: found.movies, found.tvSeries).contains(where: {
               TitleMatch(title: $0, query: query) != .other
           }) {
            var degradations: [SearchDegradation] = []
            return try await executeSimilar(WeighedNames(plan: similar.plan), degradations: &degradations)
        }

        // Narrow to a single bucket when the model inferred a media type,
        // otherwise return movies, TV series, and people (like a multi-search).
        let movies = plan.mediaType == nil || plan.mediaType == .movie ? found.movies : []
        let tvSeries = plan.mediaType == nil || plan.mediaType == .tv ? found.tvSeries : []
        let people = plan.mediaType == nil || plan.mediaType == .person ? found.people : []

        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            movies: cap(movies),
            tvSeries: cap(tvSeries),
            people: cap(people)
        )
    }

    private static func names(of movies: [MovieListItem], _ tvSeries: [TVSeriesListItem]) -> [String] {
        movies.flatMap { [$0.title, $0.originalTitle] } + tvSeries.flatMap { [$0.name, $0.originalName] }
    }

}

// MARK: - A question that may be a title

extension SearchPlanExecutor {

    /// Answers "Jaws cast", unless the whole prompt is a title, as "Death Cast" is.
    /// The titles found for the prompt also stand in for a question that finds
    /// nothing.
    private func executeQuestion(
        _ plan: SearchPlan,
        unlessTitled prompt: String
    ) async throws -> NaturalLanguageSearchResult {
        let found = try await dataSource.searchAll(query: prompt)
        let titles = NaturalLanguageSearchResult(
            interpretation: prompt,
            movies: cap(found.movies),
            tvSeries: cap(found.tvSeries),
            people: cap(found.people)
        )
        let isTitle = Self.names(of: found.movies, found.tvSeries).contains {
            TitleMatch(title: $0, query: prompt).isExact
        }
        guard !isTitle else {
            return titles
        }

        if let person = try await filmMaker(namedIn: plan, prompt: prompt) {
            return NaturalLanguageSearchResult(interpretation: plan.title, people: [person])
        }

        var question = plan
        question.promptAsTitle = nil
        let answer = try await execute(question)
        let isAnswered = !answer.people.isEmpty || !answer.movies.isEmpty || !answer.tvSeries.isEmpty
        return isAnswered ? answer : titles
    }

    /// The person in "Greta Gerwig director", whose name would otherwise find a
    /// documentary about them. Only somebody known for work behind the camera counts,
    /// because film characters share their full names with actors.
    private func filmMaker(namedIn plan: SearchPlan, prompt: String) async throws -> PersonListItem? {
        // The planner writes a title with single spaces.
        let prompt = prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard plan.intent == .crewRole, let name = plan.title, name.contains(" "), prompt.hasPrefix(name) else {
            return nil
        }
        return try await dataSource.searchPeople(query: name).first {
            !$0.isActor && ($0.popularity ?? 0) >= 1 && TitleMatch(title: $0.name, query: name) == .exact
        }
    }

}

// MARK: - People-returning intents

extension SearchPlanExecutor {

    private func executeCastOf(_ plan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        guard let credits = try await credits(forTitle: plan) else {
            return NaturalLanguageSearchResult(interpretation: plan.title)
        }

        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            people: cap(dedupe(credits.cast.map(person(from:))))
        )
    }

    private func executeCrewRole(_ plan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        guard let credits = try await credits(forTitle: plan) else {
            return NaturalLanguageSearchResult(interpretation: plan.title)
        }

        let matching = Self.crew(credits.crew, in: plan.crewRole)

        return NaturalLanguageSearchResult(
            interpretation: plan.title,
            people: cap(dedupe(matching.map(person(from:))))
        )
    }

}

// MARK: - Discover (browse / byPerson / mood)

extension SearchPlanExecutor {

    /// Answers a plan from TMDb's discover queries.
    ///
    /// - Parameters:
    ///   - names: The plan to answer, with what its names stand for.
    ///   - degradations: Receives a note for each part of the plan that was not met.
    ///
    func executeDiscover(
        _ names: WeighedNames,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        let plan = names.plan
        // TMDb's discover/tv cannot filter by person, so a "by person" TV query
        // (e.g. "shows with Pedro Pascal") is answered from the person's TV
        // credits instead of discover.
        if plan.intent == .byPerson, plan.mediaType == .tv, !plan.people.isEmpty {
            if !names.studioIDs.isEmpty {
                degradations.append(.relaxedConstraints)
            }
            return try await executeByPersonTVSeries(plan, known: names.people, degradations: &degradations)
        }

        let inputs = try await resolveInputs(for: plan, names: names, into: &degradations)

        // When nothing resolved (including a `.byPerson` plan whose people all
        // failed to resolve), degrade rather than issuing an unconstrained
        // discover that would return a broad popularity dump.
        guard Self.hasFilter(inputs, for: plan) else {
            return try await executeUnresolvedPerson(plan, degradations: &degradations)
        }

        if plan.mediaType == .tv {
            let chosen = try await discoverTVSeries(for: plan, relaxing: inputs, into: &degradations)
            let series = applyExclusions(chosen, plan: plan, name: { $0.name }, into: &degradations)
            return NaturalLanguageSearchResult(
                interpretation: plan.interpretationText,
                tvSeries: cap(dedupe(series)),
                degradations: degradations
            )
        }

        let chosen = try await discoverMovies(for: plan, relaxing: inputs, into: &degradations)
        let movies = applyExclusions(chosen, plan: plan, name: { $0.title }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            degradations: degradations
        )
    }

    /// Finds movies with every filter, and then with fewer until there are some.
    ///
    /// The model often invents extra operands (companies, dates, genres) that
    /// AND-combine in discover and zero out the results.
    func discoverMovies(
        for plan: SearchPlan,
        relaxing inputs: ResolvedInputs,
        into degradations: inout [SearchDegradation]
    ) async throws -> [MovieListItem] {
        try await firstFound(on: Self.relaxationLadder(inputs), into: &degradations) {
            try await discoverMovies(for: plan, inputs: $0)
        }
    }

    func discoverTVSeries(
        for plan: SearchPlan,
        relaxing inputs: ResolvedInputs,
        into degradations: inout [SearchDegradation]
    ) async throws -> [TVSeriesListItem] {
        try await firstFound(on: Self.relaxationLadder(inputs), into: &degradations) { inputs in
            let window = plan.list == .upcoming ? inputs.releaseWindow : nil
            return try await dataSource.discoverTVSeries(filter: tvFilter(plan: plan, inputs: inputs), sortedBy: nil)
                .filter { window?.contains($0.firstAirDate) ?? true }
        }
    }

    private func firstFound<Item>(
        on ladder: [ResolvedInputs],
        into degradations: inout [SearchDegradation],
        find: (ResolvedInputs) async throws -> [Item]
    ) async throws -> [Item] {
        for (level, inputs) in ladder.enumerated() {
            let items = try await find(inputs)
            guard items.isEmpty else {
                if level > 0, !degradations.contains(.relaxedConstraints) {
                    degradations.append(.relaxedConstraints)
                }
                return items
            }
        }
        return []
    }

    /// Whether anything in a plan resolved to a filter.
    ///
    /// A rating beside a list word is the list word's own ("highly rated"), so it
    /// does not stand for a request when the name with it is nobody's.
    private static func hasFilter(_ inputs: ResolvedInputs, for plan: SearchPlan) -> Bool {
        let isListWordRating = plan.list != nil && !(plan.people.isEmpty && plan.crew.isEmpty)
        return !(isListWordRating ? inputs.dropping(rating: true) : inputs).isEmpty
    }

}

// MARK: - Interpretation

extension SearchPlan {

    /// A short, human-readable restatement of the plan for display.
    var interpretationText: String? {
        title
    }

}
