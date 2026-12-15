//
//  QuickMixShelfTemplate.swift
//  Blankie
//
//  Created by Cody Bromley on 11/28/26.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import UIKit

  /// Quick Mix on HomeView: the sounds as tiles in one list row. HomeView 27.2's grid
  /// template can't change a tile once drawn, but its list renderer reloads single
  /// elements, so these tiles can show which sounds are on.
  @MainActor
  enum QuickMixShelfTemplate {
    private static var row: CPListImageRowItem?
    private static var shown: [(fileName: String, state: String)] = []

    static func createTemplate() -> CPListTemplate {
      let template = CPListTemplate(title: String(localized: "Quick Mix"), sections: [])
      template.tabImage = UIImage(systemName: "square.grid.2x2")
      template.showsSpinnerWhileEmpty = true
      row = nil
      shown = []
      updateTemplate(template)
      return template
    }

    static func updateTemplate(_ template: CPListTemplate) {
      guard !AudioManager.shared.sounds.isEmpty else { return }

      let sounds = QuickMixGridTemplate.quickMixSounds()
      let states = sounds.map { (fileName: $0.fileName, state: state(of: $0)) }

      // Same sounds in the same order: swap only the changed elements' images.
      if let row, states.map(\.fileName) == shown.map(\.fileName) {
        let changed = states.indices.filter { states[$0].state != shown[$0].state }
        guard !changed.isEmpty else { return }
        var elements = row.elements
        for index in changed {
          guard let element = elements[index] as? CPListImageRowItemImageGridElement else {
            continue
          }
          let sound = sounds[index]
          let playing = QuickMixGridTemplate.isQuickMixPlaying(sound)
          element.image = image(for: sound, playing: playing)
          element.title = sound.localizedTitle
          element.accessibilityLabel = sound.localizedTitle
          element.accessorySymbolName = playing ? "speaker.wave.2.fill" : nil
          elements[index] = element
        }
        row.elements = elements
        shown = states
        return
      }

      let elements = sounds.map { sound -> CPListImageRowItemImageGridElement in
        let playing = QuickMixGridTemplate.isQuickMixPlaying(sound)
        let element = CPListImageRowItemImageGridElement(
          image: image(for: sound, playing: playing), imageShape: .circular,
          title: sound.localizedTitle, accessorySymbolName: playing ? "speaker.wave.2.fill" : nil)
        element.accessibilityLabel = sound.localizedTitle
        // A soundboard: tapping adds or removes a sound without opening Now Playing.
        element.playbackConfiguration = CPPlaybackConfiguration(
          preferredPresentation: .none, playbackAction: .play, elapsedTime: .zero, duration: .zero)
        return element
      }
      let newRow = CPListImageRowItem(
        text: nil, imageGridElements: elements, allowsMultipleLines: true)
      let fileNames = sounds.map(\.fileName)
      newRow.listImageRowHandler = { _, index, completion in
        if fileNames.indices.contains(index) {
          QuickMixGridTemplate.toggleSound(fileName: fileNames[index])
        }
        completion()
      }
      row = newRow
      shown = states
      template.updateSections([CPListSection(items: [newRow])])
    }

    private static func state(of sound: Sound) -> String {
      "\(sound.localizedTitle)|\(sound.systemIconName)|\(QuickMixGridTemplate.isQuickMixPlaying(sound))|\(CarPlayArtwork.tintKey)"
    }

    private static func image(for sound: Sound, playing: Bool) -> UIImage {
      CarPlayArtwork.soundIcon(
        for: sound, highlighted: playing, size: CarPlayArtwork.gridIconSize)
    }
  }

#endif
