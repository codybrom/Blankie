//
//  CarPlayNowPlayingExtensions.swift
//  Blankie
//
//  Created by Cody Bromley on 9/20/25.
//

// `canImport(CarPlay)` keeps this out of the macOS build, where CARPLAY_ENABLED
// can be defined but the CarPlay framework doesn't exist.
import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import MediaPlayer
  import SwiftUI

  extension CarPlayInterfaceController {
    /// Sets up the Now Playing template: a favorite button for the current single sound
    /// sound or preset (plus edit for presets), and the global sleep timer.
    @MainActor
    func setupNowPlayingTemplate() {
      let nowPlayingTemplate = CPNowPlayingTemplate.shared

      // Global sleep-timer entry point. Idle shows plain `timer` and running shows a custom
      // "timer with a clock badge" (no such SF Symbol) mirroring globe.badge.clock.
      let timerImage =
        TimerManager.shared.isTimerActive
        ? Self.timerBadgeClockImage()
        : UIImage(systemName: "timer")!
      let timerButton = CPNowPlayingImageButton(image: timerImage) { [weak self] _ in
        Task { @MainActor in
          self?.showTimerOptions()
        }
      }

      // The album line shows the timer ("N Minute Timer") only while one runs, so it's
      // a shortcut to the timer picker only then. Otherwise it shows the sound names.
      nowPlayingTemplate.isAlbumArtistButtonEnabled = TimerManager.shared.isTimerActive

      // A single sound is favoritable under its `solo:` token (no edit, nothing to mix).
      // Presets get favorite and edit. Quick Mix isn't favoritable, so it gets the timer only.
      if let singleSound = AudioManager.shared.singleSound {
        let favoriteButton = Self.favoriteButton(
          for: PlayableItem.single(fileName: singleSound.fileName).token
        ) { [weak self] in self?.updateNowPlayingButtons() }

        nowPlayingTemplate.updateNowPlayingButtons([favoriteButton, timerButton])
        Logger.carPlay.debug(
          "CarPlay: Now Playing configured with favorite + timer buttons (single-sound mode)")
      } else if let preset = PresetManager.shared.currentPreset {
        let favoriteToken =
          preset.isDefault ? GlobalSettings.allSoundsToken : preset.id.uuidString
        let favoriteButton = Self.favoriteButton(for: favoriteToken) {
          [weak self] in self?.updateNowPlayingButtons()
        }

        let editButton = CPNowPlayingImageButton(image: UIImage(systemName: "slider.horizontal.3")!)
        { [weak self] _ in
          Task { @MainActor in
            self?.showEditSoundsInterface()
          }
        }

        nowPlayingTemplate.updateNowPlayingButtons([favoriteButton, timerButton, editButton])
        Logger.carPlay.debug(
          "CarPlay: Now Playing configured with favorite + timer + edit buttons (preset mode)")
      } else {
        nowPlayingTemplate.updateNowPlayingButtons([timerButton])
        Logger.carPlay.debug(
          "CarPlay: Now Playing configured with timer button only (Quick Mix)")
      }
    }

    /// A star button that toggles the given starred token, filled while starred.
    /// `onToggle` refreshes the Now Playing buttons so the glyph updates in place.
    @MainActor
    private static func favoriteButton(
      for token: String, onToggle: @escaping @MainActor () -> Void
    ) -> CPNowPlayingImageButton {
      let isFavorite = GlobalSettings.shared.isStarred(token)
      return CPNowPlayingImageButton(
        image: UIImage(systemName: isFavorite ? "star.fill" : "star")!
      ) { _ in
        Task { @MainActor in
          // If the star changed elsewhere since this glyph was drawn, redraw instead
          // of toggling, so the tap never does the opposite of what it showed.
          if GlobalSettings.shared.isStarred(token) == isFavorite {
            GlobalSettings.shared.toggleStarred(token)
          }
          onToggle()
        }
      }
    }

    @MainActor
    func updateNowPlayingButtons() {
      setupNowPlayingTemplate()
    }

    // MARK: - Timer

    /// Push the timer duration picker onto the Now Playing screen.
    @MainActor
    func showTimerOptions() {
      guard let interfaceController = currentInterfaceController else { return }
      let template = TimerOptionsTemplate.createTemplate()
      currentTimerTemplate = template
      interfaceController.pushTemplate(
        template, animated: true, completion: Self.logFailure(of: "show timer options"))
    }

    /// Pop the timer picker after a duration is chosen or the timer is canceled.
    @MainActor
    func popTimerOptions() {
      guard let interfaceController = currentInterfaceController else { return }
      currentTimerTemplate = nil
      interfaceController.popTemplate(
        animated: true, completion: Self.logFailure(of: "close timer options"))
    }

    /// Composes a "timer with a clock badge" glyph (SF Symbols has no
    /// timer.badge.clock), mirroring globe.badge.clock. The clear knockout ring
    /// keeps the badge readable after CarPlay's monochrome retint. Drawn at the car's
    /// scale in light and dark, so it follows the car's appearance.
    private static func timerBadgeClockImage() -> UIImage {
      let asset = UIImageAsset()
      var light: UIImage?
      for style in [UIUserInterfaceStyle.light, .dark] {
        let traits = UITraitCollection { traits in
          traits.userInterfaceStyle = style
          traits.displayScale = CarPlayArtwork.renderScale
        }
        var image = UIImage()
        traits.performAsCurrent { image = timerBadgeClockRender(traits: traits) }
        asset.register(image, with: traits)
        if style == .light { light = image }
      }
      return light ?? UIImage()
    }

    private static func timerBadgeClockRender(traits: UITraitCollection) -> UIImage {
      let side: CGFloat = 64
      let format = UIGraphicsImageRendererFormat(for: traits)
      format.opaque = false
      let renderer = UIGraphicsImageRenderer(
        size: CGSize(width: side, height: side), format: format)

      return renderer.image { context in
        func draw(_ name: String, in rect: CGRect, pointSize: CGFloat) {
          let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
          guard
            let symbol = UIImage(systemName: name, withConfiguration: config)?
              .withTintColor(
                UIColor.label.resolvedColor(with: traits), renderingMode: .alwaysOriginal)
          else { return }
          let size = symbol.size
          let scale = min(rect.width / size.width, rect.height / size.height)
          let fitted = CGSize(width: size.width * scale, height: size.height * scale)
          symbol.draw(
            in: CGRect(
              x: rect.midX - fitted.width / 2, y: rect.midY - fitted.height / 2,
              width: fitted.width, height: fitted.height))
        }

        draw("timer", in: CGRect(x: 0, y: 0, width: side, height: side), pointSize: side * 0.7)

        // Clock badge in the bottom-trailing corner, ringed by a clear knockout.
        let badge = side * 0.46
        let badgeRect = CGRect(x: side - badge, y: side - badge, width: badge, height: badge)
        context.cgContext.setBlendMode(.clear)
        context.cgContext.fillEllipse(in: badgeRect.insetBy(dx: -side * 0.04, dy: -side * 0.04))
        context.cgContext.setBlendMode(.normal)
        draw("clock.fill", in: badgeRect, pointSize: badge)
      }
    }
  }

#endif
