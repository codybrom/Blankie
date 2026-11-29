//
// HomeListTemplate.swift
// Blankie
//
// Created by Cody Bromley on 6/12/26.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  /// CarPlay landing tab: favorites (rows in a car, tiles on HomeView), under the live
  /// mix (or the most recent preset) where the host has no mini player to show it.
  enum HomeListTemplate {
    @MainActor private static var updater = CarPlayListUpdater()
    @MainActor private static var showsEditButton: Bool?

    @MainActor
    static func createTemplate() -> CPListTemplate {
      let template = CPListTemplate(
        title: String(
          localized: "carplay.tab.home", defaultValue: "Home",
          comment: "CarPlay landing-tab title for the home/main screen of the app"),
        sections: [])
      template.tabImage = UIImage(systemName: "house.fill")
      template.emptyViewTitleVariants = [String(localized: "Not Playing")]
      template.emptyViewSubtitleVariants = [
        String(localized: "Pick a preset or sound to get started")
      ]

      updater = CarPlayListUpdater()
      showsEditButton = nil
      HomeCarLayout.reset()
      updateTemplate(template)
      return template
    }

    @MainActor
    static func updateTemplate(_ template: CPListTemplate) {
      // Empty while presets load, which shows the system spinner.
      let isLoading = PresetManager.shared.isLoading
      template.showsSpinnerWhileEmpty = isLoading
      guard !isLoading else {
        updater.apply([], to: template)
        return
      }

      // A car on iOS 27 shows what's playing in its own mini player, so Home there is
      // just favorites. HomeView and older cars have none, so they add a Now Playing
      // row, as does a car with nothing starred (rather than an empty tab).
      let isHomeView = CarPlayInterfaceController.shared.isHomeView
      var hasMiniPlayer = false
      if #available(iOS 27.0, *) { hasMiniPlayer = !isHomeView }
      if hasMiniPlayer, let favorites = favoritesSection(tokens: GlobalSettings.shared.starredItems)
      {
        updater.apply([favorites], to: template)
        return
      }

      if isHomeView { updateBarButtons(of: template) }

      var sections: [CarPlaySection] = []
      if let nowPlaying = nowPlayingSection() { sections.append(nowPlaying) }
      if let favorites = favoritesSection(tokens: favoriteTokens()) { sections.append(favorites) }
      updater.apply(sections, to: template)
    }

    /// Starred presets and sounds in their starred order: tiles on HomeView, rows in a car.
    @MainActor
    private static func favoritesSection(tokens: [String]) -> CarPlaySection? {
      if CarPlayInterfaceController.shared.isHomeView {
        return HomeCarLayout.favoritesSection(tokens: tokens)
      }
      let presets = PresetManager.shared.presets
      let rows: [CarPlayRow] = tokens.compactMap { token in
        switch PlayableItem(token: token) {
        case .single(let fileName):
          return AudioManager.shared.sound(fileName: fileName).map {
            SoundsListTemplate.soundRow($0, idPrefix: "favorite")
          }
        case .allSounds:
          return presets.first(where: \.isDefault).map {
            PresetListTemplate.presetRow($0, idPrefix: "favorite")
          }
        case .preset(let id):
          return presets.first(where: { $0.id == id }).map {
            PresetListTemplate.presetRow($0, idPrefix: "favorite")
          }
        case .quickMix, .none:
          return nil
        }
      }
      return rows.isEmpty ? nil : CarPlaySection(header: String(localized: "Favorites"), rows: rows)
    }

    /// The current mix (single sound, Quick Mix or a preset), or the most recent preset when
    /// nothing is active. The header reads "Now Playing" while playing, else "Recent".
    @MainActor
    private static func nowPlayingSection() -> CarPlaySection? {
      let header =
        AudioManager.shared.isGloballyPlaying
        ? String(localized: "Now Playing") : String(localized: "Recent")

      let row: CarPlayRow
      if let single = AudioManager.shared.singleSound {
        row = SoundsListTemplate.soundRow(
          single, idPrefix: "current", detailText: single.isCustom ? single.creditedAuthor : nil)
      } else if AudioManager.shared.isQuickMix {
        row = quickMixRow()
      } else if let preset = PresetManager.shared.currentPreset {
        // Show the default mix only when something in it is selected.
        if preset.isDefault, !AudioManager.shared.hasSelectedSounds { return nil }
        row = PresetListTemplate.presetRow(preset, idPrefix: "current")
      } else {
        return nil
      }

      return CarPlaySection(header: header, rows: [row])
    }

    // MARK: - Mix actions

    /// Edit sounds (while a preset is live) and Sleep Timer in the toolbar. HomeView
    /// ignores the Now Playing buttons that carry these in the car, so Home has them too.
    @MainActor
    private static func updateBarButtons(of template: CPListTemplate) {
      let editsPreset =
        AudioManager.shared.singleSound == nil && !AudioManager.shared.isQuickMix
        && PresetManager.shared.currentPreset != nil
      guard editsPreset != showsEditButton else { return }
      showsEditButton = editsPreset

      var buttons: [CPBarButton] = []
      if editsPreset {
        buttons.append(
          CPBarButton(image: UIImage(systemName: "slider.horizontal.3")!) { _ in
            Task { @MainActor in CarPlayInterfaceController.shared.showEditSoundsInterface() }
          })
      }
      buttons.append(
        CPBarButton(image: UIImage(systemName: "timer")!) { _ in
          Task { @MainActor in CarPlayInterfaceController.shared.showTimerOptions() }
        })
      template.trailingNavigationBarButtons = buttons
    }

    /// Starred tokens to show, minus a first one that repeats the current item above.
    @MainActor
    static func favoriteTokens() -> [String] {
      var tokens = GlobalSettings.shared.starredItems
      if let first = tokens.first, first == liveFavoriteToken() { tokens.removeFirst() }
      return tokens
    }

    /// The starred-items token of the item shown under Now Playing or Recent.
    @MainActor
    static func liveFavoriteToken() -> String? {
      if let single = AudioManager.shared.singleSound {
        return PlayableItem.single(fileName: single.fileName).token
      }
      guard !AudioManager.shared.isQuickMix, let preset = PresetManager.shared.currentPreset
      else { return nil }
      // The default mix shows above only when something in it is selected.
      if preset.isDefault {
        return AudioManager.shared.hasSelectedSounds ? GlobalSettings.allSoundsToken : nil
      }
      return preset.id.uuidString
    }

    /// The Quick Mix row. Tapping it resumes a paused mix, or opens Now Playing.
    @MainActor
    private static func quickMixRow() -> CarPlayRow {
      let selected = AudioManager.shared.sounds.filter(\.isSelected)
      return CarPlayRow(
        id: "current:quickMix",
        text: String(localized: "Quick Mix"),
        detailText: selected.isEmpty ? nil : CarPlaySoundNames.list(selected),
        isPlaying: AudioManager.shared.isGloballyPlaying,
        isPlayable: true,
        handler: { completion in
          if CarPlayInterfaceController.shared.isConnected, AudioManager.shared.isQuickMix {
            if AudioManager.shared.isGloballyPlaying {
              CarPlayInterfaceController.shared.showNowPlaying()
            } else {
              AudioManager.shared.setGlobalPlaybackState(true)
              CarPlayInterfaceController.shared.showNowPlayingAfterStarting()
            }
          }
          completion()
        }
      )
    }
  }

#endif
