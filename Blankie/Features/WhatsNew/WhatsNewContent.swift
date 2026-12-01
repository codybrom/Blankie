//
//  WhatsNewContent.swift
//  Blankie
//
//  Created by Cody Bromley on 10/28/26.
//

import Foundation

#if canImport(UIKit)
  import UIKit
#endif

/// One release on the What's New page.
struct WhatsNewRelease: Identifiable {
  let version: String
  let items: [WhatsNewItem]
  var id: String { version }

  /// Keeps only the items that apply to this device.
  init(version: String, items: [WhatsNewItem]) {
    self.version = version
    self.items = items.filter { $0.platforms.contains(.current) }
  }
}

struct WhatsNewItem: Identifiable {
  enum Platform {
    case iPhone, iPad, mac

    static var current: Platform {
      #if os(macOS)
        .mac
      #else
        UIDevice.current.userInterfaceIdiom == .phone ? .iPhone : .iPad
      #endif
    }
  }

  let systemImage: String
  let title: String
  let detail: String
  var platforms: Set<Platform> = [.iPhone, .iPad, .mac]
  /// A page about the feature, opened by Learn More.
  var link: URL? = nil
  var id: String { title }
}

/// Release highlights, newest first. Written in English only and kept out of the
/// string catalog: WhatsNewView translates them on device for other languages.
/// Adding a release here shows a card at the top of the Library until it's opened or closed.
enum WhatsNew {
  static let releases: [WhatsNewRelease] = [
    WhatsNewRelease(version: "2.2", items: items22),
    WhatsNewRelease(version: "2.1", items: items21),
  ]

  static var latestVersion: String { releases[0].version }

  /// Whether `latest` is newer than the version last seen. Compared numerically, so 2.10 > 2.9.
  static func isUnseen(lastSeen: String?, latest: String) -> Bool {
    guard let lastSeen else { return true }
    return latest.compare(lastSeen, options: .numeric) == .orderedDescending
  }

  /// Whether the Library shows its What's New card.
  static var showsBanner: Bool {
    isUnseen(lastSeen: GlobalSettings.shared.lastSeenWhatsNewVersion, latest: latestVersion)
  }

  /// Opening the page or closing the card both count as seeing the newest release.
  static func markLatestSeen() {
    GlobalSettings.shared.setLastSeenWhatsNewVersion(latestVersion)
  }

  /// Every title and detail, for one batch translation.
  static var allText: [String] {
    releases.flatMap { $0.items.flatMap { [$0.title, $0.detail] } }
  }

  /// A guide on the Blankie website.
  private static func guide(_ slug: String) -> URL {
    URL(string: "https://blankie.rest/guides/\(slug)/")!
  }

  /// Apple's HomeView symbol arrives in iOS 27.3. Earlier versions show a house
  /// with a play mark instead.
  private static var homeViewSymbol: String {
    #if canImport(UIKit)
      if UIImage(systemName: "homeview") != nil { return "homeview" }
    #endif
    return "play.house.fill"
  }

