//
//  PresetOnboardingSheet.swift
//  Blankie
//
//  Created by Cody Bromley on 10/23/25.
//

import SwiftUI
import os

/// Interactive onboarding sheet that guides users through creating their first preset
struct PresetOnboardingSheet: View {
  @Binding var isPresented: Bool
  private let audioManager = AudioManager.shared
  @ObservedObject private var onboardingManager = OnboardingManager.shared
  private let globalSettings = GlobalSettings.shared
  @State private var currentStep = 0
  @State private var selectedSounds: Set<String> = []
  @State private var presetName = ""
  @State private var previewingSound: String?
  @State private var isGeneratingName = false
  @State private var aiAvailable = false
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private let steps = OnboardingStep.allSteps

  /// `initialStep` lets previews open on a later step.
  init(isPresented: Binding<Bool>, initialStep: Int = 0) {
    _isPresented = isPresented
    _currentStep = State(initialValue: initialStep)
  }

  // macOS resolves text styles smaller than iOS (body is 13pt vs 17pt), so
  // the onboarding copy steps up one style there to read well at sheet scale.
  #if os(macOS)
    private let titleFont: Font = .largeTitle.weight(.bold)
    private let descriptionFont: Font = .title3
    private let promptFont: Font = .title3.weight(.semibold)
    private let detailFont: Font = .body
    private let hintFont: Font = .callout
  #else
    private let titleFont: Font = .title.weight(.bold)
    private let descriptionFont: Font = .body
    private let promptFont: Font = .headline
    private let detailFont: Font = .subheadline
    private let hintFont: Font = .caption
  #endif

