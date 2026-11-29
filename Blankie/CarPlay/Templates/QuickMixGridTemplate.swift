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
    /// The car's Quick Mix grid. HomeView drops the connection when a grid button's
    /// image changes, so it gets QuickMixShelfTemplate, and the grid needs proof of a car.
    static func createTemplate(_: CarOnly) -> CPGridTemplate {
      let gridButtons = createGridButtons()

      let template = CPGridTemplate(
        title: String(localized: "Quick Mix"),
        gridButtons: gridButtons
      )

      template.tabImage = UIImage(systemName: "square.grid.2x2")

      return template
    }

    /// The tiles on screen, in order: the sound each plays and what it shows.
    @MainActor private static var shownButtons: [(fileName: String, state: String)] = []

    static func updateTemplate(_ template: CPGridTemplate, _: CarOnly) {
      guard !AudioManager.shared.sounds.isEmpty else {
        Logger.carPlay.debug("QuickMixGridTemplate: No sounds loaded yet")
        return
      }

      // Any change replaces the buttons. CarPlay (iOS 27.2) takes an in-place
      // `updateImage` but doesn't redraw the tile, so a playing sound never lights up.
      let sounds = quickMixSounds()
      let states = sounds.map { (fileName: $0.fileName, state: buttonState($0)) }
      guard
        states.map(\.fileName) != shownButtons.map(\.fileName)
          || states.map(\.state) != shownButtons.map(\.state)
      else { return }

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
      let sounds = quickMixSounds()
      shownButtons = sounds.map { (fileName: $0.fileName, state: buttonState($0)) }
      return sounds.map(createGridButton)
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
