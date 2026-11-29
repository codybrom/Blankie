//
//  CarPlayPresetEditController.swift
//  Blankie
//
//  Created by Cody Bromley on 12/21/24.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import SwiftUI

  extension CarPlayInterfaceController {
    // MARK: - Edit Interface Navigation

    @MainActor
    func showEditSoundsInterface() {
      guard let navigator else { return }

      let editTemplate = PresetEditTemplate.createTemplate()

      currentEditTemplate = editTemplate
      currentEditPresetID = PresetManager.shared.currentPreset?.id

      navigator.push(editTemplate, action: "show edit sounds")
    }

    @MainActor
    func showVolumeAdjustment(for sound: Sound) {
      guard let navigator else { return }
      navigator.push(
        PresetEditTemplate.createVolumeAdjustmentTemplate(for: sound),
        action: "show volume adjustment")
    }

    @MainActor
    func showTurnOnOptions(for sound: Sound) {
      guard let navigator else { return }
      navigator.push(
        PresetEditTemplate.createTurnOnTemplate(for: sound), action: "show turn-on options")
    }

    /// Whether the open edit stack still edits the live mix of the preset it was
    /// opened for. A switch, single sound or Quick Mix replaces that mix.
    @MainActor
    var editStackIsLive: Bool {
      AudioManager.shared.singleSound == nil && !AudioManager.shared.isQuickMix
        && PresetManager.shared.currentPreset?.id == currentEditPresetID
    }

    /// Keeps an open edit stack in step with the phone. It refreshes while it's
    /// live and pops once something replaces its mix.
    @MainActor
    func refreshOrDismissEditStack() {
      guard let editTemplate = currentEditTemplate else { return }
      if editStackIsLive {
        PresetEditTemplate.updateTemplate(editTemplate)
      } else {
        dismissEditStack()
      }
    }

    /// Pops the edit template and anything pushed above it.
    @MainActor
    func dismissEditStack() {
      defer {
        currentEditTemplate = nil
        currentEditPresetID = nil
      }
      guard let editTemplate = currentEditTemplate,
        let navigator,
        let index = navigator.templates.firstIndex(where: { $0 === editTemplate }),
        index > 0
      else { return }
      navigator.popBack(to: navigator.templates[index - 1], action: "close the edit stack")
    }

    @MainActor
    func popAndRefreshEditTemplate() {
      guard let navigator else { return }
      navigator.popTop(action: "close a sound's editor") { [weak self] in
        if let editTemplate = self?.currentEditTemplate {
          PresetEditTemplate.updateTemplate(editTemplate)
        }
      }
    }
  }

#endif
