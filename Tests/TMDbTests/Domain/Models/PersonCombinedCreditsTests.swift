//
//  PersonCombinedCreditsTests.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

import Foundation
import Testing
@testable import TMDb

@Suite(.tags(.models))
struct PersonCombinedCreditsTests {

    @Test("JSON decoding of PersonCombinedCredits", .tags(.decoding))
    func decodeReturnsPersonCombinedCredits() throws {
        let result = try JSONDecoder.theMovieDatabase
            .decode(PersonCombinedCredits.self, fromResource: "person-combined-credits")

        #expect(result.id == personCombinedCredits.id)
        #expect(result.cast.count == personCombinedCredits.cast.count)
        #expect(result.crew.count == personCombinedCredits.crew.count)

        // Verify cast credits
        for (index, castCredit) in result.cast.enumerated() {
            let expected = personCombinedCredits.cast[index]
            #expect(castCredit.id == expected.id)

            switch (castCredit, expected) {
            case (.movie(let resultMovie), .movie(let expectedMovie)):
                #expect(resultMovie.id == expectedMovie.id)
                #expect(resultMovie.character == expectedMovie.character)
                #expect(resultMovie.creditID == expectedMovie.creditID)

            case (.tvSeries(let resultTV), .tvSeries(let expectedTV)):
                #expect(resultTV.id == expectedTV.id)
                #expect(resultTV.character == expectedTV.character)
                #expect(resultTV.creditID == expectedTV.creditID)

            default:
                Issue.record("Mismatched media types in cast credits at index \(index)")
            }
        }

        // Verify crew credits
        for (index, crewCredit) in result.crew.enumerated() {
            let expected = personCombinedCredits.crew[index]
            #expect(crewCredit.id == expected.id)

            switch (crewCredit, expected) {
            case (.movie(let resultMovie), .movie(let expectedMovie)):
                #expect(resultMovie.id == expectedMovie.id)
                #expect(resultMovie.job == expectedMovie.job)
                #expect(resultMovie.department == expectedMovie.department)
                #expect(resultMovie.creditID == expectedMovie.creditID)

            case (.tvSeries(let resultTV), .tvSeries(let expectedTV)):
                #expect(resultTV.id == expectedTV.id)
                #expect(resultTV.job == expectedTV.job)
                #expect(resultTV.department == expectedTV.department)
                #expect(resultTV.creditID == expectedTV.creditID)

            default:
                Issue.record("Mismatched media types in crew credits at index \(index)")
            }
        }
    }

    @Test("allShows contains a unique list of cast and crew TV series")
    func allShowsContainsUniqueListOfCastAndCrewTVSeries() {
        let credits = PersonCombinedCredits(
            id: 1,
            cast: [
                ShowCastCredit.movie(.mock(id: 10)),
                ShowCastCredit.movie(.mock(id: 11)),
                ShowCastCredit.tvSeries(.mock(id: 20)),
                ShowCastCredit.tvSeries(.mock(id: 21))
            ],
            crew: [
                ShowCrewCredit.movie(.mock(id: 10)),
                ShowCrewCredit.movie(.mock(id: 12)),
                ShowCrewCredit.movie(.mock(id: 13)),
                ShowCrewCredit.tvSeries(.mock(id: 20)),
                ShowCrewCredit.tvSeries(.mock(id: 22)),
                ShowCrewCredit.tvSeries(.mock(id: 23))
            ]
        )

        let expectedAllShows: [Show] = [
            .movie(.mock(id: 10)),
            .movie(.mock(id: 11)),
            .tvSeries(.mock(id: 20)),
            .tvSeries(.mock(id: 21)),
            .movie(.mock(id: 12)),
            .movie(.mock(id: 13)),
            .tvSeries(.mock(id: 22)),
            .tvSeries(.mock(id: 23))
        ]

        #expect(credits.allShows.count == expectedAllShows.count)

        // Verify each show
        for (index, show) in credits.allShows.enumerated() {
            let expected = expectedAllShows[index]
            #expect(show.id == expected.id)
        }
    }

    /// TMDb numbers movies and TV series separately: Steven Spielberg has crew
    /// credits on movie 873 and TV series 873 (#556).
    @Test("allShows keeps a movie and a TV series that share an ID")
    func allShowsKeepsMovieAndTVSeriesSharingAnID() {
        let credits = PersonCombinedCredits(
            id: 488,
            cast: [.tvSeries(.mock(id: 873))],
            crew: [.movie(.mock(id: 873)), .movie(.mock(id: 873)), .tvSeries(.mock(id: 873))]
        )

        let shows = credits.allShows

        #expect(shows.count == 2)
        #expect(shows.map(\.id) == [873, 873])
        #expect(shows.map(\.mediaType) == [.tvSeries, .movie])
    }

    /// Before this, one foreign `media_type` anywhere in either array failed
    /// `people.combinedCredits(forPerson:)` wholesale.
    @Test(
        "JSON decoding skips credits with an unmodelled media type and counts them",
        .tags(.decoding)
    )
    func decodeSkipsCreditsWithUnmodelledMediaType() throws {
        let json = """
        {
          "id": 287,
          "cast": [
            {
              "id": 1,
              "title": "A Movie",
              "original_title": "A Movie",
              "original_language": "en",
              "overview": "An overview.",
              "genre_ids": [],
              "character": "Someone",
              "credit_id": "525333fb19c295794002c720",
              "order": 0,
              "media_type": "movie"
            },
            {"id": 2, "name": "A Future Thing", "media_type": "podcast"}
          ],
          "crew": [
            {"id": 3, "name": "Another Future Thing", "media_type": "hologram"}
          ]
        }
        """

        let result = try JSONDecoder.theMovieDatabase.decode(
            PersonCombinedCredits.self, from: Data(json.utf8)
        )

        #expect(result.cast.count == 1)
        #expect(result.crew.isEmpty)
        #expect(result.droppedItemCount == 2)
    }

