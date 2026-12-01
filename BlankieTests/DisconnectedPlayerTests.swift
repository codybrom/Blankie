//
//  DisconnectedPlayerTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 12/1/26.
//
//  AVAudioPlayerNode.play() raises "player started when in a disconnected state"
//  when nothing carries the node to the output, which ended a 2.2 beta mid-rebuild.
//  Each case builds that graph on its own engine and plays through SoundPlayer.
//

import AVFoundation
import Testing

@testable import Blankie

@Suite @MainActor struct DisconnectedPlayerTests {
  private func makePlayer(spatial: Bool) throws -> SoundPlayer {
    let url = try #require(Bundle.main.url(forResource: "green-noise", withExtension: "m4a"))
    let player = try SoundPlayer(fileURL: url, loops: true, spatial: spatial)
    #expect(player.isSpatial == spatial)
    return player
  }

  private func monoFormat(of player: SoundPlayer) throws -> AVAudioFormat {
    guard case .buffered(let mono) = player.mode else {
      Issue.record("a short spatial sound should be buffered")
      throw CancellationError()
    }
    return mono.format
  }

  /// Control: a wired player plays, so the check doesn't block normal playback.
  @Test func connectedPlayerPlays() throws {
    let engine = AVAudioEngine()
    let player = try makePlayer(spatial: false)
    engine.attach(player.node)
    engine.connect(player.node, to: engine.mainMixerNode, format: player.connectionFormat)
    try engine.start()
    player.play(fromFrame: 0)
    #expect(player.isPlaying)
    player.stop()
    engine.stop()
  }

  /// A running engine with the player's own output cut.
  @Test func playerWithNoOutputDoesNotStart() throws {
    let engine = AVAudioEngine()
    let player = try makePlayer(spatial: false)
    engine.attach(player.node)
    engine.connect(player.node, to: engine.mainMixerNode, format: player.connectionFormat)
    try engine.start()
    engine.disconnectNodeOutput(player.node)
    player.play(fromFrame: 0)
    #expect(!player.isPlaying)
    engine.stop()
  }

  /// A spatial player still wired to the environment, with the environment cut
  /// from the mixer.
  @Test func spatialPlayerWithEnvironmentCutDoesNotStart() throws {
    let engine = AVAudioEngine()
    let environment = AVAudioEnvironmentNode()
    let player = try makePlayer(spatial: true)
    engine.attach(environment)
    engine.attach(player.node)
    engine.connect(environment, to: engine.mainMixerNode, format: nil)
    engine.connect(player.node, to: environment, format: try monoFormat(of: player))
    try engine.start()
    engine.disconnectNodeOutput(environment)
    player.play(fromFrame: 0)
    #expect(!player.isPlaying)
    engine.stop()
  }
}
