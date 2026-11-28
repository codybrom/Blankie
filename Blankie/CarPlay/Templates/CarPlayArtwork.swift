//
//  CarPlayArtwork.swift
//  Blankie
//
//  Created by Cody Bromley on 11/28/26.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import CoreMedia
  import UIKit

  /// Template images sized from CarPlay's runtime limits at the display's scale, with
  /// light and dark variants so HomeView and the car can switch appearance. Renders are
  /// cached, so unchanged rows don't redraw on every refresh.
  @MainActor
  enum CarPlayArtwork {
    private static var cache: [String: UIImage] = [:]

    /// Drops cached renders. The scale or accent may differ on the next connection.
    static func reset() {
      cache.removeAll()
    }

    /// A sound's symbol in a circle, accent-tinted while `highlighted`.
    static func soundIcon(for sound: Sound, highlighted: Bool, size: CGSize) -> UIImage {
      let key = "sound|\(sound.systemIconName)|\(highlighted)|\(size)|\(tintKey)"
      return cached(key, size: size) { size in
        let accent = UIColor.carPlayIconTint
        (highlighted ? accent.withAlphaComponent(0.3) : UIColor.systemGray.withAlphaComponent(0.15))
          .setFill()
        UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
        drawSymbol(
          sound.systemIconName, fallback: "speaker.wave.2", in: size, fraction: 0.5,
          color: highlighted ? accent : .secondaryLabel)
      }
    }

    /// An accent-tinted symbol with no background, for timer rows.
    static func glyph(_ systemName: String, size: CGSize) -> UIImage {
      let key = "glyph|\(systemName)|\(size)|\(tintKey)"
      return cached(key, size: size) { size in
        drawSymbol(systemName, fallback: "circle", in: size, fraction: 0.6, color: .carPlayIconTint)
      }
    }

    /// The pixel scale images render at: the host's own (2x on HomeView's panel).
    static var renderScale: CGFloat {
      CarPlayInterfaceController.shared.carDisplayScale
    }

    /// The size every row image is drawn at, so rows match. HomeView reports CarPlay's
    /// slot sizes but draws rows as larger cards, so it gets a bigger render.
    static var listIconSize: CGSize {
      let slot = CPListItem.maximumImageSize
      let side =
        CarPlayInterfaceController.shared.isHomeView ? 120 : max(70, min(slot.width, slot.height))
      return CGSize(width: side, height: side)
    }

    /// The Quick Mix tile size. HomeView's tiles are 200 points.
    static var gridIconSize: CGSize {
      CarPlayInterfaceController.shared.isHomeView
        ? CGSize(width: 200, height: 200) : CPGridTemplate.maximumGridButtonImageSize
    }

    /// `image` center-cropped to a square of `side` points at the display's scale.
    static func squared(_ image: UIImage, side: CGFloat, key: String) -> UIImage {
      let scale = renderScale
      let fullKey = "square|\(key)|\(side)|\(scale)"
      if let cachedImage = cache[fullKey] { return cachedImage }

      let format = UIGraphicsImageRendererFormat()
      format.scale = scale
      format.opaque = true
      let size = CGSize(width: side, height: side)
      let fill = max(side / image.size.width, side / image.size.height)
      let drawn = CGSize(width: image.size.width * fill, height: image.size.height * fill)
      let result = UIGraphicsImageRenderer(size: size, format: format).image { _ in
        image.draw(
          in: CGRect(
            x: (side - drawn.width) / 2, y: (side - drawn.height) / 2,
            width: drawn.width, height: drawn.height))
      }
      cache[fullKey] = result
      return result
    }

    /// HomeView's playback marking for a row. HomeView opens Now Playing once a marked
    /// row starts playback, and an already-playing row is marked as video, the only
    /// presentation HomeView lets the handler's Now Playing push through for. A car
    /// gets none (it would draw a play glyph on every row), so the handlers push Now
    /// Playing there themselves.
    static func playbackConfiguration(alreadyPlaying: Bool) -> CPPlaybackConfiguration? {
      guard CarPlayInterfaceController.shared.isHomeView else { return nil }
      guard alreadyPlaying else {
        return CPPlaybackConfiguration(
          preferredPresentation: .audio, playbackAction: .play, elapsedTime: .zero,
          duration: .zero)
      }
      return CPPlaybackConfiguration(
        preferredPresentation: .video, playbackAction: .play, elapsedTime: .zero,
        duration: .zero)
    }

    /// Changes with the accent the icons are tinted in, for callers' own change keys.
    static var tintKey: String {
      UIColor.carPlayIconTint.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        .description
    }

    private static func cached(
      _ key: String, size: CGSize, draw: (CGSize) -> Void
    ) -> UIImage {
      let scale = renderScale
      let fullKey = "\(key)|\(scale)"
      if let image = cache[fullKey] { return image }

      let asset = UIImageAsset()
      var light: UIImage?
      for style in [UIUserInterfaceStyle.light, .dark] {
        let traits = UITraitCollection { traits in
          traits.userInterfaceStyle = style
          traits.displayScale = scale
        }
        let format = UIGraphicsImageRendererFormat(for: traits)
        format.opaque = false
        var image = UIImage()
        traits.performAsCurrent {
          image = UIGraphicsImageRenderer(size: size, format: format).image { _ in draw(size) }
        }
        asset.register(image, with: traits)
        if style == .light { light = image }
      }

      let image = light ?? UIImage()
      cache[fullKey] = image
      return image
    }

    private static func drawSymbol(
      _ name: String, fallback: String, in size: CGSize, fraction: CGFloat, color: UIColor
    ) {
      let side = min(size.width, size.height) * fraction
      let config = UIImage.SymbolConfiguration(pointSize: side * 0.8, weight: .medium)
      guard
        let symbol = (UIImage(systemName: name) ?? UIImage(systemName: fallback))?
          .withConfiguration(config)
          .withTintColor(color.resolvedColor(with: .current), renderingMode: .alwaysOriginal)
      else { return }
      let fit = min(side / symbol.size.width, side / symbol.size.height)
      let drawn = CGSize(width: symbol.size.width * fit, height: symbol.size.height * fit)
      symbol.draw(
        in: CGRect(
          x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2,
          width: drawn.width, height: drawn.height))
    }
  }

#endif
