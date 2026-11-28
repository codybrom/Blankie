//
// QuickMixGridTemplate.swift
// Blankie
//
// Created by Cody Bromley on 6/7/25.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  enum QuickMixGridTemplate {
    static func createTemplate() -> CPGridTemplate {
      let gridButtons = createGridButtons()

      let template = CPGridTemplate(
        title: String(localized: "Quick Mix"),
        gridButtons: gridButtons
      )

      template.tabImage = UIImage(systemName: "square.grid.2x2")

      return template
    }

    /// The buttons on screen, in order, with the sound each plays and what it last showed.
    @MainActor private static var shownButtons:
      [(fileName: String, button: CPGridButton, state: String)] = []

    static func updateTemplate(_ template: CPGridTemplate) {
      guard !AudioManager.shared.sounds.isEmpty else {
        Logger.carPlay.debug("QuickMixGridTemplate: No sounds loaded yet")
        return
      }

      // Same sounds in the same order: keep the buttons and update changed tiles in
      // place. (HomeView 27.2 can't update grid buttons, so it gets QuickMixShelfTemplate.)
      let sounds = quickMixSounds()
      if sounds.map(\.fileName) == shownButtons.map(\.fileName) {
        for (index, sound) in sounds.enumerated() {
          let state = buttonState(sound)
          guard state != shownButtons[index].state else { continue }
          let button = shownButtons[index].button
          button.updateImage(getButtonImage(for: sound, isPlaying: isQuickMixPlaying(sound)))
          button.updateTitleVariants([sound.localizedTitle])
          shownButtons[index].state = state
        }
        return
      }

      template.updateGridButtons(createGridButtons())
    }

    static func quickMixSounds() -> [Sound] {
      CarPlayInterfaceController.shared.quickMixSoundFileNames.compactMap { fileName in
        // Preset-use-only sounds can't play alone, so skip them even when an
        // older saved set lists them.
        AudioManager.shared.sounds.first(where: {
          $0.fileName == fileName && !$0.isPresetUseOnly
        })
      }
    }

    private static func createGridButtons() -> [CPGridButton] {
      shownButtons = quickMixSounds().map {
        (fileName: $0.fileName, button: createGridButton(for: $0), state: buttonState($0))
      }
      return shownButtons.map(\.button)
    }

    private static func buttonState(_ sound: Sound) -> String {
      "\(sound.localizedTitle)|\(sound.systemIconName)|\(isQuickMixPlaying(sound))|\(CarPlayArtwork.tintKey)"
    }

    /// Uses the logical playback state. A sound just toggled off may still be
    /// rendering its fade-out when this refreshes.
    static func isQuickMixPlaying(_ sound: Sound) -> Bool {
      sound.playbackState == .playing && AudioManager.shared.isQuickMix
        && AudioManager.shared.singleSound == nil
    }

    private static func createGridButton(for sound: Sound) -> CPGridButton {
      let fileName = sound.fileName
      return CPGridButton(
        titleVariants: [sound.localizedTitle],
        image: getButtonImage(for: sound, isPlaying: isQuickMixPlaying(sound))
      ) { _ in
        toggleSound(fileName: fileName)
      }
    }

    /// The sound's icon at the grid button size, accent-tinted while it plays.
    private static func getButtonImage(for sound: Sound, isPlaying: Bool) -> UIImage {
      CarPlayArtwork.soundIcon(
        for: sound, highlighted: isPlaying, size: CarPlayArtwork.gridIconSize)
    }

    /// Starts Quick Mix with the sound, or toggles it in a running Quick Mix. HomeView's
    /// tile shelf shares it.
    static func toggleSound(fileName: String) {
      Task { @MainActor in
        // The car may have disconnected before this tap ran. Never start on the phone.
        guard CarPlayInterfaceController.shared.isConnected,
          let sound = AudioManager.shared.sound(fileName: fileName)
        else { return }

        if AudioManager.shared.singleSound != nil {
          AudioManager.shared.exitSingleSoundWithoutResuming()
        }

        if !AudioManager.shared.isQuickMix {
          AudioManager.shared.enterQuickMix(with: [sound])
        } else {
          AudioManager.shared.toggleQuickMixSound(sound)
        }

        CarPlayInterfaceController.shared.updateAllTemplates()

        NotificationCenter.default.post(name: .soundStateChanged, object: sound)
      }
    }
  }

#endif
