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

    private var interfaceController: CPInterfaceController?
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
      self.interfaceController = interfaceController
      templateScene = scene
      applyCarContentStyle(scene.contentStyle)

      // Covers CarPlay connects the route-change observer can miss.
      Task { @MainActor in
        SpatialSessionManager.shared.endSessionForCarAudio()
      }

      // Only a car has a car audio output or a real screen size. HomeView has
      // neither (0×0, and audio on the speaker or AirPlay), so it's the default.
      // The CarPlay Simulator also reports 0×0, so it starts as HomeView, and the
      // controller switches to the car layout once its car output appears.
      let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType)
      let screenSize = scene.carWindow.screen.bounds.size
      let isHomeView = !outputs.contains(.carAudio) && screenSize == .zero
      Logger.carPlay.notice(
        "CarPlay: Host \(isHomeView ? "HomeView" : "car", privacy: .public), outputs \(outputs.map(\.rawValue).joined(separator: ","), privacy: .public), screen \(screenSize.width, privacy: .public)×\(screenSize.height, privacy: .public)"
      )
      CarPlayInterfaceController.shared.setInterfaceController(
        interfaceController, isHomeView: isHomeView)
    }

    func templateApplicationScene(
      _ scene: CPTemplateApplicationScene,
      didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
      Logger.carPlay.debug("CarPlay: Disconnected!")
      self.interfaceController = nil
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
