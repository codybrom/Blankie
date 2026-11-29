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
    @MainActor private static var editButton: CPBarButton?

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
      editButton = nil
      HomeCarLayout.reset()
      updateTemplate(template)
      return template
    }

    /// Rebuilds every row on the next update and drops HomeView's toolbar, for a host
    /// change (HomeView to car).
    @MainActor
    static func resetRows(of template: CPListTemplate) {
      updater = CarPlayListUpdater()
      editButton = nil
      HomeCarLayout.reset()
      template.clearTrailingBarButtonsInCar()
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
      if hasMiniPlayer, let favorites = favoritesSection() {
        updater.apply([favorites], to: template)
        return
      }

      if isHomeView { updateBarButtons(of: template) }

      var sections: [CarPlaySection] = []
      if let nowPlaying = nowPlayingSection() { sections.append(nowPlaying) }
      if let favorites = favoritesSection() { sections.append(favorites) }
      updater.apply(sections, to: template)
    }

    /// Starred presets and sounds in their starred order: tiles on HomeView, rows in a car.
    @MainActor
    private static func favoritesSection() -> CarPlaySection? {
      let tokens = GlobalSettings.shared.starredItems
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

    /// Edit sounds and Sleep Timer in the toolbar. HomeView ignores the Now Playing
    /// buttons that carry these in the car, so Home has them too. The buttons are set
    /// once, and Edit sounds is enabled only while a preset is live: HomeView crashes
    /// when a redraw looks up a toolbar button the template no longer has.
    @MainActor
    private static func updateBarButtons(of template: CPListTemplate) {
      let editsPreset = editsLivePreset
      if let editButton {
        if editButton.isEnabled != editsPreset { editButton.isEnabled = editsPreset }
        return
      }

      let edit = CPBarButton(image: .homeViewToolbarSymbol("slider.horizontal.3")) { _ in
        Task { @MainActor in
          guard editsLivePreset else { return }
          CarPlayInterfaceController.shared.showEditSoundsInterface()
        }
      }
      edit.isEnabled = editsPreset
      let timer = CPBarButton(image: .homeViewToolbarSymbol("timer")) { _ in
        Task { @MainActor in CarPlayInterfaceController.shared.showTimerOptions() }
      }
      editButton = edit
      template.setTrailingBarButtonsOnce([edit, timer])
    }

    /// Whether a preset (not Quick Mix or a single sound) is live, so it can be edited.
    @MainActor
    private static var editsLivePreset: Bool {
      AudioManager.shared.singleSound == nil && !AudioManager.shared.isQuickMix
        && PresetManager.shared.currentPreset != nil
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
