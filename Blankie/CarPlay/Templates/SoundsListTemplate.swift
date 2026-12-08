//
// SoundsListTemplate.swift
// Blankie
//
// Created by Cody Bromley on 6/7/25.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  enum SoundsListTemplate {
    @MainActor private static var updater = CarPlayListUpdater()

    /// Rebuilds every row on the next update, for a host change (HomeView to car).
    @MainActor
    static func resetRows() {
      updater = CarPlayListUpdater()
    }

    @MainActor
    static func createTemplate() -> CPListTemplate {
      let template = CPListTemplate(
        title: String(localized: "Sounds"),
        sections: []
      )

      template.tabImage = UIImage(systemName: "speaker.wave.2")
      template.showsSpinnerWhileEmpty = true

      updater = CarPlayListUpdater()
      updateTemplate(template)
      return template
    }

    @MainActor
    static func updateTemplate(_ template: CPListTemplate) {
      // Empty while sounds load, which shows the system spinner.
      guard !AudioManager.shared.sounds.isEmpty else {
        Logger.carPlay.debug("SoundsListTemplate: No sounds loaded yet")
        updater.apply([], to: template)
        return
      }

      // Preset-use-only sounds (explicit, or implied by a non-looping one-shot)
      // can't play alone, so they're hidden here as in the app.
      let playableSounds = AudioManager.shared.sounds.filter { !$0.isPresetUseOnly }

      // HomeView sizes rows by section, so one section keeps them all alike there.
      let indexed = CarPlaySoundNames.indexedSections(playableSounds)
      let sections =
        CarPlayInterfaceController.shared.isHomeView
        ? [CarPlaySection(rows: indexed.flatMap(\.sounds).map { soundRow($0) })]
        : indexed.map { section in
          CarPlaySection(
            header: section.indexTitle, indexTitle: section.indexTitle,
            rows: section.sounds.map { soundRow($0) })
        }

      updater.apply(sections, to: template)
    }

    /// A sound row. The starred sounds on Home use it too, with a creator caption.
    @MainActor
    static func soundRow(_ sound: Sound, idPrefix: String = "sound", detailText: String? = nil)
      -> CarPlayRow
    {
      let isCurrent = AudioManager.shared.singleSound?.id == sound.id
      let fileName = sound.fileName
      return CarPlayRow(
        id: "\(idPrefix):\(fileName)",
        text: sound.localizedTitle,
        detailText: detailText,
        imageKey: "\(sound.systemIconName)|\(isCurrent)|\(CarPlayArtwork.tintKey)",
        image: { soundImage(for: sound) },
        isPlaying: isCurrent && AudioManager.shared.isGloballyPlaying,
        isPlayable: true,
        handler: { completion in
          if let sound = AudioManager.shared.sound(fileName: fileName) {
            playSingleSound(sound)
          }
          completion()
        }
      )
    }

    /// The row icon, accent-tinted for the current single sound.
    @MainActor
    static func soundImage(for sound: Sound) -> UIImage {
      CarPlayArtwork.soundIcon(
        for: sound, highlighted: AudioManager.shared.singleSound?.id == sound.id,
        size: CarPlayArtwork.listIconSize)
    }

    /// Plays a sound tapped in CarPlay on its own. A car then gets Now Playing pushed.
    /// HomeView opens it itself, from the row's playback configuration.
    @MainActor
    static func playSingleSound(_ sound: Sound) {
      // The car may have disconnected before this tap ran. Never start on the phone.
      guard CarPlayInterfaceController.shared.isConnected else { return }

      // A stale row can't play a sound that was deleted or became preset-use-only
      // (the same rule the intents follow).
      guard AudioManager.shared.sounds.contains(where: { $0 === sound }), !sound.isPresetUseOnly
      else {
        CarPlayInterfaceController.shared.updateAllTemplates()
        return
      }

      if AudioManager.shared.singleSound?.id != sound.id {
        AudioManager.shared.enterSingleSound(for: sound)
      } else if !AudioManager.shared.isGloballyPlaying {
        AudioManager.shared.setGlobalPlaybackState(true)
      } else {
        // Already playing, so nothing starts and the host won't open Now Playing.
        CarPlayInterfaceController.shared.showNowPlaying()
        return
      }

      CarPlayInterfaceController.shared.updateAllTemplates()
      CarPlayInterfaceController.shared.showNowPlayingAfterStarting()
    }
  }

  extension UIColor {
    /// Tint for CarPlay sound icons: the user's accent color, falling back to system tint.
    static var carPlayIconTint: UIColor {
      if let themeColor = GlobalSettings.shared.customAccentColor {
        return UIColor(themeColor)
      }
      return UIColor.tintColor
    }
  }

#endif
