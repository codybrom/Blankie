//
//  WhatsNewView.swift
//  Blankie
//
//  Created by Cody Bromley on 10/28/26.
//

import SwiftUI
import Translation
import os

/// Release highlights in English, translated on device when the app runs in another
/// language. An installed language translates on open. Otherwise a button asks
/// first, since translating starts the system's language download prompt.
struct WhatsNewView: View {
  private let globalSettings = GlobalSettings.shared
  @State private var translations: [String: String] = [:]
  @State private var showsOriginal = false
  @State private var availability: LanguageAvailability.Status?
  @State private var configuration: TranslationSession.Configuration?
  @State private var translationFailed = false

  private let appLanguage = Bundle.main.appLanguage

  private var isTranslated: Bool { !translations.isEmpty && !showsOriginal }

  private var accent: Color { globalSettings.customAccentColor ?? .accentColor }

  /// Shown as a sheet: closes it from the pinned Continue button. Pushed pages pass nil.
  var onContinue: (() -> Void)?

  @State private var selectedVersion = WhatsNew.latestVersion

  private var selectedRelease: WhatsNewRelease {
    WhatsNew.releases.first { $0.version == selectedVersion } ?? WhatsNew.releases[0]
  }

  /// The website's changelog at the selected release. Its anchors use the full version ("v2.2.0").
  private var changelogURL: URL {
    URL(string: "https://blankie.rest/changelog/#v\(selectedVersion).0")!
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        translationControl
        ForEach(selectedRelease.items) { item in
          itemRow(item)
        }
        Link(destination: changelogURL) {
          Text("\(Text("Full Changelog")) \(Image(systemName: "arrow.up.right"))")
        }
        .font(.subheadline)
        .tint(accent)
        .handCursor()
        .accessibilityLabel(Text("Full Changelog"))
        #if DEBUG
          // Testing only: brings the Library card back after it's been seen or closed.
          Button {
            Task { await WhatsNew.resetForTesting() }
          } label: {
            Label {
              Text(verbatim: "Show Card Again")
            } icon: {
              Image(systemName: "ladybug.fill")
            }
          }
          .buttonStyle(.bordered)
          .tint(.orange)
        #endif
      }
      .padding(.horizontal, 24)
      .padding(.top, 20)
      .padding(.bottom, 24)
      .frame(maxWidth: 600, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    // A solid top edge: a soft fade leaves rows showing through the title and chips.
    // The bottom draws its own fade behind Continue.
    .scrollEdgeEffectStyle(.hard, for: .top)
    .scrollEdgeEffectHidden(onContinue != nil, for: .bottom)
    .safeAreaBar(edge: .top) { header }
    .safeAreaBar(edge: .bottom) {
      if let onContinue {
        Button(action: onContinue) {
          Text("Continue")
            .font(.headline)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        // Rows fade out into the background above Continue instead of running under it.
        .background {
          Rectangle()
            .fill(.background)
            .mask {
              LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5)],
                startPoint: .top, endPoint: .bottom)
            }
            .padding(.top, -32)
            .ignoresSafeArea(edges: .bottom)
        }
      }
    }
    #if os(macOS)
      // Esc closes the sheet like Return does, as on any Mac sheet.
      .onExitCommand { onContinue?() }
    #endif
    // The header carries the title. This one names the page for VoiceOver and the back button.
    .navigationTitle("What’s New")
    #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) { Color.clear }
      }
      // A sheet has nothing for the bar to hold: Continue closes it.
      .toolbarVisibility(onContinue == nil ? .automatic : .hidden, for: .navigationBar)
    #endif
    .task { await prepareTranslation() }
    // Off the main actor: the session isn't Sendable and translates concurrently.
    .translationTask(configuration) {
      @concurrent [
        sources = Array(Set(WhatsNew.allText)), translations = $translations,
        failed = $translationFailed
      ] session in
      let requests = sources.map {
        TranslationSession.Request(sourceText: $0, clientIdentifier: $0)
      }
      do {
        var result: [String: String] = [:]
        for response in try await session.translations(from: requests) {
          if let source = response.clientIdentifier { result[source] = response.targetText }
        }
        await MainActor.run { translations.wrappedValue = result }
      } catch {
        // A declined download or unsupported pair leaves the English in place,
        // and the Translate button comes back.
        Logger.ui.error("What's New translation failed: \(error, privacy: .public)")
        await MainActor.run { failed.wrappedValue = true }
      }
    }
    .onAppear { WhatsNew.markLatestSeen() }
  }

  /// The page title over a row of version chips, pinned while the items scroll.
  private var header: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("What’s New in Blankie")
        .font(.largeTitle.bold())
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, 24)
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(WhatsNew.releases) { release in
            let selected = release.version == selectedVersion
            Button {
              selectedVersion = release.version
            } label: {
              Text(verbatim: release.version)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 6)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(selected ? accent : .secondary)
            .handCursor()
            .accessibilityLabel(Text("Version \(release.version)"))
            .accessibilityAddTraits(selected ? .isSelected : [])
          }
        }
        .padding(.horizontal, 24)
      }
    }
    .padding(.top, 20)
    .padding(.bottom, 8)
    .frame(maxWidth: 600, alignment: .leading)
    .frame(maxWidth: .infinity)
  }

  private func itemRow(_ item: WhatsNewItem) -> some View {
    HStack(alignment: .top, spacing: 18) {
      Image(systemName: item.systemImage)
        .font(.system(size: 34))
        .foregroundStyle(accent)
        .frame(width: 48)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: shown(item.title))
            .font(.headline)
          Text(verbatim: shown(item.detail))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        if let link = item.link {
          Link(destination: link) {
            Text("\(Text("Learn More")) \(Image(systemName: "arrow.up.right"))")
          }
          .font(.subheadline)
          .tint(accent)
          .handCursor()
          // Without the arrow's name, and with the feature as context in the Links rotor.
          .accessibilityLabel(Text("Learn More"))
          .accessibilityHint(Text(verbatim: shown(item.title)))
          .padding(.top, 2)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder
  private var translationControl: some View {
    if !translations.isEmpty {
      HStack(spacing: 6) {
        Image(systemName: "translate")
          .accessibilityHidden(true)
        Text(isTranslated ? "Translated on your device" : "Original English")
        Button(isTranslated ? "Show Original" : "Show Translation") {
          showsOriginal.toggle()
        }
        .buttonStyle(.borderless)
        .handCursor()
      }
      .font(.footnote)
      .foregroundStyle(.secondary)
    } else if translationFailed || (availability == .supported && configuration == nil) {
      Button {
        translationFailed = false
        if configuration == nil {
          configuration = TranslationSession.Configuration(
            source: .english, target: appLanguage)
        } else {
          // Runs the translation task again with the same languages.
          configuration?.invalidate()
        }
      } label: {
        Label(
          "Translate to \(Locale.current.localizedString(forIdentifier: appLanguage.minimalIdentifier) ?? appLanguage.minimalIdentifier)",
          systemImage: "translate")
      }
      .buttonStyle(.bordered)
      .handCursor()
    } else if availability == .unsupported {
      // Apple can't translate this language (Hungarian today), so say the English is on purpose.
      Label("Original English", systemImage: "translate")
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
  }

  private func shown(_ text: String) -> String {
    isTranslated ? translations[text] ?? text : text
  }

  private func prepareTranslation() async {
    guard let status = await Bundle.main.englishTranslationStatus() else { return }
    availability = status
    if status == .installed {
      configuration = TranslationSession.Configuration(source: .english, target: appLanguage)
    }
  }
}

extension Locale.Language {
  nonisolated static let english = Locale.Language(identifier: "en")
}

extension Bundle {
  /// Whether Apple can translate English into the app's language. Nil when the app runs
  /// in English.
  func englishTranslationStatus() async -> LanguageAvailability.Status? {
    guard appLanguage.languageCode != .english else { return nil }
    return await LanguageAvailability().status(from: .english, to: appLanguage)
  }
}

#Preview("Pushed from Settings") {
  NavigationStack { WhatsNewView() }
}

#Preview("Sheet") {
  NavigationStack { WhatsNewView(onContinue: {}) }
}
