//
//  CarPlayGuardrailTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 11/29/26.
//
//  Reads the CarPlay sources and fails on patterns that crash CarPlay or HomeView:
//  template changes outside CarPlayNavigator or without a completion (CarPlay throws
//  when one fails), and toolbar buttons assigned outside CarPlayToolbar.swift
//  (HomeView crashes when they're replaced).
//

import Foundation
import Testing

// A physical device can't reach the checkout these tests read, so they run on the
// Simulator and the Mac.
#if os(iOS) && !targetEnvironment(simulator)
  nonisolated private let canReadSources = false
#else
  nonisolated private let canReadSources = true
#endif

@Suite(.enabled(if: canReadSources, "Reads the source checkout, which a device can't reach"))
struct CarPlayGuardrailTests {
  /// Every Swift file under Blankie/CarPlay, keyed by its path from that folder.
  private static let sources: [String: String] = {
    let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .appending(path: "Blankie/CarPlay")
    var files: [String: String] = [:]
    let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
    while let url = enumerator?.nextObject() as? URL {
      guard url.pathExtension == "swift", let text = try? String(contentsOf: url, encoding: .utf8)
      else { continue }
      files[String(url.path.dropFirst(root.path.count + 1))] = text
    }
    return files
  }()

  @Test func sourcesAreFound() {
    #expect(Self.sources.count > 10)
  }

  @Test func onlyTheNavigatorChangesTemplates() {
    let calls =
      /\.(pushTemplate|popTemplate|popToRootTemplate|setRootTemplate|presentTemplate|dismissTemplate|showOverlayTemplate)\(|\.pop\(\s*to:/
    for (path, text) in Self.sources where path != "CarPlayNavigator.swift" {
      #expect(
        !text.contains(calls),
        "\(path) changes templates directly. Use CarPlayNavigator, which passes a completion.")
    }
  }

  @Test func everyTemplateChangePassesACompletion() {
    let calls =
      /\.(pushTemplate|popTemplate|popToRootTemplate|setRootTemplate|presentTemplate|dismissTemplate|showOverlayTemplate)\(|\.pop\((?=\s*to:)/
    for (path, text) in Self.sources {
      for match in text.matches(of: calls) {
        let call = Self.call(in: text, from: match.range.upperBound)
        let comment = "\(path): \(text[match.range])\(call)"
        #expect(!call.contains("completion: nil"), "\(comment)")
        #expect(call.contains("completion:") || call.hasSuffix("{"), "\(comment)")
      }
    }
  }

  @Test func toolbarButtonsAreOnlySetOnce() {
    let assignment = /(leading|trailing)NavigationBarButtons\s*=/
    for (path, text) in Self.sources where path != "CarPlayToolbar.swift" {
      #expect(
        !text.contains(assignment),
        "\(path) sets toolbar buttons directly. Use CarPlayToolbar.swift's setters and change the buttons afterward."
      )
    }
  }

  /// The call's arguments from just after its opening parenthesis to the matching close,
  /// plus a following `{` when it ends in a trailing closure.
  private static func call(in text: String, from start: String.Index) -> String {
    var depth = 1
    var index = start
    while index < text.endIndex, depth > 0 {
      switch text[index] {
      case "(": depth += 1
      case ")": depth -= 1
      default: break
      }
      index = text.index(after: index)
    }
    let arguments = String(text[start..<index])
    let rest = text[index...].drop(while: { $0 == " " })
    return rest.first == "{" ? arguments + " {" : arguments
  }
}
