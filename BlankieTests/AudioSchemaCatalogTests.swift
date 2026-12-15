//
//  AudioSchemaCatalogTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 11/28/26.
//
//  What Siri's audio intents can find and play: which mixes are offered, and the sounds a
//  saved request can no longer start.
//

#if canImport(MediaIntents)
  import Foundation
  import Testing

  @testable import Blankie

  @Suite(.serialized) @MainActor final class AudioSchemaCatalogTests {
    private let audioManager = AudioManager.shared
    private let originalSounds: [Sound]
    nonisolated private static let testName = "test-schema-rain"

    init() {
      originalSounds = audioManager.sounds
    }

    isolated deinit {
      audioManager.sounds = originalSounds
      SoundCustomizationManager.shared.removeCustomization(for: Self.testName)
    }

    // MARK: - Mixes

    /// Quick Mix starts empty from outside the app, so asking Siri for it would only pause.
    @Test func quickMixIsNotOfferedAsAPlaylist() {
      guard #available(iOS 27, macOS 27, visionOS 27, *) else { return }
      let quickMix = PlayableItem.quickMix.token

      #expect(AudioSchemaCatalog.playlist(token: quickMix) == nil)
      #expect(!AudioSchemaCatalog.allPlaylists().contains { $0.id == quickMix })
    }

    // MARK: - Sounds

    @Test func soundThatPlaysAloneKeepsItsToken() throws {
      guard #available(iOS 27, macOS 27, visionOS 27, *) else { return }
      let rain = TestSound(fileName: Self.testName)
      audioManager.sounds = [rain]
      let item = BlankieAudioItem.ambientSound(AmbientSoundEntity(sound: rain))

      #expect(
        try AudioSchemaCatalog.playableToken(for: item)
          == PlayableItem.single(fileName: Self.testName).token)
    }

    /// A saved request can outlive the setting that hides its sound from Siri.
    @Test func soundSetToPresetUseOnlyIsRefused() {
      guard #available(iOS 27, macOS 27, visionOS 27, *) else { return }
      let rain = TestSound(fileName: Self.testName)
      audioManager.sounds = [rain]
      let item = BlankieAudioItem.ambientSound(AmbientSoundEntity(sound: rain))
      SoundCustomizationManager.shared.setPresetUseOnly(true, for: Self.testName)

      #expect(throws: BlankieIntentError.self) {
        try AudioSchemaCatalog.playableToken(for: item)
      }
    }
  }
#endif
