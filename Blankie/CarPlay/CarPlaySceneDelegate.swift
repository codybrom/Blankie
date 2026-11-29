//
// CarPlaySceneDelegate.swift
// Blankie
//
// Created by Cody Bromley on 4/18/25.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import AVFAudio
  import CarPlay
  import Foundation
  import SwiftData

  class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {

    private weak var templateScene: CPTemplateApplicationScene?

    override init() {
      super.init()
      Logger.carPlay.debug("CarPlaySceneDelegate: init")
    }

    func templateApplicationScene(
      _ scene: CPTemplateApplicationScene,
      didConnect interfaceController: CPInterfaceController
    ) {
      Logger.carPlay.debug("CarPlay: Scene delegate didConnect called!")
      templateScene = scene
      applyCarContentStyle(scene.contentStyle)

      // Covers CarPlay connects the route-change observer can miss.
      Task { @MainActor in
        SpatialSessionManager.shared.endSessionForCarAudio()
      }

      let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType)
      let sceneIdentifier = scene.session.persistentIdentifier
      let host = CarPlayHost.detect(sceneIdentifier: sceneIdentifier, outputs: outputs)
      Logger.carPlay.notice(
        "CarPlay: Host \(host == .homeView ? "HomeView" : "car", privacy: .public), scene \(sceneIdentifier, privacy: .public), outputs \(outputs.map(\.rawValue).joined(separator: ","), privacy: .public)"
      )
      CarPlayInterfaceController.shared.setInterfaceController(interfaceController, host: host)
    }

    func templateApplicationScene(
      _ scene: CPTemplateApplicationScene,
      didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
      Logger.carPlay.debug("CarPlay: Disconnected!")
      templateScene = nil
      CarPlayInterfaceController.shared.disconnect()
    }

    /// A `blankie://` link aimed at the car. Its only page (Highlights) is on the
    /// phone, so it opens there next time the app is in front.
    func scene(_ scene: UIScene, openURLContexts urlContexts: Set<UIOpenURLContext>) {
      for context in urlContexts where context.url.scheme == "blankie" {
        Logger.carPlay.debug("CarPlay: Opening \(context.url.absoluteString, privacy: .public)")
        if context.url.host() == "highlights" {
          AppState.shared.showingSettingsHighlightsPage = true
        }
      }
    }

    func contentStyleDidChange(_ contentStyle: UIUserInterfaceStyle) {
      applyCarContentStyle(contentStyle)
    }

    /// The app-wide Info.plist dark lock reaches the CarPlay scene too. This pins the
    /// scene's window to the car's own light/dark so CarPlay follows the car.
    private func applyCarContentStyle(_ style: UIUserInterfaceStyle) {
      Logger.carPlay.debug("CarPlay: Applying car content style \(style.rawValue)")
      templateScene?.carWindow.overrideUserInterfaceStyle = style
    }
  }

#endif