    @Test(
        "JSON decoding throws when a credit is malformed for any other reason",
        .tags(.decoding)
    )
    func decodeThrowsWhenCreditIsMalformed() {
        let json = """
        {
          "id": 287,
          "cast": [
            {
              "id": "not-an-int",
              "title": "A Movie",
              "original_title": "A Movie",
              "original_language": "en",
              "overview": "An overview.",
              "genre_ids": [],
              "character": "Someone",
              "credit_id": "525333fb19c295794002c720",
              "order": 0,
              "media_type": "movie"
            }
          ],
          "crew": []
        }
        """

        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder.theMovieDatabase.decode(
                PersonCombinedCredits.self, from: Data(json.utf8)
            )
        }
    }

    private let personCombinedCredits = PersonCombinedCredits(
        id: 287,
        cast: [
            ShowCastCredit.tvSeries(
                TVSeriesCastCredit(
                    id: 54,
                    name: "Growing Pains",
                    originalName: "Growing Pains",
                    originalLanguage: "en",
                    // swiftlint:disable:next line_length
                    overview: "Growing Pains is an American television sitcom about an affluent family, residing in Huntington, Long Island, New York, with a working mother and a stay-at-home psychiatrist father raising three children together, which aired on ABC from September 24, 1985, to April 25, 1992.",
                    genreIDs: [35],
                    firstAirDate: DateFormatter.theMovieDatabase.date(from: "1985-09-24"),
                    originCountries: ["US"],
                    posterPath: URL(string: "/eKyeUFwjc0LhPSp129IHpXniJVR.jpg"),
                    backdropPath: URL(string: "/xYpXcp7S8pStWihcksTQQue3jlV.jpg"),
                    popularity: 2.883124,
                    voteAverage: 6.2,
                    voteCount: 25,
                    isAdultOnly: nil,
                    episodeCount: 2,
                    character: "",
                    creditID: "525333fb19c295794002c720"
                )
            ),
            ShowCastCredit.movie(
                MovieCastCredit(
                    id: 109_091,
                    title: "The Counselor",
                    originalTitle: "The Counselor",
                    originalLanguage: "en",
                    // swiftlint:disable:next line_length
                    overview: "A rich and successful lawyer named Counselor is about to get married to his fiancée but soon meets up with the middle-man known as Westray who tells him his drug trafficking plan has taken a horrible twist and now he must protect himself and his soon bride-to-be lover as the truth of the drug business uncovers and targets become chosen.",
                    genreIDs: [80, 18, 53],
                    releaseDate: DateFormatter.theMovieDatabase.date(from: "2013-10-25"),
                    posterPath: URL(string: "/uxp6rHVBzUqZCyTaUI8xzUP5sOf.jpg"),
                    backdropPath: URL(string: "/62xHmGnxMi0wV40BS3iKnDru0nO.jpg"),
                    popularity: 3.597124,
                    voteAverage: 5,
                    voteCount: 661,
                    hasVideo: false,
                    isAdultOnly: false,
                    character: "Westray",
                    creditID: "52fe4aaac3a36847f81db47d",
                    order: 2
                )
            )
        ],
        crew: [
            ShowCrewCredit.tvSeries(
                TVSeriesCrewCredit(
                    id: 69061,
                    name: "The OA",
                    originalName: "The OA",
                    originalLanguage: "en",
                    // swiftlint:disable:next line_length
                    overview: "Prairie Johnson, blind as a child, comes home to the community she grew up in with her sight restored. Some hail her a miracle, others a dangerous mystery, but Prairie won't talk with the FBI or her parents about the seven years she went missing.",
                    genreIDs: [18, 9648, 10765],
                    firstAirDate: DateFormatter.theMovieDatabase.date(from: "2016-12-16"),
                    originCountries: [],
                    posterPath: URL(string: "/ppSiYu2D0nw6KNF0kf5lKDxOGRR.jpg"),
                    backdropPath: URL(string: "/k9kPIikcQBzl93nSyXUfqc74J9S.jpg"),
                    popularity: 6.990147,
                    voteAverage: 7.3,
                    voteCount: 121,
                    isAdultOnly: nil,
                    episodeCount: 8,
                    job: "Executive Producer",
                    department: "Production",
                    creditID: "58cf92ae9251415a7d0339c3"
                )
            ),
            ShowCrewCredit.movie(
                MovieCrewCredit(
                    id: 174_349,
                    title: "Big Men",
                    originalTitle: "Big Men",
                    originalLanguage: "en",
                    // swiftlint:disable:next line_length
                    overview: "For her latest industrial exposé, Rachel Boynton (Our Brand Is Crisis) gained unprecedented access to Africa's oil companies. The result is a gripping account of the costly personal tolls levied when American corporate interests pursue oil in places like Ghana and the Niger River Delta. Executive produced by Steven Shainberg and Brad Pitt, Big Men investigates the caustic blend of ambition, corruption and greed that threatens to exacerbate Africa's resource curse.",
                    genreIDs: [99],
                    releaseDate: DateFormatter.theMovieDatabase.date(from: "2014-03-14"),
                    posterPath: URL(string: "/q5uKDMl1PXIeMoD10CTbXST7XoN.jpg"),
                    backdropPath: URL(string: "/ieWzXfEx3AU9QANrGkbqeXgLeNH.jpg"),
                    popularity: 1.214663,
                    voteAverage: 6.4,
                    voteCount: 7,
                    hasVideo: false,
                    isAdultOnly: false,
                    job: "Executive Producer",
                    department: "Production",
                    creditID: "52fe4d49c3a36847f8258cf3"
                )
            )
        ]
    )

}