  private static let items22 = [
    WhatsNewItem(
      systemImage: "circle.hexagongrid.fill", title: "Musical Kaleidoscopes",
      detail:
        "A kaleidoscope makes endless patterns from colorful glass. Blankie’s Kaleidoscope does the same with sound, using more than 130 layers that each brighten and fade on their own. Add them to a mix, or listen to one on its own for an interactive kaleidoscope that moves with the sound. Drag to spin it, or tap it to hide the controls.",
      platforms: [.iPhone],
      link: guide("kaleidoscopes")
    ),
    WhatsNewItem(
      systemImage: "circle.hexagongrid.fill", title: "Musical Kaleidoscopes",
      detail:
        "A kaleidoscope makes endless patterns from colorful glass. Blankie’s Kaleidoscope does the same with sound, using more than 130 layers that each brighten and fade on their own. Add them to a mix, or listen to one on its own for an interactive kaleidoscope that moves with the sound. Drag to spin it.",
      platforms: [.iPad],
      link: guide("kaleidoscopes")
    ),
    WhatsNewItem(
      systemImage: "circle.hexagongrid.fill", title: "Musical Kaleidoscopes",
      detail:
        "A kaleidoscope makes endless patterns from colorful glass. Blankie’s Kaleidoscope does the same with sound, using more than 130 layers that each brighten and fade on their own. Add them to a mix, or listen to one on its own for an interactive kaleidoscope that moves with the sound. Drag to spin it, or go full screen.",
      platforms: [.mac],
      link: guide("kaleidoscopes")
    ),
    WhatsNewItem(
      systemImage: "plus", title: "Start a mix from any sound",
      detail:
        "Playing one sound on its own? Tap + to add another and hear them together. Save it as a preset, or let it go.",
      platforms: [.iPhone, .iPad],
      link: guide("quick-mix-and-single-sounds")
    ),
    WhatsNewItem(
      systemImage: "plus", title: "Start a mix from any sound",
      detail:
        "Playing one sound on its own? Click + to add another and hear them together. Save it as a preset, or let it go.",
      platforms: [.mac],
      link: guide("quick-mix-and-single-sounds")
    ),
    WhatsNewItem(
      systemImage: "slider.vertical.3", title: "An equalizer for every sound",
      detail:
        "Is a sound a little too sharp or bassy for your taste? Open the sound’s editor and tap Equalizer. Pick a preset like Reduce Bass or Old Radio, or drag the seven bands yourself and hear the change as it plays.",
      link: guide("custom-sound-settings")
    ),
    WhatsNewItem(
      systemImage: "widget.small", title: "Desktop widgets",
      detail:
        "Start a favorite, Quick Mix or a single sound with a click, or play and pause from Now Playing. To add them, right-click the desktop and choose Edit Widgets.",
      platforms: [.mac],
      link: guide("control-blankie-anywhere")
    ),
    WhatsNewItem(
      systemImage: homeViewSymbol, title: "Blankie on HomeView",
      detail:
        "Have a new HomeView? Blankie now fully supports it through your iPhone, with your favorites, presets, sounds and Quick Mix a tap away.",
      platforms: [.iPhone],
      link: guide("blankie-homeview")
    ),
    WhatsNewItem(
      systemImage: "magnifyingglass", title: "A Library with tabs and search",
      detail:
        "Home keeps your favorites, presets and Quick Mix. Kaleidoscopes and Sounds each get a tab of their own, and Search finds anything by name.",
      platforms: [.iPhone]
    ),
  ]

  private static let items21 = [
    WhatsNewItem(
      systemImage: "photo.on.rectangle", title: "Preset artwork on the Mac",
      detail:
        "A preset’s background artwork now shows behind your sound tiles, dimmed so they stay readable.",
      platforms: [.mac]
    ),
    WhatsNewItem(
      systemImage: "widget.small", title: "Home Screen widgets",
      detail:
        "Start a favorite, Quick Mix or a single sound in one tap, or play and pause from Now Playing.",
      platforms: [.iPhone, .iPad],
      link: guide("control-blankie-anywhere")
    ),
    WhatsNewItem(
      systemImage: "rectangle.split.2x1", title: "Support for iPhone Duo",
      detail:
        "Lucky enough to get your hands on Apple’s newest iPhone? If so, you can enjoy an experience fully optimized for every pose.",
      platforms: [.iPhone],
      link: guide("blankie-iphone-duo")
    ),
    WhatsNewItem(
      systemImage: "square.stack.3d.up", title: "Shortcuts Support",
      detail:
        "Create workflows using Blankie in the Shortcuts app to play or pause, start a preset or sound, set a sleep timer or change the volume.",
      link: guide("control-blankie-anywhere")
    ),
    WhatsNewItem(
      systemImage: "mic.fill", title: "Ask Siri to Play Blankie",
      detail:
        "Ask Siri to play a preset or sound without opening the app.",
      link: guide("control-blankie-anywhere")
    ),
    WhatsNewItem(
      systemImage: "play.circle", title: "Now Playing opens first on iPhone",
      detail:
        "Picking a preset or sound now takes you to what’s playing, and Quick Mix still opens to its tiles. To go straight to the mixer instead, turn off Open to Now Playing in Settings.",
      platforms: [.iPhone]
    ),
    WhatsNewItem(
      systemImage: "ipad.landscape", title: "Wider layout on iPad",
      detail:
        "A preset’s page now shows its artwork at the top. Preset and sound editors open in a side panel (iPadOS 27), so the page you’re changing stays in view.",
      platforms: [.iPad]
    ),
    WhatsNewItem(
      systemImage: "captions.bubble", title: "Sound subtitles",
      detail:
        "Every built-in sound now has a short subtitle that appears wherever the sound is played, including the app, on the Lock Screen, and in CarPlay."
    ),
  ]
}
