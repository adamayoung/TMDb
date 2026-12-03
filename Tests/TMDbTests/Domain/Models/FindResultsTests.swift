//
//  FindResultsTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models, .decoding))
struct FindResultsTests {

    @Test("JSON decoding of FindResults")
    func decodeReturnsFindResults() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-results"
        )

        let movie = try #require(result.movies.first)
        #expect(result.movies.count == 1)
        #expect(movie.id == 550)
        #expect(movie.title == "Fight Club")
        #expect(result.tvSeries.isEmpty)
        #expect(result.people.isEmpty)
        #expect(result.tvSeasons.isEmpty)
        #expect(result.tvEpisodes.isEmpty)
    }

    /// `find-results.json` is details-shaped (runtime, budget, genres) and has
    /// every non-movie array empty, so neither the real /find movie shape nor a
    /// populated `tv_results` had ever been decoded. These two are live captures.
    @Test("JSON decoding of FindResults from a real /find IMDb-ID lookup")
    func decodeReturnsFindResultsForIMDbID() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-imdb-id-movie"
        )

        let movie = try #require(result.movies.first)
        #expect(result.movies.count == 1)
        #expect(movie.id == 550)
        #expect(movie.title == "Fight Club")
        #expect(movie.originalTitle == "Fight Club")
        #expect(movie.originalLanguage == "en")
        #expect(movie.voteCount == 32615)
        #expect(movie.isAdultOnly == false)

        // /find sends genre_ids, never the expanded `genres` objects. The old
        // `Movie` element type dropped them; `MovieListItem` keeps them.
        #expect(movie.genreIDs == [18, 53])

        #expect(result.people.isEmpty)
        #expect(result.tvSeries.isEmpty)
        #expect(result.tvSeasons.isEmpty)
        #expect(result.tvEpisodes.isEmpty)
    }

    @Test("JSON decoding of FindResults from a real /find TVDB-ID lookup")
    func decodeReturnsFindResultsForTVDBID() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-tvdb-id-tvshow"
        )

        let tvSeries = try #require(result.tvSeries.first)
        #expect(result.tvSeries.count == 1)
        #expect(tvSeries.id == 1396)
        #expect(tvSeries.name == "Breaking Bad")
        #expect(tvSeries.originalName == "Breaking Bad")
        #expect(tvSeries.originalLanguage == "en")
        #expect(tvSeries.voteCount == 18371)

        #expect(result.movies.isEmpty)
        #expect(result.people.isEmpty)
        #expect(result.tvSeasons.isEmpty)
        #expect(result.tvEpisodes.isEmpty)
    }

    ///
    /// Every other `find-*.json` fixture has `"tv_season_results": []`, so this
    /// array had never decoded a real row — an empty array covers no branch.
    /// It matters now that `TVSeason` carries `showID`: `/find` is the one
    /// endpoint besides tagged images that sends `show_id` on a season, so
    /// without this fixture the property would start populating on a live path
    /// with no test over it.
    ///
    /// Captured from `/find/522572?external_source=tvdb_id` — the same
    /// *True Detective* season 1 the tagged-images fixture uses, reached by a
    /// different endpoint.
    ///
    @Test("JSON decoding of FindResults with a TV season result")
    func decodeReturnsFindResultsWithTVSeasonResult() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-tvdb-id-tv-season"
        )

        let tvSeason = try #require(result.tvSeasons.first)
        #expect(result.tvSeasons.count == 1)
        #expect(tvSeason.id == 59780)
        #expect(tvSeason.name == "Season 1")
        #expect(tvSeason.seasonNumber == 1)
        #expect(tvSeason.showID == 46648)
        #expect(tvSeason.episodeCount == 8)
        #expect(tvSeason.airDate == Date(iso8601: "2014-01-12T00:00:00Z"))

        #expect(result.movies.isEmpty)
        #expect(result.people.isEmpty)
        #expect(result.tvSeries.isEmpty)
        #expect(result.tvEpisodes.isEmpty)
    }

    ///
    /// `/find` sends people list-item-shaped, with `original_name` and a
    /// `known_for` array. The previous `Person` element type had neither, so both
    /// were silently thrown away.
    ///
    /// Shaped on the live `/find/nm0000138?external_source=imdb_id` row, with a
    /// TV entry added to `known_for` so both of its media branches decode.
    ///
    @Test("JSON decoding of FindResults with a person result")
    func decodeReturnsFindResultsWithPersonResult() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-imdb-id-person"
        )

        let person = try #require(result.people.first)
        #expect(result.people.count == 1)
        #expect(person.id == 6193)
        #expect(person.name == "Leonardo DiCaprio")
        #expect(person.originalName == "Leonardo DiCaprio")
        #expect(person.knownForDepartment == "Acting")

        let knownFor = try #require(person.knownFor)
        #expect(knownFor.count == 2)
        #expect(knownFor.map(\.id) == [27205, 1430])

        #expect(result.movies.isEmpty)
        #expect(result.tvSeries.isEmpty)
        #expect(result.tvSeasons.isEmpty)
        #expect(result.tvEpisodes.isEmpty)
    }

    @Test("a FindResults round-trips")
    func roundTrips() throws {
        let original = try JSONDecoder.theMovieDatabase.decode(
            FindResults.self,
            fromResource: "find-imdb-id-movie"
        )

        let encoded = try JSONEncoder.theMovieDatabase.encode(original)
        let result = try JSONDecoder.theMovieDatabase.decode(FindResults.self, from: encoded)

        #expect(result.movies.map(\.id) == original.movies.map(\.id))
        #expect(result.movies.map(\.genreIDs) == original.movies.map(\.genreIDs))
    }

}
