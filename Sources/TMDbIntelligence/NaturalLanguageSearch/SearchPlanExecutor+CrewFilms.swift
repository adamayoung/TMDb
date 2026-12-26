//
//  SearchPlanExecutor+CrewFilms.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import TMDb

///
/// The films of the film-makers a plan names, told apart by the jobs they did.
///
/// TMDb's discover matches a crew member in any job, being thanked included, so what
/// it finds is checked against these.
///
struct CrewFilms: Equatable {

    /// The films the plan asks for.
    let asked: Set<Movie.ID>

    /// Their other films, which come after those.
    let others: Set<Movie.ID>

    /// Whether nobody named has done the job the plan asks about, so that the rest of
    /// their work stands in for it.
    let isSubstitute: Bool

    /// The most films discover can find for them.
    let count: Int

}

private extension MovieCrewCredit {

    /// Whether the person did something on the film.
    var isWork: Bool {
        !["Thanks", "In Memory Of"].contains(job)
    }

}

extension SearchPlanExecutor {

    /// How many results TMDb puts on a page.
    private static let pageSize = 20

    /// Reads which films of the people named count towards a plan.
    ///
    /// Of several people only one needs the job, because TMDb credits a duo unevenly:
    /// Joel Coen alone directed *Fargo*, and Ethan wrote it. All of them must have
    /// worked on the film.
    ///
    /// - Returns: The films, or nil when the plan names no film-maker.
    func crewFilms(of people: [PersonListItem], for plan: SearchPlan) async throws -> CrewFilms? {
        var asked: Set<Movie.ID> = []
        var knownFor: Set<Movie.ID> = []
        var work: Set<Movie.ID>?
        var count = Int.max
        for person in people {
            let credits = try await dataSource.movieCrewCredits(forPerson: person.id)
            let workCredits = credits.filter(\.isWork)
            let role = Self.crewRole(for: person, in: plan)
            asked.formUnion(Self.films(workCredits, in: role))
            knownFor.formUnion(Self.films(workCredits, in: .knownFor(person)))
            let films = Set(workCredits.map(\.id))
            work = work?.intersection(films) ?? films
            count = min(count, Set(credits.map(\.id)).count)
        }
        guard let work else {
            return nil
        }

        asked.formIntersection(work)
        guard plan.crewRole == nil || asked.isEmpty else {
            return CrewFilms(asked: asked, others: [], isSubstitute: false, count: count)
        }
        knownFor.formIntersection(work)
        return CrewFilms(
            asked: knownFor,
            others: work.subtracting(knownFor),
            isSubstitute: plan.crewRole != nil,
            count: count
        )
    }

    /// Discovers movies, keeping those the people named have the right credit on.
    ///
    /// Discover sorts by popularity, not by job, so the films asked for can be on any
    /// page.
    func discoverMovies(for plan: SearchPlan, inputs: ResolvedInputs) async throws -> [MovieListItem] {
        let filter = movieFilter(plan: plan, inputs: inputs)
        let isReleased = { (movie: MovieListItem) in
            inputs.releaseWindow?.contains(movie.releaseDate) ?? true
        }
        guard let films = inputs.crewFilms else {
            return try await dataSource.discoverMovies(filter: filter, sortedBy: nil).filter(isReleased)
        }

        var asked: [MovieListItem] = []
        var others: [MovieListItem] = []
        let pageCount = max(1, (films.count + Self.pageSize - 1) / Self.pageSize)
        for page in 1 ... pageCount {
            let movies = try await dataSource.discoverMovies(filter: filter, sortedBy: nil, page: page)
            asked += movies.filter { films.asked.contains($0.id) && isReleased($0) }
            others += movies.filter { films.others.contains($0.id) && isReleased($0) }

            let hasAllAsked = asked.count >= min(films.asked.count, resultLimit)
            let hasEnoughOthers = films.others.isEmpty || asked.count + others.count >= resultLimit
            if movies.count < Self.pageSize || (hasAllAsked && hasEnoughOthers) {
                break
            }
        }
        return asked + others
    }

}

// MARK: - Jobs

private extension SearchPlanExecutor {

    /// Which of a person's jobs count.
    enum CountedJobs {
        case named(String)
        case knownFor(PersonListItem)
    }

    /// "Movies by" somebody asks for what they direct, unless they are known for
    /// making films in another way: Stephen King has directed one.
    static func crewRole(for person: PersonListItem, in plan: SearchPlan) -> CountedJobs {
        guard let role = plan.crewRole else {
            return .knownFor(person)
        }
        let isDirector = person.isActor || person.knownForDepartment == "Directing"
        return plan.isCrewRoleImplied && !isDirector ? .knownFor(person) : .named(role)
    }

    static func films(_ credits: [MovieCrewCredit], in jobs: CountedJobs) -> Set<Movie.ID> {
        let counted: [MovieCrewCredit] = switch jobs {
        case .named(let role): Self.credits(credits, in: role)
        // The department has every assistant and second unit director too.
        case .knownFor(let person) where person.knownForDepartment == "Directing":
            Self.credits(credits, in: "Director")
        case .knownFor(let person): credits.filter { $0.department == person.knownForDepartment }
        }
        return Set(counted.map(\.id))
    }

    private static func credits(_ credits: [MovieCrewCredit], in role: String) -> [MovieCrewCredit] {
        switch role.lowercased() {
        case "director":
            return credits.filter { ["Director", "Co-Director"].contains($0.job) }
        case "writer":
            // Novels, plays, characters and more, which are jobs of their own.
            return credits.filter { $0.department == "Writing" }
        default:
            let credited = credits.filter { jobMatches($0.job, role: role) }
            guard credited.isEmpty, jobMatches("Music", role: role) else {
                return credited
            }
            return credits.filter { $0.job == "Songs" }
        }
    }

}