  var body: some View {
    NavigationStack {
      ZStack {
        LinearGradient(
          colors: [
            (globalSettings.customAccentColor ?? .accentColor).opacity(0.1),
            (globalSettings.customAccentColor ?? .accentColor).opacity(0.05),
          ],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 0) {
          progressIndicator

          #if os(macOS)
            // macOS TabView renders visible tab chrome, so show the current step directly
            stepView(for: steps[currentStep], at: currentStep)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
              .animation(.easeInOut, value: currentStep)
          #else
            TabView(selection: $currentStep) {
              ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                stepView(for: step, at: index)
                  .tag(index)
              }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: currentStep)
          #endif

          navigationButtons
        }
      }
      #if !os(macOS)
        .navigationBarHidden(true)
      #endif
      .onChange(of: currentStep) { _, newStep in
        // Stop sound previews when leaving sound selection step
        if newStep != 2 {  // step 2 is selectSounds
          stopAllPreviews()
        }
        // Generate AI name suggestion when entering namePreset step
        if newStep == 3 {  // step 3 is namePreset
          Task {
            await generateInitialNameSuggestion()
          }
        }
      }
      .onAppear {
        aiAvailable = AIPresetNameGenerator.isAvailable
      }
    }
    // Only Skip (or finishing) dismisses: no swipe-down or click-outside.
    .interactiveDismissDisabled()
    #if os(macOS)
      .frame(width: 500, height: 640)
    #else
      // Page-sized on iPad so the paged flow fills the canvas (no-op on iPhone).
      .presentationSizing(.page)
    #endif
  }

  // MARK: - Step Views

  /// At accessibility text sizes a step doesn't fit on screen, so it scrolls.
  @ViewBuilder
  private func stepView(for step: OnboardingStep, at _: Int) -> some View {
    if dynamicTypeSize.isAccessibilitySize {
      ScrollView {
        stepContent(for: step)
          .padding(.horizontal, 20)
          .padding(.vertical, 24)
      }
    } else {
      VStack(alignment: .leading, spacing: 24) {
        Spacer()
        stepContent(for: step)
        Spacer()
      }
      .padding(.horizontal, 35)
    }
  }

  private func stepContent(for step: OnboardingStep) -> some View {
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 24) {
        step.imageView
          .font(.system(size: 80))
          .symbolRenderingMode(.palette)
          .foregroundStyle(
            LinearGradient(
              colors: [
                globalSettings.customAccentColor ?? .accentColor,
                (globalSettings.customAccentColor ?? .accentColor).opacity(0.7),
              ],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .symbolEffect(
            .breathe.pulse.byLayer, options: .repeat(.continuous).speed(0.8),
            isActive: step == .welcome
          )
          .padding(.bottom, 8)
          .accessibilityHidden(true)

        Text(step.title)
          .font(titleFont)
          .multilineTextAlignment(.leading)

        Text(
          step == .complete && !presetName.isEmpty
            ? String(localized: "“\(presetName)” is ready!")
            : step.description
        )
        .font(descriptionFont)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
      }

      Group {
        switch step {
        case .welcome:
          welcomeContent
        case .chooseColor:
          colorPickerContent
        case .selectSounds:
          soundSelectionContent
        case .namePreset:
          namePresetContent
        case .complete:
          completionContent
        }
      }
      .padding(.top, 24)
    }
  }

  // MARK: - Step Content

  private var welcomeContent: some View {
    VStack(alignment: .leading, spacing: 16) {
      Label("No ads, trackers or subscriptions", systemImage: "hand.raised.fill")
      Label("Listen offline, anytime and anywhere", systemImage: "wifi.slash")
      Label("Add your own sounds and backgrounds", systemImage: "music.note.list")
    }
    .font(detailFont)
  }

  private var colorPickerContent: some View {
    VStack(spacing: 8) {
      Text("Drag the slider to pick a color")
        .font(promptFont)

      SpectrumColorPicker(
        selectedColor: Binding(
          get: { GlobalSettings.shared.customAccentColor ?? .blue },
          set: { GlobalSettings.shared.customAccentColor = $0 }
        ))
    }
  }

  private var soundSelectionContent: some View {
    VStack(spacing: 16) {
      Text("Select at least 2 sounds")
        .font(hintFont)
        .foregroundStyle(selectedSounds.count >= 2 ? Color.secondary : Color.red)

      // The whole step scrolls at accessibility sizes, so the list joins that scroll.
      if dynamicTypeSize.isAccessibilitySize {
        soundList
      } else {
        ScrollView { soundList }
          .frame(maxHeight: 300)
      }
    }
  }

  private var soundList: some View {
    LazyVStack(spacing: 12) {
      ForEach(audioManager.sounds.filter { !$0.isCustom }.sortedByLocalizedTitle()) { sound in
        soundSelectionRow(for: sound)
      }
    }
    // Accessibility sizes give the names the full width.
    .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 0 : 20)
  }

  private func soundSelectionRow(for sound: Sound) -> some View {
    let isSelected = selectedSounds.contains(sound.fileName)

    return Button {
      withAnimation(.spring(response: 0.3)) {
        if isSelected {
          selectedSounds.remove(sound.fileName)
        } else {
          selectedSounds.insert(sound.fileName)
        }
      }
    } label: {
      HStack(spacing: 12) {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 22))
          .foregroundStyle(
            isSelected
              ? (globalSettings.customAccentColor ?? .accentColor) : .secondary.opacity(0.5)
          )
          .accessibilityHidden(true)

        if !dynamicTypeSize.isAccessibilitySize {
          Image(systemName: sound.systemIconName)
            .font(.system(size: 20))
            .foregroundStyle(isSelected ? .primary : .secondary)
            .accessibilityHidden(true)
        }

        VStack(alignment: .leading, spacing: 4) {
          Text(sound.localizedTitle)
            .font(.body)
            .foregroundStyle(.primary)
        }

        Spacer()

        Button {
          togglePreview(for: sound)
        } label: {
          Image(systemName: previewingSound == sound.fileName ? "stop.fill" : "play.fill")
            .font(.system(size: 14))
            .foregroundStyle(previewingSound == sound.fileName ? .primary : .secondary)
            .padding(8)
            .background(Color.secondary.opacity(0.1))
            .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
          previewingSound == sound.fileName ? Text("Stop Preview") : Text("Preview"))
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(
        RoundedRectangle(cornerRadius: 12)
          .fill(
            isSelected
              ? (globalSettings.customAccentColor ?? .accentColor).opacity(0.1)
              : Color.secondary.opacity(0.05)
          )
          .strokeBorder(
            isSelected
              ? (globalSettings.customAccentColor ?? .accentColor).opacity(0.3) : Color.clear,
            lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(sound.localizedTitle))
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }

  private var namePresetContent: some View {
    VStack(spacing: 20) {
      TextField("e.g., Mindful Meditation", text: $presetName)
        .textFieldStyle(.roundedBorder)
        .font(.title3)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)

      if aiAvailable {
        Button {
          Task {
            await regenerateNameSuggestion()
          }
        } label: {
          if isGeneratingName {
            HStack(spacing: 8) {
              ProgressView()
                .progressViewStyle(CircularProgressViewStyle())
                .scaleEffect(0.8)
              Text("Generating with Apple Intelligence…")
            }
          } else {
            Label("Generate Another Name", systemImage: "sparkles")
          }
        }
        .buttonStyle(.bordered)
        .disabled(isGeneratingName)
      }

      if !selectedSounds.isEmpty {
        VStack(spacing: 8) {
          Text("Your preset will include")
            .font(.caption)
            .foregroundStyle(.secondary)

          HStack(spacing: 8) {
            let chips = audioManager.sounds.filter { selectedSounds.contains($0.fileName) }
            ForEach(chips.prefix(5)) { sound in
              Text(sound.localizedTitle)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background((globalSettings.customAccentColor ?? .accentColor).opacity(0.2))
                .clipShape(Capsule())
            }
            if chips.count > 5 {
              Text("+\(chips.count - 5) more")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
          }
        }
        .padding(.top, 12)
        .frame(maxWidth: .infinity)
      }
    }
  }

  @ViewBuilder
  private var completionContent: some View {
    if !presetName.isEmpty {
      VStack(alignment: .leading, spacing: 16) {
        Text("What’s next?")
          .font(promptFont)
        VStack(alignment: .leading, spacing: 12) {
          Label("Mix sounds with individual volume controls", systemImage: "slider.horizontal.3")
          Label("Import your own sounds and backgrounds", systemImage: "square.and.arrow.down")
          Label("Set a timer to fade out automatically", systemImage: "timer")
        }
        .font(detailFont)
        .foregroundStyle(.secondary)
        .padding(.top, 8)
      }
    }
  }

  // MARK: - UI Components

  /// Glass-prominent buttons keep a white label even on light accents, so the
  /// label color is chosen against the tint explicitly.
  private var accentContrastLabel: Color {
    (globalSettings.customAccentColor ?? .accentColor).contrastingLabel
  }

  private var progressIndicator: some View {
    HStack(spacing: 8) {
      ForEach(0..<steps.count, id: \.self) { index in
        Capsule()
          .fill(
            index <= currentStep
              ? (globalSettings.customAccentColor ?? .accentColor) : Color.secondary.opacity(0.3)
          )
          .frame(height: 4)
          .animation(.spring(response: 0.3), value: currentStep)
      }
    }
    .padding(.horizontal, 40)
    .padding(.top, 20)
    .padding(.bottom, 16)
    .accessibilityHidden(true)
  }

  private var navigationButtons: some View {
    // One row when the labels fit on a line each. Otherwise the main button
    // takes a row of its own, and at the largest text sizes each button does.
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) {
        skipButton()
        backButton()
        Spacer(minLength: 16)
        forwardButton()
      }
      VStack(alignment: .trailing, spacing: 12) {
        forwardButton()
        HStack(spacing: 16) {
          skipButton()
          backButton()
          Spacer(minLength: 0)
        }
      }
      VStack(alignment: .trailing, spacing: 12) {
        forwardButton(oneLine: false)
        backButton(oneLine: false)
        skipButton(oneLine: false)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, 24)
    .padding(.vertical, 20)
    .background(.ultraThinMaterial)
    .tint(globalSettings.customAccentColor ?? .accentColor)
  }

  /// Skip is always available, and Escape triggers it.
  private func skipButton(oneLine: Bool = true) -> some View {
    Button {
      skipOnboarding()
    } label: {
      Text("Skip").fixedSize(horizontal: oneLine, vertical: !oneLine)
    }
    .buttonStyle(.bordered)
    .keyboardShortcut(.cancelAction)
  }

  @ViewBuilder
  private func backButton(oneLine: Bool = true) -> some View {
    if currentStep > 0 {
      Button {
        withAnimation {
          currentStep -= 1
        }
      } label: {
        Label("Back", systemImage: "chevron.left")
          .font(.body)
          .fixedSize(horizontal: oneLine, vertical: !oneLine)
      }
      .buttonStyle(.bordered)
    }
  }

  @ViewBuilder
  private func forwardButton(oneLine: Bool = true) -> some View {
    if currentStep < steps.count - 1 {
      Button {
        withAnimation {
          if currentStep == 2 && selectedSounds.count < 2 {
            // Don't allow progression without selecting at least 2 sounds
            return
          }
          if currentStep == 3 && presetName.isEmpty {
            // Don't allow progression without preset name
            return
          }
          currentStep += 1
        }
      } label: {
        Label(currentStep == 0 ? "Get Started" : "Next", systemImage: "chevron.right")
          .font(.body)
          .foregroundStyle(accentContrastLabel)
          .labelStyle(.trailingIcon)
          .fixedSize(horizontal: oneLine, vertical: !oneLine)
      }
      .buttonStyle(.glassProminent)
      .disabled(
        (currentStep == 2 && selectedSounds.count < 2) || (currentStep == 3 && presetName.isEmpty)
      )
    } else {
      Button {
        createPreset()
      } label: {
        Label("Create Preset", systemImage: "checkmark")
          .font(.body.weight(.semibold))
          .foregroundStyle(accentContrastLabel)
          .fixedSize(horizontal: oneLine, vertical: !oneLine)
      }
      .buttonStyle(.glassProminent)
      .disabled(presetName.isEmpty)
    }
  }

  // MARK: - Actions

  private func skipOnboarding() {
    stopAllPreviews()
    onboardingManager.completeOnboarding()
    dismiss()
  }

  private func togglePreview(for sound: Sound) {
    // Preview mode plays the sound without touching singleSound, so the mixer
    // behind the sheet stays static and no single sound token persists.
    if previewingSound == sound.fileName {
      audioManager.exitPreviewMode()
      previewingSound = nil
    } else {
      if previewingSound != nil {
        audioManager.exitPreviewMode()
      }
      audioManager.enterPreviewMode(for: sound)
      previewingSound = sound.fileName
    }
  }

  private func stopAllPreviews() {
    if previewingSound != nil {
      audioManager.exitPreviewMode()
    }
    previewingSound = nil
  }

  private func generateInitialNameSuggestion() async {
    let selectedTitles = audioManager.sounds.sortedByLocalizedTitle()
      .filter { selectedSounds.contains($0.fileName) }
      .map(\.localizedTitle)
    guard !selectedTitles.isEmpty else { return }

    isGeneratingName = true
    let suggestion = await AIPresetNameGenerator.generateName(
      from: selectedTitles, allowVariation: false)
    await MainActor.run {
      if presetName.isEmpty {
        presetName = suggestion
      }
      isGeneratingName = false
    }
  }

  private func regenerateNameSuggestion() async {
    guard !isGeneratingName else { return }
    let selectedTitles = audioManager.sounds.sortedByLocalizedTitle()
      .filter { selectedSounds.contains($0.fileName) }
      .map(\.localizedTitle)
    guard !selectedTitles.isEmpty else { return }

    isGeneratingName = true
    let suggestion = await AIPresetNameGenerator.generateName(
      from: selectedTitles, allowVariation: true)
    await MainActor.run {
      presetName = suggestion
      isGeneratingName = false
    }
  }

  private func createPreset() {
    Task {
      do {
        let currentVersion =
          Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let orderedSounds = audioManager.sounds.sortedByLocalizedTitle()
        let selectedSoundStates =
          orderedSounds
          .filter { selectedSounds.contains($0.fileName) }
          .map { sound in
            PresetState(
              fileName: sound.fileName,
              isSelected: true,
              volume: sound.volume
            )
          }

        let customPresetsCount = PresetManager.shared.presets.filter { !$0.isDefault }.count

        let newPreset = Preset(
          id: UUID(),
          name: presetName,
          soundStates: selectedSoundStates,
          isDefault: false,
          createdVersion: currentVersion,
          lastModifiedVersion: currentVersion,
          soundOrder: nil,
          creatorName: nil,
          artworkId: nil,
          animatedArtwork: nil,
          staticArtworkPath: nil,
          order: customPresetsCount
        )

        var currentPresets = PresetManager.shared.presets
        currentPresets.append(newPreset)
        PresetManager.shared.setPresets(currentPresets)
        PresetManager.shared.updateCustomPresetStatus()
        PresetManager.shared.savePresets()

        // Rerun from Settings, an unsaved mix, single sound or Quick Mix may be playing.
        // Leave them first, like an import, so the new preset applies cleanly.
        AudioManager.shared.leaveTransientModes()
        try PresetManager.shared.applyPreset(newPreset)

        onboardingManager.completeOnboarding()

        // Land the user on their new preset (the roots navigate and reset
        // this: iPhone pushes the mixer, macOS closes the Settings pane).
        AppState.shared.onboardingCreatedPreset = true

        dismiss()
      } catch {
        Logger.ui.error(
          "PresetOnboardingSheet: Failed to create preset: \(error, privacy: .public)")
      }
    }
  }
}

