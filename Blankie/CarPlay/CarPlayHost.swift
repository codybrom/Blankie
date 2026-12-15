//
// CarPlayHost.swift
// Blankie
//
// Created by Cody Bromley on 11/29/26.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import AVFAudio

  /// What a CarPlay scene is showing on: a car (CarPlay Simulator included) or Apple
  /// HomeView, which runs CarPlay apps from the iPhone with a few limits of its own.
  enum CarPlayHost: Equatable {
    case car
    case homeView

    /// The host of a connecting scene. A car's CarPlay host names the scene like
    /// "Car[3-81]:com.codybrom.blankie", while HomeView's iPhone daemon names it after
    /// the bundle identifier alone (iOS 27.2.1). A car audio output also means a car.
    /// Screen size and the speaker route can't tell them apart at connect: both report
    /// 0×0, and a car plays on the speaker until audio starts. Anything else counts as
    /// HomeView, since car-only templates make HomeView drop the connection, while a car
    /// taken for HomeView switches over once its audio appears.
    static func detect(sceneIdentifier: String, outputs: [AVAudioSession.Port]) -> CarPlayHost {
      outputs.contains(.carAudio) || sceneIdentifier.hasPrefix("Car[") ? .car : .homeView
    }

    /// Proof for car-only templates, or nil on HomeView.
    var carOnly: CarOnly? { self == .car ? CarOnly() : nil }
  }

  /// Proof that the host is a car, required by templates HomeView can't show. Only
  /// `CarPlayHost.carOnly` makes one.
  struct CarOnly {
    fileprivate init() {}
  }

#endif
