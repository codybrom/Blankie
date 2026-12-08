//
//  AudioSessionManager.swift
//  Blankie
//
//  Created by Cody Bromley on 12/30/24.
//

import os

#if os(iOS) || os(visionOS)
  import AVFoundation
  import SwiftUI

  final class AudioSessionManager {
    static let shared = AudioSessionManager()

    private let setCategory:
      (
        AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.RouteSharingPolicy,
        AVAudioSession.CategoryOptions
      ) throws -> Void
    private let setActive: (Bool, AVAudioSession.SetActiveOptions) throws -> Void

    init(
      setCategory:
        @escaping (
          AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.RouteSharingPolicy,
          AVAudioSession.CategoryOptions
        ) throws -> Void = { category, mode, policy, options in
          let session = AVAudioSession.sharedInstance()
          try session.setCategory(category, mode: mode, policy: policy, options: options)
          // A Now Playing app's default since iOS 17, stated so a lost route always
          // interrupts (the route-change handler pauses too).
          try? session.setPrefersInterruptionOnRouteDisconnect(true)
        },
      setActive: @escaping (Bool, AVAudioSession.SetActiveOptions) throws -> Void = {
        active, options in
        let session = AVAudioSession.sharedInstance()
        // Deactivating never gates playback, so iOS 27 does it off the calling thread.
        if !active, #available(iOS 27.0, visionOS 27.0, *) {
          session.deactivate(
            options: options.contains(.notifyOthersOnDeactivation)
              ? .notifyOthersOnDeactivation : []
          ) { _, error in
            if let error {
              Logger.audio.error(
                "AudioSessionManager: Failed to deactivate audio session: \(error, privacy: .public)"
              )
            }
          }
          return
        }
        // Activation stays synchronous: the engine can't start until it's done.
        try session.setActive(active, options: options)
      }
    ) {
      self.setCategory = setCategory
      self.setActive = setActive
    }

    func setupForPlayback(mixWithOthers: Bool, isCarPlayConnected: Bool) {
      do {
        try configure(mixWithOthers: mixWithOthers, isCarPlayConnected: isCarPlayConnected)
        try setActive(true, [])
        Logger.audio.debug(
          "AudioSessionManager: Audio session activated for playback (mixWithOthers: \(mixWithOthers && !isCarPlayConnected), CarPlay: \(isCarPlayConnected))"
        )
      } catch {
        Logger.audio.error(
          "AudioSessionManager: Failed to setup audio session: \(error, privacy: .public)")
      }
    }

    /// Re-applies category/options/mode after a media-services reset, which
    /// wipes the session configuration (Apple requires a full re-set).
    func reapplyConfiguration(mixWithOthers: Bool, isCarPlayConnected: Bool) {
      do {
        // Rebuilding the session is not a playback request. Stay inactive until
        // the user plays again, so an exclusive session cannot silence another app.
        try configure(mixWithOthers: mixWithOthers, isCarPlayConnected: isCarPlayConnected)
      } catch {
        Logger.audio.error(
          "AudioSessionManager: Failed to restore audio configuration: \(error, privacy: .public)")
      }
    }

    /// Mixing plays alongside other apps on the default route. Otherwise Blankie
    /// joins the long-form audio route Music and Podcasts share, which allows no
    /// category options. A car always gets exclusive playback.
    private func configure(mixWithOthers: Bool, isCarPlayConnected: Bool) throws {
      if mixWithOthers && !isCarPlayConnected {
        try setCategory(.playback, .default, .default, [.mixWithOthers])
      } else {
        try setCategory(.playback, .default, .longFormAudio, [])
      }
    }

    func deactivate() {
      do {
        try setActive(false, .notifyOthersOnDeactivation)
        Logger.audio.debug("AudioSessionManager: Audio session deactivated")
      } catch {
        Logger.audio.error(
          "AudioSessionManager: Failed to deactivate audio session: \(error, privacy: .public)")
      }
    }

    func reactivateForForeground(mixWithOthers: Bool, isCarPlayConnected: Bool, isPlaying: Bool) {
      guard isPlaying else {
        Logger.audio.debug("AudioSessionManager: Skipping audio session setup - not playing")
        return
      }

      setupForPlayback(mixWithOthers: mixWithOthers, isCarPlayConnected: isCarPlayConnected)
    }
  }
#endif
