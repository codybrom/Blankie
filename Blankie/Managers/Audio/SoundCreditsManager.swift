//
//  SoundCreditsManager.swift
//  Blankie
//
//  Created by Cody Bromley on 1/10/25.
//

import Combine
import SwiftUI
import os

class SoundCreditsManager: ObservableObject {
  static let shared = SoundCreditsManager()
  @Published private(set) var credits: [SoundCredit] = []
  @Published private(set) var loadError: Error?
  private var soundDataMap: [String: SoundData] = [:]

  private init() {
    loadCredits()
  }

  private func loadCredits() {
    guard let url = Bundle.main.url(forResource: "sounds", withExtension: "json") else {
      Logger.sounds.error("Error: sounds.json not found in bundle")
      return
    }

    do {
      let data = try Data(contentsOf: url)
      let container = try JSONDecoder().decode(SoundsContainer.self, from: data)

      // Assigned synchronously so credits are ready once the singleton exists
      // (non-observing callers like resolvedCredit read them directly).
      soundDataMap = Dictionary(
        uniqueKeysWithValues: container.sounds.map { ($0.title, $0) })

      credits = container.sounds.map { sound in
        SoundCredit(
          name: sound.title,
          fileName: sound.fileName,
          soundName: sound.soundName,
          author: sound.author,
          license: License(rawValue: sound.license.lowercased()) ?? .cc0,
          soundUrl: URL(string: sound.soundUrl)
        )
      }
      // Kaleidoscopes credit the recordings their tones were measured from.
      credits += KaleidoscopeRecipe.bundled.map { recipe in
        SoundCredit(
          name: recipe.title,
          fileName: recipe.fileName,
          soundName: recipe.source.title,
          author: recipe.source.author,
          license: License(rawValue: recipe.source.license.lowercased()) ?? .cc0,
          soundUrl: recipe.source.url.flatMap { URL(string: $0) }
        )
      }
    } catch {
      Logger.sounds.error("Error loading sounds.json: \(error, privacy: .public)")
      loadError = error
    }
  }

  func getAuthor(for soundTitle: String) -> String? {
    return soundDataMap[soundTitle]?.author
  }

  func getSubtitle(for soundTitle: String) -> String? {
    return soundDataMap[soundTitle]?.subtitle
  }

  func getDescription(for soundTitle: String) -> String? {
    return soundDataMap[soundTitle]?.description
  }

  func getSoundData(for soundTitle: String) -> SoundData? {
    return soundDataMap[soundTitle]
  }
}

/// A display-ready credit, resolved from sounds.json (built-in) or `CustomSoundData` (custom).
struct ResolvedSoundCredit {
  /// A sentence about the recording itself (built-in sounds only).
  let description: String?
  let workTitle: String?
  let workUrl: URL?
  let author: String?
  let license: License?
  let customLicenseUrl: URL?
  /// True when the sound is a new work made from the credited one, so the credit
  /// names what it was remixed from and not the sound itself.
  var isRemix = false

  /// The canonical license URL, or the user-supplied one for custom licenses.
  var licenseUrl: URL? {
    license?.url ?? customLicenseUrl
  }
}

extension Sound {
  /// A short localized caption ("Soft, steady rainfall"), for built-in sounds and
  /// Kaleidoscopes.
  /// Looked up by original title so a renamed built-in still resolves.
  @MainActor var localizedSubtitle: String? {
    if let kaleidoscope = self as? KaleidoscopeSound {
      return kaleidoscope.recipe.subtitle.map {
        NSLocalizedString($0, comment: "Kaleidoscope subtitle caption")
      }
    }
    guard !isCustom,
      let subtitle = SoundCreditsManager.shared.getSubtitle(for: originalTitle),
      !subtitle.isEmpty
    else { return nil }
    return NSLocalizedString(subtitle, comment: "Built-in sound subtitle caption")
  }

  /// The credited author to display for this sound, or `nil` when there isn't
  /// one. Custom sounds use their stored credit. Built-in sounds look the author
  /// up by their original title. Empty strings are treated as absent.
  @MainActor var creditedAuthor: String? {
    if isCustom {
      guard let dataID = customSoundDataID,
        let data = CustomSoundManager.shared.getCustomSound(by: dataID),
        let author = data.creditAuthor, !author.isEmpty
      else { return nil }
      return author
    }
    guard let author = SoundCreditsManager.shared.getAuthor(for: originalTitle),
      !author.isEmpty
    else { return nil }
    return author
  }

  /// The credit to display for this sound, or `nil` when there's nothing to credit.
  @MainActor var resolvedCredit: ResolvedSoundCredit? {
    if isCustom {
      guard let data = customSoundData else { return nil }

      // Explicit credit fields first, then ID3 metadata captured at import.
      let id3Title = nonEmpty(data.id3Title)
      let author = nonEmpty(data.creditAuthor) ?? nonEmpty(data.id3Artist)
      let sourceUrl = nonEmpty(data.creditSourceUrl) ?? nonEmpty(data.id3Url)
      let license = License(rawValue: data.creditLicenseType)

      // The original filename is only a fallback display title, and alone it
      // isn't a credit worth surfacing.
      guard id3Title != nil || author != nil || sourceUrl != nil || license != nil else {
        return nil
      }
      return ResolvedSoundCredit(
        description: nil,
        workTitle: id3Title ?? nonEmpty(data.originalFileName),
        workUrl: sourceUrl.flatMap { URL(string: $0) },
        author: author,
        license: license,
        customLicenseUrl: nonEmpty(data.creditCustomLicenseUrl).flatMap { URL(string: $0) }
      )
    }

    guard let credit = SoundCreditsManager.shared.credits.first(where: { $0.name == originalTitle })
    else { return nil }
    // A Kaleidoscope plays tones measured from a recording, never the recording.
    let isRemix = self is KaleidoscopeSound
    return ResolvedSoundCredit(
      description: nonEmpty(SoundCreditsManager.shared.getDescription(for: originalTitle))
        .map { NSLocalizedString($0, comment: "Built-in sound description") },
      workTitle: credit.soundName,
      workUrl: credit.soundUrl,
      author: credit.author,
      license: credit.license,
      customLicenseUrl: nil,
      isRemix: isRemix
    )
  }

  private func nonEmpty(_ value: String?) -> String? {
    guard let value, !value.isEmpty else { return nil }
    return value
  }
}
