//
//  OpenEntityIntents.swift
//  Blankie
//
//  Created by Cody Bromley on 11/29/26.
//

import AppIntents
import os

/// Plays a sound picked in Spotlight, or by Siri when it opens the sound instead of
/// running PlaySoundIntent. Without an open intent, either one only opens Blankie.
struct OpenSoundIntent: OpenIntent {
  static var title: LocalizedStringResource { "Open Sound" }

  @Parameter(title: "Sound")
  var target: SoundEntity

  @MainActor
  func perform() async throws -> some IntentResult {
    Logger.intents.notice("Intents: Opening sound \(target.id, privacy: .public)")
    await AppSetup.ensureManagersReadyForIntents()
    // Saved shortcuts can still name a sound set to play only inside presets.
    if let sound = AudioManager.shared.sound(fileName: target.id), sound.isPresetUseOnly {
      throw BlankieIntentError.presetUseOnly(sound.localizedTitle)
    }
    try await PlayableItemPlayer.play(token: PlayableItem.single(fileName: target.id).token)
    return .result()
  }
}

/// Plays a preset picked in Spotlight, or by Siri when it opens the preset instead of
/// running PlayPresetIntent.
struct OpenPresetIntent: OpenIntent {
  static var title: LocalizedStringResource { "Open Preset" }

  @Parameter(title: "Preset")
  var target: PresetEntity

  @MainActor
  func perform() async throws -> some IntentResult {
    Logger.intents.notice("Intents: Opening preset \(target.id.uuidString, privacy: .public)")
    let token = target.isDefault ? GlobalSettings.allSoundsToken : target.id.uuidString
    try await PlayableItemPlayer.play(token: token)
    return .result()
  }
}
