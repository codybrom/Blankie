//
//  OffMainNotificationTests.swift
//  BlankieTests
//
//  Created by Cody Bromley on 12/1/26.
//
//  Some system notifications arrive on a background thread. Observers on the
//  main actor must hop there rather than trip its isolation check, which
//  crashed 2.1 whenever Low Power Mode changed.
//

import AVFoundation
import Foundation
import Testing

@testable import Blankie

#if os(iOS)
  @Suite @MainActor struct OffMainNotificationTests {
    /// Posts from a detached task, the way the system posts these.
    private func postFromBackground(_ name: Notification.Name) async {
      await Task.detached {
        NotificationCenter.default.post(name: name, object: nil)
      }.value
      // The observers hop to the main actor, so give that hop a turn.
      try? await Task.sleep(for: .milliseconds(200))
    }

    @Test func lowPowerModeChangeOffMainDoesNotCrash() async {
      let backend = NowPlayingManager()
      await postFromBackground(.NSProcessInfoPowerStateDidChange)
      withExtendedLifetime(backend) {}
    }

    @Test func audioRouteChangeOffMainDoesNotCrash() async {
      let observer = AudioRouteObserver()
      await postFromBackground(AVAudioSession.routeChangeNotification)
      withExtendedLifetime(observer) {}
    }
  }
#endif