// MARK: - Onboarding Step Model

enum OnboardingStep {
  case welcome
  case chooseColor
  case selectSounds
  case namePreset
  case complete

  var title: String {
    switch self {
    case .welcome:
      return String(localized: "Welcome to Blankie")
    case .chooseColor:
      return String(localized: "Yours To Keep")
    case .selectSounds:
      return String(localized: "Make Some Noise")
    case .namePreset:
      return String(localized: "Name Your Preset")
    case .complete:
      return String(localized: "Start Listening!")
    }
  }

  var description: String {
    switch self {
    case .welcome:
      return String(
        localized: "Blankie lets you mix your own soundscapes to focus, relax and sleep better.")
    case .chooseColor:
      return String(
        localized: "Let’s start by choosing an accent color. You can change this anytime.")
    case .selectSounds:
      return String(localized: "Pick some sounds for your first mix")
    case .namePreset:
      return String(
        localized:
          "What kind of mood or activity is this preset for? You can always change it later.")
    case .complete:
      return String(localized: "Your preset is ready!")
    }
  }

  var icon: String {
    switch self {
    case .welcome:
      return "blankie.symbol"
    case .chooseColor:
      return "paintpalette.fill"
    case .selectSounds:
      return "music.note.list"
    case .namePreset:
      return "textformat"
    case .complete:
      return "party.popper.fill"
    }
  }

  @ViewBuilder
  var imageView: some View {
    switch self {
    case .welcome:
      Image("blankie.symbol")
    default:
      Image(systemName: icon)
    }
  }

  static var allSteps: [OnboardingStep] {
    [.welcome, .chooseColor, .selectSounds, .namePreset, .complete]
  }
}

// MARK: - Trailing Icon Label Style

struct TrailingIconLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack {
      configuration.title
      configuration.icon
    }
  }
}

extension LabelStyle where Self == TrailingIconLabelStyle {
  static var trailingIcon: TrailingIconLabelStyle {
    TrailingIconLabelStyle()
  }
}

// MARK: - Previews

#Preview {
  NavigationStack {
    PresetOnboardingSheet(isPresented: .constant(true))
  }
}

#Preview("Sounds") {
  PresetOnboardingSheet(isPresented: .constant(true), initialStep: 2)
}

#Preview("Sounds, largest text") {
  PresetOnboardingSheet(isPresented: .constant(true), initialStep: 2)
    .environment(\.dynamicTypeSize, .accessibility5)
}

#Preview("Last step, largest text") {
  PresetOnboardingSheet(isPresented: .constant(true), initialStep: 4)
    .environment(\.dynamicTypeSize, .accessibility5)
}
