//
//  TVEpisodeService.swift
//  TMDb
//
//  Copyright © 2026 Adam Young.
//

// swiftlint:disable file_length

import Foundation

///
/// Provides an interface for obtaining TV episodes from TMDb.
///
/// - Important: Conforming to this protocol outside `TMDbTesting` is not
///   supported. New requirements may be added to it in a minor release,
///   which would break a conformance of your own. To substitute this service
///   in tests, use `MockTVEpisodeService` from `TMDbTesting`.
///
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public protocol TVEpisodeService: Sendable {

    ///
    /// Returns the primary information about a TV episode.
    ///
    /// [TMDb API - TV Episodes: Details](https://developer.themoviedb.org/reference/tv-episode-details)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - language: ISO 639-1 language code to display results in. Defaults to the client's configured default
    /// language.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: An episode of the matching TV series.
    ///
    func details(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        language: String?
    ) async throws(TMDbError) -> TVEpisode

    ///
    /// Returns the primary information about a TV episode with
    /// appended data.
    ///
    /// [TMDb API - TV Episodes: Details](https://developer.themoviedb.org/reference/tv-episode-details)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number.
    ///    - seasonNumber: The season number.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - appending: The additional data to append.
    ///    - language: ISO 639-1 language code to display results
    ///     in. Defaults to the client's configured default
    ///     language.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The matching TV episode with appended data.
    ///
    func details(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        appending: TVEpisodeAppendOption,
        language: String?
    ) async throws(TMDbError) -> TVEpisodeDetailsResponse

    ///
    /// Returns the cast and crew of a TV episode.
    ///
    /// [TMDb API - TV Episode: Credits](https://developer.themoviedb.org/reference/tv-episode-credits)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - language: ISO 639-1 language code to display results in. Defaults to the client's configured default
    /// language.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Credits for the matching TV episode.
    ///
    func credits(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        language: String?
    ) async throws(TMDbError) -> ShowCredits

    ///
    /// Returns the images that belong to a TV episode.
    ///
    /// [TMDb API - TV Episode: Images](https://developer.themoviedb.org/reference/tv-episode-images)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - filter: Image filter.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of images for the matching TV episode.
    ///
    func images(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        filter: TVEpisodeImageFilter?
    ) async throws(TMDbError) -> TVEpisodeImageCollection

    ///
    /// Returns the videos that belong to a TV series episode.
    ///
    /// [TMDb API - TV Episode: Videos](https://developer.themoviedb.org/reference/tv-episode-videos)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - filter: Video filter.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of videos for the matching TV episode.
    ///
    func videos(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        filter: TVEpisodeVideoFilter?
    ) async throws(TMDbError) -> VideoCollection

    ///
    /// Returns the user's account states for a TV episode.
    ///
    /// The result holds the user's rating for the episode.
    ///
    /// [TMDb API - TV Episode: Account
    /// States](https://developer.themoviedb.org/reference/tv-episode-account-states)
    ///
    /// - Parameters:
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///   - session: The session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The user's account states for the TV episode.
    ///
    func accountStates(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        session: Session
    ) async throws(TMDbError) -> TVEpisodeAccountStates

    ///
    /// Adds a rating for a TV episode.
    ///
    /// [TMDb API - TV Episode: Add
    /// Rating](https://developer.themoviedb.org/reference/tv-episode-add-rating)
    ///
    /// - Precondition: `rating` must be between 0.5 and 10.0, in
    ///   increments of 0.5.
    ///
    /// - Parameters:
    ///   - rating: The rating value.
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///   - session: The session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func addRating(
        _ rating: Double,
        toEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Deletes the user's rating for a TV episode.
    ///
    /// [TMDb API - TV Episode: Delete
    /// Rating](https://developer.themoviedb.org/reference/tv-episode-delete-rating)
    ///
    /// - Parameters:
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///   - session: The session.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    func deleteRating(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        session: Session
    ) async throws(TMDbError)

    ///
    /// Adds a rating for a TV episode on behalf of a guest session.
    ///
    /// A guest session is created with
    /// ``AuthenticationService/guestSession()``, and its ratings are read back with
    /// ``GuestSessionService``.
    ///
    /// [TMDb API - TV Episode: Add
    /// Rating](https://developer.themoviedb.org/reference/tv-episode-add-rating)
    ///
    /// - Precondition: `rating` must be between 0.5 and 10.0, in
    ///   increments of 0.5.
    ///
    /// - Parameters:
    ///   - rating: The rating value.
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///   - guestSession: The guest session.
    ///
    /// - Throws: TMDb error ``TMDbError``. ``TMDbError/invalidRating`` if `rating` is out of range, and
    ///   ``TMDbError/badRequest(_:)`` if the guest session's identifier is empty.
    ///
    func addRating(
        _ rating: Double,
        toEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        guestSession: GuestSession
    ) async throws(TMDbError)

    ///
    /// Deletes a guest session's rating for a TV episode.
    ///
    /// [TMDb API - TV Episode: Delete
    /// Rating](https://developer.themoviedb.org/reference/tv-episode-delete-rating)
    ///
    /// - Parameters:
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///   - guestSession: The guest session.
    ///
    /// - Throws: TMDb error ``TMDbError``. ``TMDbError/badRequest(_:)`` if the guest session's identifier is
    ///   empty.
    ///
    func deleteRating(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        guestSession: GuestSession
    ) async throws(TMDbError)

    ///
    /// Returns a collection of external links for a TV episode.
    ///
    /// [TMDb API - TV Episode: External
    /// IDs](https://developer.themoviedb.org/reference/tv-episode-external-ids)
    ///
    /// - Parameters:
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of external links for the TV
    ///   episode.
    ///
    func externalLinks(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError) -> TVEpisodeExternalLinksCollection

    ///
    /// Returns translations for a TV episode.
    ///
    /// [TMDb API - TV Episode:
    /// Translations](https://developer.themoviedb.org/reference/tv-episode-translations)
    ///
    /// - Parameters:
    ///   - episodeNumber: The episode number of a TV series.
    ///   - seasonNumber: The season number of a TV series.
    ///   - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of translations for the TV episode.
    ///
    func translations(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError)
        -> TranslationCollection<TVEpisodeTranslationData>

    ///
    /// Returns change history for a TV episode.
    ///
    /// [TMDb API - TV Episode:
    /// Changes](https://developer.themoviedb.org/reference/tv-episode-changes-by-id)
    ///
    /// - Parameters:
    ///   - episodeID: The identifier of the TV episode.
    ///   - startDate: The start date for changes. Interpreted as its GMT calendar day.
    ///   - endDate: The end date for changes. Interpreted as its GMT calendar day.
    ///   - page: The page of results to return.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of changes for the TV episode.
    ///
    func changes(
        forEpisode episodeID: Int,
        startDate: Date?,
        endDate: Date?,
        page: Int?
    ) async throws(TMDbError) -> ChangeCollection

}

