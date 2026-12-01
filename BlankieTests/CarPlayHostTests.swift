//
//  CarPlayHostTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 11/29/26.
//
//  Telling a car from HomeView at connect, using the scene identifiers and routes each
//  host reported on iOS 27.2.1. Builds only under the CarPlay scheme.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import AVFAudio
  import Testing

  @testable import Blankie

  @Suite struct CarPlayHostTests {
    @Test func carSceneIdentifierMeansCarEvenOnTheSpeaker() {
      let host = CarPlayHost.detect(
        sceneIdentifier: "Car[3-81]:com.codybrom.blankie", outputs: [.builtInSpeaker])
      #expect(host == .car)
      #expect(host.carOnly != nil)
    }

    @Test func bundleIdentifierSceneMeansHomeView() {
      for outputs: [AVAudioSession.Port] in [[.builtInSpeaker], [.airPlay]] {
        let host = CarPlayHost.detect(sceneIdentifier: "com.codybrom.blankie", outputs: outputs)
        #expect(host == .homeView)
        #expect(host.carOnly == nil, "no car-only templates on HomeView")
      }
    }

    @Test func carAudioMeansCarWhateverTheIdentifier() {
      #expect(
        CarPlayHost.detect(sceneIdentifier: "com.codybrom.blankie", outputs: [.carAudio]) == .car)
    }

    @Test func unknownIdentifierDefaultsToHomeView() {
      #expect(
        CarPlayHost.detect(
          sceneIdentifier: "Something[1]:com.codybrom.blankie", outputs: [.builtInSpeaker])
          == .homeView)
    }
  }

#endif
