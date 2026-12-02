//
//  TVSeasonTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct TVSeasonTests {

    @Test("JSON decoding of TVSeason with empty air date returns nil air date", .tags(.decoding))
    func decodeWithEmptyAirDateReturnsNilAirDate() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVSeason.self, fromResource: "tv-season-empty-air-date"
        )

        #expect(result.id == 3624)
        #expect(result.airDate == nil)
    }

    @Test("JSON decoding of TVSeason", .tags(.decoding))
    func decodeReturnsTVSeason() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVSeason.self, fromResource: "tv-season"
        )

        #expect(result.id == tvSeason.id)
        #expect(result.name == tvSeason.name)
        #expect(result.seasonNumber == tvSeason.seasonNumber)
        #expect(result.overview == tvSeason.overview)
        #expect(result.airDate == tvSeason.airDate)
        #expect(result.posterPath == tvSeason.posterPath)
        #expect(result.voteAverage == tvSeason.voteAverage)
        #expect(result.episodeCount == tvSeason.episodeCount)
        #expect(result.episodes == tvSeason.episodes)
        #expect(result.networks == tvSeason.networks)
        #expect(result.networks?.first?.id == 49)
    }

    ///
    /// `/tv/{id}/season/{n}` does not send `show_id` — the parent series is
    /// already known from the request — so this pins the **absent** branch of
    /// `showID`'s `decodeIfPresent`. The present branch is covered by
    /// `TaggedImageTests` and `FindResultsTests`.
    ///
    /// Asserted directly rather than through the `tvSeason` expectation constant
    /// below: comparing `result.showID == tvSeason.showID` would be `nil == nil`,
    /// which stays green even if `showID` were dropped from `init(from:)`
    /// altogether.
    ///
    @Test("JSON decoding of TVSeason without a show id returns nil show id", .tags(.decoding))
    func decodeWithoutShowIDReturnsNilShowID() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVSeason.self, fromResource: "tv-season"
        )

        #expect(result.showID == nil)
    }

    ///
    /// `TVSeason`'s `encode(to:)` is compiler-synthesised, which emits an
    /// Optional via `encodeIfPresent` — so a nil `showID` writes no key at all.
    /// That is what makes the property additive rather than a wire change for
    /// every other `TVSeason` surface, so it is pinned rather than assumed.
    ///
    @Test("JSON encoding of TVSeason without a show id omits the key", .tags(.encoding))
    func encodeWithoutShowIDOmitsShowIDKey() throws {
        let season = TVSeason(id: 3624, name: "Season 1", seasonNumber: 1)

        let data = try JSONEncoder.theMovieDatabase.encode(season)
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        #expect(object["show_id"] == nil)
        #expect(object.keys.contains("show_id") == false)
    }

    @Test("JSON encoding of TVSeason with a show id writes the key", .tags(.encoding))
    func encodeWithShowIDWritesShowIDKey() throws {
        let season = TVSeason(id: 59780, name: "Season 1", seasonNumber: 1, showID: 46648)

        let data = try JSONEncoder.theMovieDatabase.encode(season)
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        #expect(object["show_id"] as? Int == 46648)
    }

    @Test("JSON decoding of TVSeason without networks returns nil networks", .tags(.decoding))
    func decodeWithoutNetworksReturnsNilNetworks() throws {
        let result = try JSONDecoder.theMovieDatabase.decode(
            TVSeason.self, fromResource: "tv-season-empty-air-date"
        )

        #expect(result.networks == nil)
    }

    @Test(
        "JSON decoding of TVSeason succeeds when a guest star has no person id",
        .tags(.decoding)
    )
    func decodeSucceedsWhenGuestStarHasNoPersonID() throws {
        // Game of Thrones season 3 sends a guest star with only a `person_id` — see #520.
        let json = """
        {
          "id": 3626,
          "name": "Season 3",
          "season_number": 3,
          "episodes": [
            {
              "id": 63068,
              "name": "Walk of Punishment",
              "episode_number": 3,
              "season_number": 3,
              "guest_stars": [
                {"id": 1, "credit_id": "c1", "name": "A Guest", "character": "Someone", "order": 0},
                {
                  "episode_count": 1,
                  "person_id": "59885594c3a3681df001c22b",
                  "character": "Genna",
                  "credit_id": "59885594c3a3681df001c22e",
                  "order": 577
                }
              ]
            }
          ]
        }
        """

        let result = try JSONDecoder.theMovieDatabase.decode(TVSeason.self, from: Data(json.utf8))

        let episode = try #require(result.episodes?.first)
        #expect(episode.guestStars?.map(\.id) == [1])
        #expect(episode.droppedItemCount == 1)
    }

    private let tvSeason = TVSeason(
        id: 3624,
        name: "Season 1",
        seasonNumber: 1,
        overview:
        // swiftlint:disable:next line_length
        "Trouble is brewing in the Seven Kingdoms of Westeros. For the driven inhabitants of this visionary world, control of Westeros' Iron Throne holds the lure of great power. But in a land where the seasons can last a lifetime, winter is coming...and beyond the Great Wall that protects them, an ancient evil has returned. In Season One, the story centers on three primary areas: the Stark and the Lannister families, whose designs on controlling the throne threaten a tenuous peace; the dragon princess Daenerys, heir to the former dynasty, who waits just over the Narrow Sea with her malevolent brother Viserys; and the Great Wall--a massive barrier of ice where a forgotten danger is stirring.",
        airDate: DateFormatter.theMovieDatabase.date(from: "2011-04-17"),
        posterPath: URL(string: "/zwaj4egrhnXOBIit1tyb4Sbt3KP.jpg"),
        voteAverage: 8.3,
        episodeCount: 10,
        episodes: nil,
        networks: [
            Network(
                id: 49,
                name: "HBO",
                logoPath: URL(string: "/tuomPhY2UtuPTqqFnKMVHvSb724.png"),
                originCountry: "US"
            )
        ]
    )

}
