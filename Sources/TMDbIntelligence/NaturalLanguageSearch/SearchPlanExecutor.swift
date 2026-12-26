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
    /// - Parameter plan: The plan to execute.
    ///
    /// - Throws: ``NaturalLanguageSearchError/outOfScope`` if the plan is not in
    ///   scope; otherwise an error from the underlying data source.
    ///
    /// - Returns: The matching movies, TV series, and people.
    ///
    func execute(_ rawPlan: SearchPlan) async throws -> NaturalLanguageSearchResult {
        guard rawPlan.isInScope else {
            throw NaturalLanguageSearchError.outOfScope
        }

        let plan = Self.normalize(rawPlan)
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
            return try await executeSimilar(plan, degradations: &degradations)

        case .list:
            return try await executeList(plan)

        // `.crewRole` / `.similar` without a title can't look up credits or
        // recommendations, so they deliberately fall through to the discover path.
        case .browse, .byPerson, .mood, .crewRole, .similar:
            return try await executeDiscover(plan, degradations: &degradations)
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
            genres: plan.genres,
            excludeTitles: plan.excludeTitles,
            companies: plan.companies,
            moodTerm: plan.moodTerm,
            date: plan.date,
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
            return try await executeSimilar(similar.plan, degradations: &degradations)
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

    private func executeDiscover(
        _ plan: SearchPlan,
        degradations: inout [SearchDegradation]
    ) async throws -> NaturalLanguageSearchResult {
        // TMDb's discover/tv cannot filter by person, so a "by person" TV query
        // (e.g. "shows with Pedro Pascal") is answered from the person's TV
        // credits instead of discover.
        if plan.intent == .byPerson, plan.mediaType == .tv {
            return try await executeByPersonTVSeries(plan, degradations: &degradations)
        }

        let inputs = try await resolveInputs(for: plan, into: &degradations)

        // When nothing resolved (including a `.byPerson` plan whose people all
        // failed to resolve), degrade rather than issuing an unconstrained
        // discover that would return a broad popularity dump.
        guard Self.hasFilter(inputs, for: plan) else {
            return try await executeUnresolvedPerson(plan, degradations: &degradations)
        }

        // The model often invents extra operands (companies, dates, genres) that
        // AND-combine in discover and zero out the results. Try progressively
        // relaxed filters and use the first that returns anything.
        let ladder = Self.relaxationLadder(inputs)

        if plan.mediaType == .tv {
            var chosen: [TVSeriesListItem] = []
            var relaxed = false
            for (level, variant) in ladder.enumerated() {
                let filter = tvFilter(plan: plan, inputs: variant)
                let series = try await dataSource.discoverTVSeries(filter: filter, sortedBy: nil)
                if !series.isEmpty || level == ladder.count - 1 {
                    chosen = series
                    relaxed = level > 0 && !series.isEmpty
                    break
                }
            }
            if relaxed { degradations.append(.relaxedConstraints) }
            let series = applyExclusions(chosen, plan: plan, name: { $0.name }, into: &degradations)
            return NaturalLanguageSearchResult(
                interpretation: plan.interpretationText,
                tvSeries: cap(dedupe(series)),
                degradations: degradations
            )
        }

        var chosen: [MovieListItem] = []
        var relaxed = false
        for (level, variant) in ladder.enumerated() {
            let filter = movieFilter(plan: plan, inputs: variant)
            let movies = try await dataSource.discoverMovies(filter: filter, sortedBy: nil)
                .filter { variant.releaseWindow?.contains($0.releaseDate) ?? true }
            if !movies.isEmpty || level == ladder.count - 1 {
                chosen = movies
                relaxed = level > 0 && !movies.isEmpty
                break
            }
        }
        if relaxed { degradations.append(.relaxedConstraints) }
        let movies = applyExclusions(chosen, plan: plan, name: { $0.title }, into: &degradations)
        return NaturalLanguageSearchResult(
            interpretation: plan.interpretationText,
            movies: cap(dedupe(movies)),
            degradations: degradations
        )
    }

    /// Whether anything in a plan resolved to a filter.
    ///
    /// A rating beside a list word is the list word's own ("highly rated"), so it
    /// does not stand for a request when the name with it is nobody's.
    private static func hasFilter(_ inputs: ResolvedInputs, for plan: SearchPlan) -> Bool {
        let isListWordRating = plan.list != nil && !plan.people.isEmpty
        return !inputs.genreIDs.isEmpty || !inputs.companyIDs.isEmpty
            || !inputs.castIDs.isEmpty || !inputs.crewIDs.isEmpty || inputs.bounds != nil
            || inputs.runtimeMax != nil || (inputs.minRating != nil && !isListWordRating)
    }

    ///
    /// Builds progressively relaxed inputs: full, then dropping companies, the
    /// date window, genres, the rating floor, and finally the runtime ceiling.
    /// Only adds a step when it actually drops something, so legitimate
    /// single-constraint queries aren't re-run. Genre, rating, and runtime — the
    /// constraints closest to user intent — are relaxed last.
    ///
    static func relaxationLadder(_ inputs: ResolvedInputs) -> [ResolvedInputs] {
        var ladder = [inputs]
        var current = inputs

        if !current.companyIDs.isEmpty {
            current = current.dropping(companies: true)
            ladder.append(current)
        }
        if current.bounds != nil || current.releaseWindow != nil {
            current = current.dropping(bounds: true)
            ladder.append(current)
        }
        if !current.genreIDs.isEmpty {
            current = current.dropping(genres: true)
            ladder.append(current)
        }
        if current.minRating != nil {
            current = current.dropping(rating: true)
            ladder.append(current)
        }
        if current.runtimeMax != nil {
            current = current.dropping(runtime: true)
            ladder.append(current)
        }

        return ladder
    }

}

// MARK: - Interpretation

extension SearchPlan {

    /// A short, human-readable restatement of the plan for display.
    var interpretationText: String? {
        title
    }

}
