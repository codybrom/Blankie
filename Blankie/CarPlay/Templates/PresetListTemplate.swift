//
// PresetListTemplate.swift
// Blankie
//
// Created by Cody Bromley on 6/7/25.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  enum PresetListTemplate {
    @MainActor private static var updater = CarPlayListUpdater()

    /// Rebuilds every row on the next update, for a host change (HomeView to car).
    @MainActor
    static func resetRows() {
      updater = CarPlayListUpdater()
    }

    @MainActor
    static func createTemplate() -> CPListTemplate {
      let template = CPListTemplate(
        title: String(localized: "Presets"),
        sections: []
      )

      template.tabImage = UIImage(systemName: "list.bullet")
      template.showsSpinnerWhileEmpty = true

      updater = CarPlayListUpdater()
      updateTemplate(template)
      return template
    }

    @MainActor
    static func updateTemplate(_ template: CPListTemplate) {
      // Empty while presets load, which shows the system spinner.
      guard !PresetManager.shared.isLoading else {
        Logger.carPlay.debug("PresetListTemplate: PresetManager still loading")
        updater.apply([], to: template)
        return
      }

      let customPresets = PresetManager.shared.presets.filter { !$0.isDefault }
      let defaultPreset = PresetManager.shared.presets.first { $0.isDefault }

      // The full browse list: every preset plus All Sounds. Recent and Favorites
      // are on the Home tab, so nothing is deduplicated.
      var sections: [CarPlaySection] = []

      if customPresets.isEmpty {
        // All Sounds, with a note under the header on where presets come from.
        sections.append(
          CarPlaySection(
            header: String(localized: "Presets"),
            headerSubtitle: String(localized: "Create presets in iPhone app"),
            indexTitle: "P",
            rows: defaultPreset.map { [presetRow($0)] } ?? []))
      } else if CarPlayInterfaceController.shared.isHomeView {
        // HomeView sizes rows by section, so one section keeps them all alike.
        let sorted = customPresets.sorted {
          $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let all = (defaultPreset.map { [$0] } ?? []) + sorted
        sections.append(CarPlaySection(rows: all.map { presetRow($0) }))
      } else {
        // All Blankie Sounds stays on top, as in the app. Named presets follow
        // alphabetically.
        if let defaultPreset {
          sections.append(CarPlaySection(rows: [presetRow(defaultPreset)]))
        }
        sections += customPresetSections(customPresets)
      }

      updater.apply(sections, to: template)
    }

    // MARK: - Rows (shared with HomeListTemplate)

    /// A preset row (All Sounds shows its display name). Selecting it applies the preset.
    @MainActor
    static func presetRow(_ preset: Preset, idPrefix: String = "preset") -> CarPlayRow {
      let isActive = isLive(preset.id)
      let presetID = preset.id
      return CarPlayRow(
        id: "\(idPrefix):\(presetID.uuidString)",
        text: preset.displayName,
        detailText: detailText(for: preset),
        imageKey: artworkKey(for: preset),
        image: { listArtwork(for: preset) },
        isPlaying: isActive && AudioManager.shared.isGloballyPlaying,
        isPlayable: true,
        handler: { completion in playPresetFromCar(id: presetID, completion: completion) }
      )
    }

    /// Applies a preset tapped in CarPlay, re-read by id since the row may predate a
    /// phone-side edit or delete. A car then gets Now Playing pushed. HomeView opens
    /// it itself, from the row's playback configuration.
    @MainActor
    static func playPresetFromCar(id: UUID, completion: @escaping () -> Void) {
      defer { completion() }
      // Already playing, so nothing starts and the host won't open Now Playing.
      if isLive(id), AudioManager.shared.isGloballyPlaying {
        CarPlayInterfaceController.shared.showNowPlaying()
        return
      }
      guard CarPlayInterfaceController.shared.isConnected,
        let preset = PresetManager.shared.presets.first(where: { $0.id == id })
      else {
        Logger.carPlay.debug("CarPlay: Dropped a preset tap (car gone or preset deleted)")
        CarPlayInterfaceController.shared.updateAllTemplates()
        return
      }

      do {
        try PresetManager.shared.playPreset(preset)
      } catch {
        Logger.carPlay.error("CarPlay: Error applying preset: \(error, privacy: .public)")
        CarPlayInterfaceController.shared.updateAllTemplates()
        return
      }
      CarPlayInterfaceController.shared.updateAllTemplates()
      CarPlayInterfaceController.shared.showNowPlayingAfterStarting()
    }

    /// Whether the preset is the live mix, not one paused behind a single sound or Quick Mix.
    @MainActor
    private static func isLive(_ id: UUID) -> Bool {
      PresetManager.shared.currentPreset?.id == id && AudioManager.shared.singleSound == nil
        && !AudioManager.shared.isQuickMix
    }

    /// The creator (if any) and the selected sounds.
    @MainActor
    static func detailText(for preset: Preset) -> String {
      var parts: [String] = []
      if let creator = preset.creatorName, !creator.isEmpty {
        parts.append(creator)
      }

      let sounds = preset.soundStates.filter(\.isSelected).compactMap {
        AudioManager.shared.sound(fileName: $0.fileName)
      }
      if !sounds.isEmpty {
        parts.append(CarPlaySoundNames.list(sounds))
      } else if parts.isEmpty {
        return String(localized: "No active sounds")
      }

      return parts.joined(separator: " • ")
    }

    // MARK: - Artwork

    private static func thumbnailData(for preset: Preset) -> Data? {
      let defaults = AppGroupConfiguration.sharedDefaults ?? UserDefaults.standard
      return defaults.data(forKey: "preset_thumb_\(preset.id.uuidString)")
    }

    /// Changes when the cached thumbnail or the fallback art's inputs change.
    @MainActor
    static func artworkKey(for preset: Preset) -> String {
      if let data = thumbnailData(for: preset) {
        // Data's own hash reads only its first bytes, which thumbnails share.
        var hasher = Hasher()
        data.withUnsafeBytes { hasher.combine(bytes: $0) }
        return "thumb|\(preset.id)|\(hasher.finalize())"
      }
      let icons = AudioManager.shared.compositeSoundIcons(for: preset).joined(separator: ",")
      let accent = preset.accentColor ?? GlobalSettings.shared.customAccentColor ?? .accentColor
      return "fallback|\(preset.id)|\(accent.description)|\(icons)"
    }

    /// The preset's artwork at the shared row-image size, whatever size it was cached at.
    @MainActor
    static func listArtwork(for preset: Preset) -> UIImage? {
      let size = CarPlayArtwork.listIconSize
      guard let art = artwork(for: preset, size: size) else { return nil }
      return CarPlayArtwork.squared(art, side: size.width, key: artworkKey(for: preset))
    }

    /// The app's cached thumbnail of custom or animated artwork, else the library's
    /// fallback art at `size` (the list slot by default). Slots bigger than the small
    /// list thumbnail (HomeView's header and tiles) read the full-size widget copy.
    @MainActor
    static func artwork(for preset: Preset, size: CGSize? = nil) -> UIImage? {
      let scale = CarPlayArtwork.renderScale
      let pixels = Int((min(size?.width ?? 0, size?.height ?? 0) * scale).rounded(.up))
      if let data = thumbnailData(for: preset) {
        let thumbnail = UIImage(data: data)
        if let thumbnail, pixels <= Int(max(thumbnail.size.width, thumbnail.size.height)) {
          return thumbnail
        }
        if let url = WidgetArtworkCache.fileURL(for: "preset_thumb_\(preset.id.uuidString)"),
          let large = WidgetArtworkCache.image(at: url, maxPixelSize: pixels)
        {
          return UIImage(cgImage: large, scale: scale, orientation: .up)
        }
        if let thumbnail { return thumbnail }
      }
      return fallbackArtwork(for: preset, side: size.map { min($0.width, $0.height) })
    }

    /// Rasterizes the shared `FallbackArtwork`, matching the preset's library tile.
    @MainActor
    private static func fallbackArtwork(for preset: Preset, side: CGFloat?) -> UIImage? {
      let accent = preset.accentColor ?? GlobalSettings.shared.customAccentColor ?? .accentColor

      let glyph: FallbackArtwork.Glyph
      let glyphFraction: CGFloat
      if preset.isDefault {
        glyph = .brand
        glyphFraction = 0.5
      } else {
        let icons = AudioManager.shared.compositeSoundIcons(for: preset)
        glyph = icons.isEmpty ? .symbol("music.note") : .composite(icons)
        glyphFraction = 0.44
      }

      let view = FallbackArtwork(
        glyph: glyph,
        accent: accent,
        size: side ?? CarPlayArtwork.listIconSize.width,
        cornerRadius: 0,
        glyphFraction: glyphFraction
      )
      let renderer = ImageRenderer(content: view)
      renderer.scale = CarPlayArtwork.renderScale
      renderer.isOpaque = true
      return renderer.uiImage
    }

    // MARK: - Sections

    /// One headerless section per first letter so CarPlay's index can jump by letter.
    /// "#" (names that don't start with a letter) sorts last.
    @MainActor
    private static func customPresetSections(_ customPresets: [Preset]) -> [CarPlaySection] {
      let sorted = customPresets.sorted {
        $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
      }
      let groups = Dictionary(grouping: sorted) { sectionIndexLetter(for: $0.name) }
      let letters = groups.keys.sorted { a, b in
        if a == "#" { return false }
        if b == "#" { return true }
        return a < b
      }
      return letters.map { letter in
        CarPlaySection(
          header: letter, indexTitle: letter, rows: (groups[letter] ?? []).map { presetRow($0) })
      }
    }

    /// First letter of a preset name for the section index, or "#" for names that
    /// don't start with a Latin letter (numbers, symbols, other scripts).
    private static func sectionIndexLetter(for name: String) -> String {
      guard let first = name.first(where: { !$0.isWhitespace }) else { return "#" }
      let upper = String(first).uppercased()
      return upper.range(of: "^[A-Z]$", options: .regularExpression) != nil ? upper : "#"
    }
  }

#endif
