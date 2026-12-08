//
//  WhatsNewTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 11/29/26.
//
//  When the What's New card shows in the Library, and where its links point.
//  Serialized: restores the touched defaults and GlobalSettings.shared values.
//

import Foundation
import Testing

@testable import Blankie

@Suite(.serialized) final class WhatsNewTests {
  private let settings = GlobalSettings.shared
  private let snapshot = DefaultsSnapshot([UserDefaultsKeys.lastSeenWhatsNewVersion])
  private let originalLastSeen: String?

  init() {
    originalLastSeen = settings.lastSeenWhatsNewVersion
    snapshot.clear()
  }
  isolated deinit {
    settings.lastSeenWhatsNewVersion = originalLastSeen
    snapshot.restore()
  }

  @Test func cardShowsForUnseenRelease() {
    #expect(WhatsNew.isUnseen(lastSeen: "2.1", latest: "2.2"))
  }

  /// Upgraded from a build before the page existed.
  @Test func cardShowsWhenNothingSeenOnAnUpdate() {
    #expect(WhatsNew.isUnseen(lastSeen: nil, latest: "2.2"))
  }

  @Test func cardHiddenWhenSeen() {
    #expect(!WhatsNew.isUnseen(lastSeen: "2.2", latest: "2.2"))
  }

  /// A fresh install stores the bundle version, which can be a bug-fix number.
  @Test func cardHiddenForBugFixBundleVersion() {
    #expect(!WhatsNew.isUnseen(lastSeen: "2.2.1", latest: "2.2"))
  }

  @Test func cardHiddenWhenSeenIsNewer() {
    #expect(!WhatsNew.isUnseen(lastSeen: "2.3", latest: "2.2"))
  }

  @Test func cardComparesNumerically() {
    #expect(WhatsNew.isUnseen(lastSeen: "2.9", latest: "2.10"))
  }

  @Test func everyLinkIsASecureBlankieGuide() {
    let links = WhatsNew.releases.flatMap(\.items).compactMap(\.link)
    #expect(!links.isEmpty)
    for link in links {
      #expect(link.scheme == "https")
      #expect(link.host() == "blankie.rest")
    }
  }

  @Test func markLatestSeenHidesCard() {
    settings.setLastSeenWhatsNewVersion("0.1")
    #expect(WhatsNew.showsBanner)
    WhatsNew.markLatestSeen()
    #expect(!WhatsNew.showsBanner)
  }
}

/// Where the Library shows its What's New card: Home on iPhone, the sidebar on iPad and Mac.
@Suite struct WhatsNewCardPlacementTests {
  @Test func showsOnIPhoneHomeTab() {
    #expect(LibraryView.showsWhatsNewCard(tab: .home, presentation: .page, unseen: true))
  }

  @Test func showsInSidebar() {
    #expect(LibraryView.showsWhatsNewCard(tab: nil, presentation: .sidebar, unseen: true))
  }

  @Test func hiddenInOtherTabs() {
    #expect(!LibraryView.showsWhatsNewCard(tab: .kaleidoscopes, presentation: .page, unseen: true))
    #expect(!LibraryView.showsWhatsNewCard(tab: .sounds, presentation: .page, unseen: true))
  }

  @Test func hiddenInMenuBarAndSheet() {
    #expect(!LibraryView.showsWhatsNewCard(tab: nil, presentation: .menuBar, unseen: true))
    #expect(!LibraryView.showsWhatsNewCard(tab: nil, presentation: .sheet, unseen: true))
  }

  @Test func hiddenOnceSeen() {
    #expect(!LibraryView.showsWhatsNewCard(tab: .home, presentation: .page, unseen: false))
  }
}
