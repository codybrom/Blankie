//
//  PresetEditTemplate.swift
//  Blankie
//
//  Created by Cody Bromley on 12/21/24.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  enum PresetEditTemplate {
    @MainActor private static var updater = CarPlayListUpdater()
    @MainActor private static var favoriteKey: String?
    @MainActor private static var favoriteButton: CPBarButton?

    // MARK: - Main Edit Template

    @MainActor
    static func createTemplate() -> CPListTemplate {
      // The app's display name for the preset ("All Blankie Sounds" for the default).
      let presetName =
        PresetManager.shared.currentPreset?.displayName ?? String(localized: "Current Mix")

      // A car's iOS 27 mini player already names the live preset, which is the one
      // being edited. HomeView and older cars have no mini player.
      var showsTitle = true
      if #available(iOS 27.0, *) { showsTitle = CarPlayInterfaceController.shared.isHomeView }
      let template = CPListTemplate(
        title: showsTitle ? presetName : nil,
        sections: []
      )

      updater = CarPlayListUpdater()
      favoriteKey = nil
      favoriteButton = nil
      updateTemplate(template)
      return template
    }

    @MainActor
    static func updateTemplate(_ template: CPListTemplate) {
      guard let currentPreset = PresetManager.shared.currentPreset else {
        template.emptyViewTitleVariants = [String(localized: "No preset selected")]
        updater.apply([], to: template)
        return
      }

      // Includes preset sounds that are turned off.
      let presetSounds = AudioManager.shared.sounds.filter { sound in
        currentPreset.soundStates.contains { $0.fileName == sound.fileName }
      }

      if CarPlayInterfaceController.shared.isHomeView {
        updateFavoriteButton(for: currentPreset, on: template)
      }
      template.emptyViewTitleVariants = [String(localized: "No sounds in this preset")]
      let rows = presetSounds.sortedByLocalizedTitle().map { soundEditRow($0) }
      updater.apply(rows.isEmpty ? [] : [CarPlaySection(rows: rows)], to: template)
    }

    /// A star for the preset in HomeView's toolbar, since HomeView's Now Playing has
    /// none. The button is set once and only its image changes, from here or anywhere
    /// else: HomeView crashes when a redraw looks up a toolbar button the template no
    /// longer has.
    @MainActor
    private static func updateFavoriteButton(for preset: Preset, on template: CPListTemplate) {
      let token = preset.isDefault ? GlobalSettings.allSoundsToken : preset.id.uuidString
      let isStarred = GlobalSettings.shared.isStarred(token)
      let key = "\(token)|\(isStarred)"
      guard key != favoriteKey else { return }
      favoriteKey = key
      let image = UIImage.homeViewToolbarSymbol(isStarred ? "star.fill" : "star")

      if let favoriteButton {
        favoriteButton.image = image
        return
      }
      let star = CPBarButton(image: image) { _ in
        Task { @MainActor in
          // Toggle only if the star still matches what the button shows.
          if let favoriteKey, favoriteKey == "\(token)|\(GlobalSettings.shared.isStarred(token))" {
            GlobalSettings.shared.toggleStarred(token)
          }
        }
      }
      favoriteButton = star
      template.setTrailingBarButtonsOnce([star])
    }

    /// Edits apply to the live mix of the preset the stack was opened for. A tap
    /// that lands after a switch, single sound or Quick Mix dismisses the stack instead.
    @MainActor
    private static func editsLiveMix() -> Bool {
      guard CarPlayInterfaceController.shared.editStackIsLive else {
        CarPlayInterfaceController.shared.dismissEditStack()
        return false
      }
      return true
    }

    @MainActor
    private static func soundEditRow(_ sound: Sound) -> CarPlayRow {
      let isSelected = sound.isSelected
      let percent = Double(sound.volume).formatted(.percent.precision(.fractionLength(0)))
      let volumeText = String(
        localized: "carplay.volumeLevel", defaultValue: "\(percent) Volume",
        comment: "A volume level in CarPlay's Edit sounds list. The argument is a percentage.")
      let fileName = sound.fileName

      return CarPlayRow(
        id: "edit:\(fileName)",
        text: sound.localizedTitle,
        detailText: isSelected
          ? String(localized: "Playing • \(volumeText)") : String(localized: "Stopped"),
        imageKey: "\(sound.systemIconName)|\(isSelected)|\(CarPlayArtwork.tintKey)",
        image: {
          CarPlayArtwork.soundIcon(
            for: sound, highlighted: isSelected, size: CarPlayArtwork.listIconSize)
        },
        accessoryType: .disclosureIndicator,
        handler: { completion in
          if let sound = AudioManager.shared.sound(fileName: fileName) {
            if sound.isSelected {
              CarPlayInterfaceController.shared.showVolumeAdjustment(for: sound)
            } else {
              CarPlayInterfaceController.shared.showTurnOnOptions(for: sound)
            }
          }
          completion()
        }
      )
    }

    // MARK: - Volume Adjustment Template

    static func createVolumeAdjustmentTemplate(for sound: Sound) -> CPListTemplate {
      let template = CPListTemplate(
        title: String(localized: "\(sound.localizedTitle) Volume"),
        sections: []
      )

      let percent = Double(sound.volume).formatted(.percent.precision(.fractionLength(0)))
      template.updateSections([
        CPListSection(items: [createTurnOffItem(for: sound)]),
        CPListSection(
          items: createVolumeItems(for: sound),
          header: String(
            localized: "carplay.volumeLevel", defaultValue: "\(percent) Volume",
            comment: "A volume level in CarPlay's Edit sounds list. The argument is a percentage."),
          sectionIndexTitle: nil),
      ])

      return template
    }

    private static func createTurnOffItem(for sound: Sound) -> CPListItem {
      let item = CPListItem(
        text: String(localized: "Stop"),
        detailText: String(localized: "Turn off this sound")
      )
      item.handler = { _, completion in
        Task { @MainActor in
          guard editsLiveMix() else { return completion() }
          sound.isSelected = false
          sound.pause()
          AudioManager.shared.updateHasSelectedSounds()
          PresetManager.shared.savePresets()
          CarPlayInterfaceController.shared.popAndRefreshEditTemplate()
          completion()
        }
      }
      return item
    }

    private static func createVolumeItems(for sound: Sound) -> [CPListItem] {
      return stride(from: 100, through: 10, by: -10).map { percentage in
        let volume = Float(percentage) / 100.0
        let isCurrentVolume = abs(sound.volume - volume) < 0.01

        let item = CPListItem(
          text: (Double(percentage) / 100).formatted(.percent.precision(.fractionLength(0))),
          detailText: isCurrentVolume ? String(localized: "Current") : nil
        )

        if isCurrentVolume {
          item.isEnabled = false
          item.handler = nil
        } else {
          item.handler = { _, completion in
            Task { @MainActor in
              guard editsLiveMix() else { return completion() }
              sound.volume = volume
              AudioManager.shared.updateHasSelectedSounds()
              PresetManager.shared.savePresets()
              CarPlayInterfaceController.shared.popAndRefreshEditTemplate()
              completion()
            }
          }
        }

        return item
      }
    }

    // MARK: - Turn On Template

    static func createTurnOnTemplate(for sound: Sound) -> CPListTemplate {
      let template = CPListTemplate(
        title: nil,
        sections: []
      )

      let items = stride(from: 100, through: 10, by: -10).map { percentage -> CPListItem in
        let volume = Float(percentage) / 100.0

        let item = CPListItem(
          text: (Double(percentage) / 100).formatted(.percent.precision(.fractionLength(0))),
          detailText: nil
        )

        item.handler = { _, completion in
          Task { @MainActor in
            guard editsLiveMix() else { return completion() }
            // Selecting auto-plays while playback is active, so no direct play().
            sound.volume = volume
            sound.isSelected = true
            AudioManager.shared.updateHasSelectedSounds()
            PresetManager.shared.savePresets()
            CarPlayInterfaceController.shared.popAndRefreshEditTemplate()
            completion()
          }
        }

        return item
      }

      template.updateSections([
        CPListSection(
          items: items,
          header: String(localized: "Choose a volume to start \(sound.localizedTitle)"),
          sectionIndexTitle: nil)
      ])

      return template
    }
  }

#endif
