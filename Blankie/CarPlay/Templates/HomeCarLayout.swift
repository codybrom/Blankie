//
//  HomeCarLayout.swift
//  Blankie
//
//  Created by Cody Bromley on 11/28/26.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  /// Home's favorites as a shelf of artwork tiles. A car shows only this, since its
  /// mini player shows what's playing. HomeView puts its Now Playing row above it.
  @MainActor
  enum HomeCarLayout {
    private static var favoritesRow: CPListImageRowItem?
    private static var favoritesKey: String?

    static func reset() {
      favoritesRow = nil
      favoritesKey = nil
    }

    // MARK: - Favorites

    private enum Favorite {
      case sound(Sound)
      case preset(Preset)
    }

    /// Favorites as one row of tiles. The elements update in place while the
    /// starred list holds, and the section rebuilds when it changes.
    static func favoritesSection(tokens: [String]) -> CarPlaySection? {
      let presets = PresetManager.shared.presets
      let favorites: [(token: String, item: Favorite)] = tokens.compactMap { token in
        switch PlayableItem(token: token) {
        case .single(let fileName):
          return AudioManager.shared.sound(fileName: fileName).map { (token, .sound($0)) }
        case .allSounds:
          return presets.first(where: { $0.isDefault }).map { (token, .preset($0)) }
        case .preset(let id):
          return presets.first(where: { $0.id == id }).map { (token, .preset($0)) }
        case .quickMix, .none:
          return nil
        }
      }
      guard !favorites.isEmpty else {
        favoritesRow = nil
        favoritesKey = nil
        return nil
      }

      let resolvedTokens = favorites.map(\.token)
      let key =
        favorites.map { favorite in
          switch favorite.item {
          case .sound(let sound):
            "\(favorite.token)|\(sound.localizedTitle)|\(sound.systemIconName)|\(isActive(favorite.item))|\(CarPlayArtwork.tintKey)"
          case .preset(let preset):
            "\(favorite.token)|\(preset.displayName)|\(PresetListTemplate.artworkKey(for: preset))|\(isActive(favorite.item))"
          }
        }.joined(separator: "\n") + "|\(AudioManager.shared.isGloballyPlaying)"

      let row: CPListImageRowItem
      if let existing = favoritesRow {
        row = existing
        if key != favoritesKey { row.elements = favorites.map { element(for: $0.item) } }
      } else {
        row = CPListImageRowItem(
          text: nil, imageGridElements: favorites.map { element(for: $0.item) },
          allowsMultipleLines: true)
        favoritesRow = row
      }
      favoritesKey = key

      row.listImageRowHandler = { _, index, completion in
        Task { @MainActor in
          if resolvedTokens.indices.contains(index) { play(token: resolvedTokens[index]) }
          completion()
        }
      }

      return CarPlaySection(
        header: String(localized: "Favorites"),
        customItem: ("favorites:" + resolvedTokens.joined(separator: ","), row))
    }

    private static func isActive(_ favorite: Favorite) -> Bool {
      switch favorite {
      case .sound(let sound): AudioManager.shared.singleSound?.id == sound.id
      case .preset(let preset):
        AudioManager.shared.singleSound == nil && !AudioManager.shared.isQuickMix
          && PresetManager.shared.currentPreset?.id == preset.id
      }
    }

    /// A tile: the artwork (sounds circular, presets rounded) with the name under it,
    /// and a waveform beside the name while it plays.
    private static func element(for favorite: Favorite) -> CPListImageRowItemImageGridElement {
      // HomeView reports the car's tile size but draws tiles larger on a 2x panel.
      let size =
        CarPlayInterfaceController.shared.isHomeView
        ? CarPlayArtwork.gridIconSize : CPListImageRowItemImageGridElement.maximumImageSize
      let active = isActive(favorite)
      let symbol = active && AudioManager.shared.isGloballyPlaying ? "waveform" : nil
      let element: CPListImageRowItemImageGridElement
      switch favorite {
      case .sound(let sound):
        element = CPListImageRowItemImageGridElement(
          image: CarPlayArtwork.soundIcon(for: sound, highlighted: active, size: size),
          imageShape: .circular, title: sound.localizedTitle, accessorySymbolName: symbol)
        element.accessibilityLabel = sound.localizedTitle
      case .preset(let preset):
        element = CPListImageRowItemImageGridElement(
          image: PresetListTemplate.artwork(for: preset, size: size) ?? UIImage(),
          imageShape: .roundedRectangle, title: preset.displayName, accessorySymbolName: symbol)
        element.accessibilityLabel = preset.displayName
      }
      element.playbackConfiguration = CarPlayArtwork.playbackConfiguration(
        alreadyPlaying: symbol != nil)
      return element
    }

    /// Plays a tile, resolved by token since the tiles may predate a change.
    private static func play(token: String) {
      switch PlayableItem(token: token) {
      case .single(let fileName):
        if let sound = AudioManager.shared.sound(fileName: fileName) {
          SoundsListTemplate.playSingleSound(sound)
        }
      case .allSounds:
        if let preset = PresetManager.shared.presets.first(where: { $0.isDefault }) {
          PresetListTemplate.playPresetFromCar(id: preset.id) {}
        }
      case .preset(let id):
        PresetListTemplate.playPresetFromCar(id: id) {}
      case .quickMix, .none:
        break
      }
    }
  }

#endif
