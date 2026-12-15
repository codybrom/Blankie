//
//  CarPlayEditStackTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 10/13/26.
//
//  The CarPlay edit stack edits only its own preset's live mix, a single sound tap after
//  disconnect starts nothing, and a car's Home lists favorites as rows. Builds only under the
//  CarPlay scheme and uses SingletonSandbox.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import Foundation
  import Testing

  @testable import Blankie

  @Suite(.serialized) @MainActor final class CarPlayEditStackTests {
    private let sandbox: SingletonSandbox
    private let controller = CarPlayInterfaceController.shared
    private let originalEditPresetID: UUID?
    private let originalStarred: [String]
    private let originalLoading: Bool

    init() async {
      sandbox = await SingletonSandbox.make(soundNames: ["test-car-a", "test-car-b"])
      originalEditPresetID = controller.currentEditPresetID
      originalStarred = GlobalSettings.shared.starredItems
      originalLoading = PresetManager.shared.isLoading
    }

    isolated deinit {
      controller.currentEditPresetID = originalEditPresetID
      GlobalSettings.shared.setStarredItems(originalStarred)
      sandbox.presetManager.setLoading(originalLoading)
      sandbox.restore()
    }

    @Test func editStackIsLiveOnlyForItsPresetsOwnMix() async {
      let a = TestSound(fileName: "test-car-a")
      let b = TestSound(fileName: "test-car-b")
      sandbox.audioManager.sounds = [a, b]
      let first = PresetFactory.makePreset(name: "Car One")
      let second = PresetFactory.makePreset(name: "Car Two")
      sandbox.presetManager.setPresets([first, second])
      sandbox.presetManager.setCurrentPreset(first)
      controller.currentEditPresetID = first.id
      #expect(controller.editStackIsLive)

      sandbox.presetManager.setCurrentPreset(second)
      #expect(!controller.editStackIsLive, "a switch on the phone")
      sandbox.presetManager.setCurrentPreset(first)

      sandbox.audioManager.singleSound = b
      #expect(!controller.editStackIsLive, "single sound")
      sandbox.audioManager.singleSound = nil

      sandbox.audioManager.isQuickMix = true
      #expect(!controller.editStackIsLive, "Quick Mix")
      sandbox.audioManager.isQuickMix = false
    }

    @Test func singleTapAfterDisconnectStartsNothing() {
      let a = TestSound(fileName: "test-car-a")
      sandbox.audioManager.sounds = [a]
      #expect(!controller.isConnected)

      SoundsListTemplate.playSingleSound(a)

      #expect(sandbox.audioManager.singleSound == nil)
    }

    @Test func carHomeListsFavoritesAsRowsInStarredOrder() {
      let a = TestSound(fileName: "test-car-a")
      sandbox.audioManager.sounds = [a]
      let preset = PresetFactory.makePreset(name: "Car One")
      sandbox.presetManager.setPresets([preset])
      sandbox.presetManager.setLoading(false)
      GlobalSettings.shared.setStarredItems([
        preset.id.uuidString, PlayableItem.single(fileName: a.fileName).token,
      ])
      #expect(!controller.isHomeView)

      let template = HomeListTemplate.createTemplate()

      let favorites = template.sections.first { $0.header == String(localized: "Favorites") }
      let items = favorites?.items ?? []
      #expect(items.allSatisfy { $0 is CPListItem }, "rows, not a shelf of tiles")
      #expect(
        items.compactMap { ($0 as? CPListItem)?.text } == [preset.displayName, a.localizedTitle])
    }
  }

#endif
