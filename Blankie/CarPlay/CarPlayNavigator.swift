//
// CarPlayNavigator.swift
// Blankie
//
// Created by Cody Bromley on 11/29/26.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay

  /// The only code that changes CarPlay's templates. It owns the interface controller,
  /// so every change passes a completion (CarPlay throws when a change fails without
  /// one) and the root is set once per connection (a new root leaves CarPlay listing
  /// the screens above the old one, and later pushes and pops of them fail).
  @MainActor
  final class CarPlayNavigator {
    private let controller: CPInterfaceController

    init(controller: CPInterfaceController) {
      self.controller = controller
    }

    /// The tab bar root, once `setRoot` has set it.
    var rootTabBar: CPTabBarTemplate? { controller.rootTemplate as? CPTabBarTemplate }
    var topTemplate: CPTemplate? { controller.topTemplate }
    var templates: [CPTemplate] { controller.templates }
    var displayScale: CGFloat { controller.carTraitCollection.displayScale }

    /// Sets the tab bar as the root, unless a tab bar is already there.
    func setRoot(_ tabBar: CPTabBarTemplate) {
      guard rootTabBar == nil else {
        Logger.carPlay.fault("CarPlay: Tab bar is already the root, keeping it")
        assertionFailure("The root template is set once per connection")
        return
      }
      controller.setRootTemplate(
        tabBar, animated: true, completion: Self.logFailure("set the tab bar"))
    }

    func push(_ template: CPTemplate, action: String) {
      controller.pushTemplate(template, animated: true, completion: Self.logFailure(action))
    }

    /// Pops the top template, then runs `then` whether or not the pop succeeded.
    func popTop(action: String, then: (@MainActor () -> Void)? = nil) {
      let log = Self.logFailure(action)
      controller.popTemplate(animated: true) { success, error in
        log(success, error)
        guard let then else { return }
        Task { @MainActor in then() }
      }
    }

    func popBack(to template: CPTemplate, action: String) {
      controller.pop(to: template, animated: true, completion: Self.logFailure(action))
    }

    private nonisolated static func logFailure(_ action: String)
      -> @Sendable (Bool, (any Error)?)
      -> Void
    {
      { success, error in
        guard !success else { return }
        Logger.carPlay.error(
          "CarPlay: Failed to \(action, privacy: .public): \(error?.localizedDescription ?? "unknown error", privacy: .public)"
        )
      }
    }
  }

#endif
