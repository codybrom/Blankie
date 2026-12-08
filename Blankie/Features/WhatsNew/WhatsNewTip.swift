//
//  WhatsNewTip.swift
//  Blankie
//
//  Created by Cody Bromley on 11/29/26.
//

import SwiftUI
import TipKit

/// The Library card announcing a release. Each version is its own tip, so closing
/// one never hides the next.
struct WhatsNewTip: Tip {
  let version: String

  var id: String { "whatsNew-\(version)" }
  var title: Text { Text("What’s New in Blankie \(version)") }
  var image: Image? { Image(systemName: "sparkles") }
}

/// The card is one button that opens What's New, beside a ✕ that closes the tip. TipKit's
/// own style makes the whole card a button that swallows taps when the tip has no actions.
struct WhatsNewTipStyle: TipViewStyle {
  let open: () -> Void

  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 5) {
      Button(action: open) {
        HStack(spacing: 12) {
          configuration.image?
            .font(.title2)
            .foregroundStyle(.tint)
            .accessibilityHidden(true)
          configuration.title?
            .font(.headline)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            // Wraps in a narrow sidebar instead of truncating (Mac sidebar rows hold one line).
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .handCursor()

      Button {
        configuration.tip.invalidate(reason: .tipClosed)
        WhatsNew.markLatestSeen()
      } label: {
        Image(systemName: "xmark")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.secondary)
          .frame(width: 30, height: 30)
          .background(.fill.tertiary, in: .circle)
          // A full 44-point target, so a near miss doesn't open the page instead.
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .handCursor()
      .accessibilityLabel(Text("Close"))
    }
    .padding(.leading, 16)
    .padding(.trailing, 9)
  }
}

#if DEBUG
  #Preview {
    List {
      TipView(WhatsNewTip(version: "2.2"))
        .tipViewStyle(WhatsNewTipStyle(open: {}))
        .tipBackground(Color.accentColor.opacity(0.3))
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
      Section("Favorites") {
        Text(verbatim: "Rainy Night")
      }
    }
    .task {
      try? Tips.resetDatastore()
      try? Tips.configure([.displayFrequency(.immediate)])
    }
    .preferredColorScheme(.dark)
  }

  extension WhatsNew {
    /// Brings the Library card back for testing: forgets the seen version and the closed tip.
    /// The tip resets first: the card's status check would otherwise see it still closed.
    static func resetForTesting() async {
      await WhatsNewTip(version: latestVersion).resetEligibility()
      GlobalSettings.shared.setLastSeenWhatsNewVersion("0")
    }
  }
#endif
