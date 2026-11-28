//
//  ArchiveCompatibilityTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 6/15/26.
//
//  The version gate for imported `.blankie` files, which compares versions numerically.
//

import Foundation
import Testing

@testable import Blankie

@Suite struct ArchiveCompatibilityTests {

  private func compatibility(minimum: String) throws -> ArchiveCompatibility {
    let json = #"{"minimumBlankieVersion":"\#(minimum)","requiredFeatures":[]}"#
    return try JSONDecoder().decode(ArchiveCompatibility.self, from: Data(json.utf8))
  }

  @Test func manifestRoundTripPreservesFields() throws {
    let manifest = ArchiveManifest(blankieVersion: "2.3.1")
    let data = try JSONEncoder().encode(manifest)
    let decoded = try JSONDecoder().decode(ArchiveManifest.self, from: data)

    #expect(decoded.version == "1.0")
    #expect(decoded.blankieVersion == "2.3.1")
    #expect(decoded.compatibility.minimumBlankieVersion == "2.0.0")
    #expect(decoded.compatibility.requiredFeatures.isEmpty)
  }

  @Test func defaultMinimumIsV2() {
    #expect(ArchiveCompatibility().minimumBlankieVersion == "2.0.0")
  }

  @Test func compatibilityHonorsMinimum() throws {
    let gate = try compatibility(minimum: "2.0.0")
    #expect(gate.isCompatible(with: "2.0.0"))
    #expect(gate.isCompatible(with: "2.0.1"))
    #expect(gate.isCompatible(with: "3.0.0"))
    #expect(!gate.isCompatible(with: "1.9.0"))
    #expect(!gate.isCompatible(with: "1.0.0"))
  }

  @Test func compatibilityIsNumericNotLexicographic() throws {
    let gate = try compatibility(minimum: "9.0.0")
    #expect(gate.isCompatible(with: "10.0.0"))
    #expect(gate.isCompatible(with: "9.0.0"))
    #expect(!gate.isCompatible(with: "8.9.0"))

    // Multi-digit minor segments order correctly too.
    let minorGate = try compatibility(minimum: "1.9.0")
    #expect(minorGate.isCompatible(with: "1.10.0"))
  }

  // MARK: - Kaleidoscope presets

  private let kaleidoscopes: Set<String> = ["air", "dusk"]

  private func state(_ fileName: String, isSelected: Bool = true) -> PresetState {
    PresetState(fileName: fileName, isSelected: isSelected, volume: 1)
  }

  @Test func presetPlayingAKaleidoscopeNeedsTheVersionThatAddedThem() {
    let gate = ArchiveCompatibility(
      soundStates: [state("rain"), state("air")], kaleidoscopeFileNames: kaleidoscopes)

    #expect(gate.minimumBlankieVersion == "2.2.0")
    #expect(!gate.isCompatible(with: "2.1.0"))
    #expect(gate.isCompatible(with: "2.2.0"))
  }

  @Test func presetWithoutAKaleidoscopeStillOpensOnV2() {
    let gate = ArchiveCompatibility(
      soundStates: [state("rain"), state("wind")], kaleidoscopeFileNames: kaleidoscopes)

    #expect(gate.minimumBlankieVersion == "2.0.0")
  }

  @Test func kaleidoscopeThatIsTurnedOffDoesNotRaiseTheMinimum() {
    let gate = ArchiveCompatibility(
      soundStates: [state("rain"), state("air", isSelected: false)],
      kaleidoscopeFileNames: kaleidoscopes)

    #expect(gate.minimumBlankieVersion == "2.0.0")
  }

  @Test func manifestCarriesThePresetsMinimum() throws {
    let manifest = ArchiveManifest(
      blankieVersion: "2.2.0",
      compatibility: ArchiveCompatibility(
        soundStates: [state("air")], kaleidoscopeFileNames: kaleidoscopes))
    let decoded = try JSONDecoder().decode(
      ArchiveManifest.self, from: JSONEncoder().encode(manifest))

    #expect(decoded.compatibility.minimumBlankieVersion == "2.2.0")
  }
}
