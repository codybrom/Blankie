//
// CarPlayToolbar.swift
// Blankie
//
// Created by Cody Bromley on 11/29/26.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay

  extension UIImage {
    /// A symbol for a HomeView toolbar button. CarPlay sends a symbol's name and
    /// configuration, and HomeView renders it at that point size and scales the result
    /// to its round button, so a default-size symbol comes out soft.
    static func homeViewToolbarSymbol(_ name: String) -> UIImage {
      UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 40))!
    }
  }

  extension CPBarButtonProviding {
    /// Sets a template's toolbar buttons once. HomeView redraws a toolbar by looking up
    /// each button it last drew and crashes when the template no longer has it, so
    /// later changes go through the buttons themselves (`isEnabled`, `image`).
    @MainActor
    func setTrailingBarButtonsOnce(_ buttons: [CPBarButton]) {
      guard trailingNavigationBarButtons.isEmpty else {
        Logger.carPlay.fault("CarPlay: Toolbar buttons were already set, keeping them")
        assertionFailure("Toolbar buttons are set once per template")
        return
      }
      trailingNavigationBarButtons = buttons
    }

    /// Removes the toolbar buttons from a template that's showing in a car, where
    /// replacing them is safe, so a later `setTrailingBarButtonsOnce` can set new ones.
    @MainActor
    func clearTrailingBarButtonsInCar() {
      assert(!CarPlayInterfaceController.shared.isHomeView, "Toolbar buttons stay put on HomeView")
      trailingNavigationBarButtons = []
    }
  }

#endif
