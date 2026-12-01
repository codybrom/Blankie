//
//  NowPlayingSessionModel.swift
//  Blankie
//
//  Created by Cody Bromley on 9/15/26.
//
//  The observable model the OS 27 NowPlaying framework reads: already-resolved
//  state in, framework types out.

#if canImport(NowPlaying)
  import AppIntents
  import Foundation
  import NowPlaying
  import Observation

  @available(iOS 27, macOS 27, visionOS 27, *)
  @Observable
  @MainActor
  final class NowPlayingSessionModel: @MainActor MediaSessionRepresentable {
    /// One session per app. The bundle id keeps it distinct from other apps'.
    let id = (Bundle.main.bundleIdentifier ?? "com.codybrom.blankie") + ".nowplaying"

    var title = ""
    var subtitle: String?
    /// The album line (a running timer, or the sounds under a creator). Its presence
    /// switches the content to music, the only kind that carries one.
    var album: String?
    var contentID = "default"
    var playback: NowPlayingSessionMapping.SessionPlayback = .paused
    var timer: NowPlayingSessionMapping.SessionProgress?
    var loopProgress: NowPlayingSessionMapping.SessionProgress?

    // Artwork is type-erased: a stored `Artwork?` puts a resilient NowPlaying struct
    // in the field layout, which needs framework metadata macOS 26 lacks (XCTest
    // realizes every class at startup). A pointer-sized box defers that to the accessors.
    private var artworkBox: Any?
    var artwork: Artwork? {
      get { artworkBox as? Artwork }
      set { artworkBox = newValue }
    }
    #if os(iOS)
      private var animatedArtworkBox: Any?
      var animatedArtwork: AnimatedArtwork? {
        get { animatedArtworkBox as? AnimatedArtwork }
        set { animatedArtworkBox = newValue }
      }
    #endif
    var entityIdentifiers: [EntityIdentifier] = []
    var handlers: RemoteCommandHandlers?
    var navigationEnabled = false

    var content: (any MediaContentRepresentable)? {
      var content = makeContent()
      content.appEntityIdentifiers = entityIdentifiers
      return content
    }

    var playbackSnapshot: MediaPlaybackSnapshot? {
      let state: MediaPlaybackSnapshot.PlaybackState =
        switch playback {
        case .playing: .playing()
        case .paused: .paused
        case .interrupted: .interrupted
        }
      guard let progress = timer ?? loopProgress else { return MediaPlaybackSnapshot(state: state) }
      return MediaPlaybackSnapshot(
        state: state, elapsedTime: progress.elapsed, timestamp: progress.timestamp)
    }

    /// The remote commands the session offers. Navigation is enabled only when
    /// there's somewhere to go.
    var commands: [MediaCommand] {
      guard let handlers else { return [] }
      var commands: [MediaCommand] = [
        .play { handlers.play() },
        .pause { handlers.pause() },
        // Some remotes send stop rather than pause.
        .stop { handlers.pause() },
        .togglePlayPause { handlers.togglePlayPause() },
        .next { _ = handlers.next() }.enabled(navigationEnabled),
        .previous { _ = handlers.previous() }.enabled(navigationEnabled),
      ]
      if let favoriteCommand { commands.append(favoriteCommand) }
      return commands
    }

    /// The system Favorite (on the Lock Screen's Now Playing) for the current single
    /// sound or preset. Quick Mix can't be favorited. Reads the live star, so starring
    /// anywhere refreshes it.
    private var favoriteCommand: MediaCommand? {
      let audio = AudioManager.shared
      guard !audio.isQuickMix, let token = audio.currentFavoriteToken else { return nil }
      let isStarred = GlobalSettings.shared.isStarred(token)
      return .feedback(
        title: String(localized: "Favorite"), status: isStarred ? .positive : .neutral
      ) { status in
        if GlobalSettings.shared.isStarred(token) != (status == .positive) {
          GlobalSettings.shared.toggleStarred(token)
        }
      }
    }

    private func makeContent() -> any MediaContentRepresentable {
      let id = NowPlayingSessionMapping.contentID(
        contentID, timerDuration: timer?.duration, loopDuration: loopProgress?.duration)
      if let album {
        // GenericContent has no album field, so a timer or sound line needs music.
        #if os(iOS)
          if let artwork, let animatedArtwork {
            return MusicContent(
              id: id, songTitle: title, artistName: subtitle ?? "", albumName: album,
              type: .audio, duration: mediaDuration, artwork: artwork,
              animatedArtwork: animatedArtwork)
          }
        #endif
        return MusicContent(
          id: id, songTitle: title, artistName: subtitle ?? "", albumName: album, type: .audio,
          duration: mediaDuration, artwork: artwork)
      }
      #if os(iOS)
        if let artwork, let animatedArtwork {
          return GenericContent(
            id: id, title: title, subtitle: subtitle, type: .audio,
            duration: mediaDuration, artwork: artwork, animatedArtwork: animatedArtwork)
        }
      #endif
      return GenericContent(
        id: id, title: title, subtitle: subtitle, type: .audio,
        duration: mediaDuration, artwork: artwork)
    }

    private var mediaDuration: MediaDuration {
      switch NowPlayingSessionMapping.duration(timer: timer, loop: loopProgress) {
      case .continuous: .continuous
      case .finite(let seconds): .finite(seconds)
      }
    }
  }
#endif