public extension TVEpisodeService {

    ///
    /// Returns the primary information about a TV episode.
    ///
    /// [TMDb API - TV Episodes: Details](https://developer.themoviedb.org/reference/tv-episode-details)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: An episode of the matching TV series.
    ///
    /// - Note: This convenience omits `language` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func details(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError) -> TVEpisode {
        try await details(
            forEpisode: episodeNumber,
            inSeason: seasonNumber,
            inTVSeries: tvSeriesID,
            language: nil
        )
    }

    ///
    /// Returns the primary information about a TV episode with
    /// appended data.
    ///
    /// [TMDb API - TV Episodes: Details](https://developer.themoviedb.org/reference/tv-episode-details)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number.
    ///    - seasonNumber: The season number.
    ///    - tvSeriesID: The identifier of the TV series.
    ///    - appending: The additional data to append.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: The matching TV episode with appended data.
    ///
    /// - Note: This convenience omits `language` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func details(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID,
        appending: TVEpisodeAppendOption
    ) async throws(TMDbError) -> TVEpisodeDetailsResponse {
        try await details(
            forEpisode: episodeNumber,
            inSeason: seasonNumber,
            inTVSeries: tvSeriesID,
            appending: appending,
            language: nil
        )
    }

    ///
    /// Returns the cast and crew of a TV episode.
    ///
    /// [TMDb API - TV Episode: Credits](https://developer.themoviedb.org/reference/tv-episode-credits)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: Credits for the matching TV episode.
    ///
    /// - Note: This convenience omits `language` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func credits(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError) -> ShowCredits {
        try await credits(
            forEpisode: episodeNumber,
            inSeason: seasonNumber,
            inTVSeries: tvSeriesID,
            language: nil
        )
    }

    ///
    /// Returns the images that belong to a TV episode.
    ///
    /// [TMDb API - TV Episode: Images](https://developer.themoviedb.org/reference/tv-episode-images)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of images for the matching TV episode.
    ///
    /// - Note: This convenience omits `filter` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func images(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError) -> TVEpisodeImageCollection {
        try await images(
            forEpisode: episodeNumber,
            inSeason: seasonNumber,
            inTVSeries: tvSeriesID,
            filter: nil
        )
    }

    ///
    /// Returns the videos that belong to a TV series episode.
    ///
    /// [TMDb API - TV Episode: Videos](https://developer.themoviedb.org/reference/tv-episode-videos)
    ///
    /// - Parameters:
    ///    - episodeNumber: The episode number of a TV series.
    ///    - seasonNumber: The season number of a TV series.
    ///    - tvSeriesID: The identifier of the TV series.
    ///
    /// - Throws: TMDb error ``TMDbError``.
    ///
    /// - Returns: A collection of videos for the matching TV episode.
    ///
    /// - Note: This convenience omits `filter` rather than defaulting it, so
    /// that its signature stays distinct from the requirement it forwards to. A
    /// defaulted overload would instead become that requirement's default
    /// implementation.
    ///
    func videos(
        forEpisode episodeNumber: Int,
        inSeason seasonNumber: Int,
        inTVSeries tvSeriesID: TVSeries.ID
    ) async throws(TMDbError) -> VideoCollection {
        try await videos(
            forEpisode: episodeNumber,
            inSeason: seasonNumber,
            inTVSeries: tvSeriesID,
            filter: nil
        )
    }
}
