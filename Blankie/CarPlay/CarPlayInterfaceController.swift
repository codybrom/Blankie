//
// CarPlayInterfaceController.swift
// Blankie
//
// Created by Cody Bromley on 6/7/25.
//

import os

#if CARPLAY_ENABLED && canImport(CarPlay)

  import AVFAudio
  @preconcurrency import CarPlay
  import Combine
  import Observation
  import SwiftData
  import SwiftUI

  class CarPlayInterfaceController: NSObject, ObservableObject, CPNowPlayingTemplateObserver {
    static let shared = CarPlayInterfaceController()

    @Published private(set) var isConnected = false
    /// Whether the host is Apple HomeView rather than a car: no car audio output and
    /// no screen size.
    /// HomeView sizes rows by section, so its lists skip letter sections.
    private(set) var isHomeView = false
    private var routeObserver: NSObjectProtocol?
    private var interfaceController: CPInterfaceController?
    private var cancellables = Set<AnyCancellable>()
    private var timerActiveObservation: Task<Void, Never>?
    private var quickMixObservation: Task<Void, Never>?
    private var accentObservation: Task<Void, Never>?
    private var starredItemsObservation: Task<Void, Never>?
    private var globalPlayingObservation: Task<Void, Never>?
    private var singleSoundObservation: Task<Void, Never>?
    private var playbackStateObservation: Task<Void, Never>?
    private var currentPresetObservation: Task<Void, Never>?
    private var presetsObservation: Task<Void, Never>?

    private var homeTemplate: CPListTemplate?
    private var presetsTemplate: CPListTemplate?
    /// The tile grid in a car, or the tile shelf on HomeView.
    private var quickMixTemplate: CPTemplate?
    private var soundsTemplate: CPListTemplate?
    var currentEditTemplate: CPListTemplate?
    /// The preset the open edit stack was built for.
    var currentEditPresetID: UUID?
    var currentTimerTemplate: CPListTemplate?

    var currentInterfaceController: CPInterfaceController? {
      return interfaceController
    }

    var quickMixSoundFileNames: [String] {
      return GlobalSettings.shared.quickMixSoundFileNames
    }

    /// The car display's pixel scale, for rendering template images at the right
    /// resolution. Falls back to 2x before the interface controller connects.
    var carDisplayScale: CGFloat {
      interfaceController?.carTraitCollection.displayScale ?? 2
    }

    override private init() {
      super.init()
      observeAudioManagerChanges()
      observePresetManagerChanges()
    }

    @MainActor
    func setInterfaceController(_ controller: CPInterfaceController, isHomeView: Bool) {
      Logger.carPlay.debug("CarPlay: Setting interface controller...")
      interfaceController = controller
      self.isHomeView = isHomeView
      isConnected = true

      // Re-register on the shared template in case this is a reconnect.
      CPNowPlayingTemplate.shared.remove(self)
      CPNowPlayingTemplate.shared.add(self)

      // A car's audio output can appear only once the session activates, after
      // connect guessed HomeView. Each route change gets a chance to correct that.
      if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
      routeObserver = NotificationCenter.default.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { _ in
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
          .map(\.portType.rawValue).joined(separator: ",")
        Logger.carPlay.debug("CarPlay: Route changed, outputs \(outputs, privacy: .public)")
        Task { @MainActor in CarPlayInterfaceController.shared.switchToCarIfCarAudio() }
      }

      // Set the root synchronously. Built-ins and presets load at app launch, so
      // custom sounds can finish afterward.
      Logger.carPlay.debug("CarPlay: Setting up interface...")
      setupTabBarInterface()

      // Load custom sounds in the background, then refresh the templates.
      Task { @MainActor in
        Logger.carPlay.debug("CarPlay: Starting background app initialization...")
        await initializeCarPlayApp()
        updateAllTemplates()
      }

      NotificationCenter.default.post(
        name: NSNotification.Name("CarPlayConnectionChanged"),
        object: nil,
        userInfo: ["isConnected": true]
      )
    }

    /// Rebuilds with the car layout if a scene taken for HomeView turns out to have a
    /// car output (HomeView plays over AirPlay and never has one). Returns whether it did.
    @MainActor
    @discardableResult
    func switchToCarIfCarAudio() -> Bool {
      guard isConnected, isHomeView, SpatialSessionManager.isCarAudioRouteActive else {
        return false
      }
      Logger.carPlay.notice("CarPlay: Car audio output appeared, switching to the car layout")
      isHomeView = false
      AudioManager.shared.setCarPlayConnected(true, isHomeView: false)
      setupTabBarInterface()
      return true
    }

    @MainActor
    func disconnect() {
      if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
      routeObserver = nil
      CPNowPlayingTemplate.shared.remove(self)
      currentTimerTemplate = nil
      interfaceController = nil
      isConnected = false

      // Drop the templates so the observers stop rebuilding them on the phone.
      homeTemplate = nil
      presetsTemplate = nil
      quickMixTemplate = nil
      soundsTemplate = nil
      currentEditTemplate = nil
      currentEditPresetID = nil
      CarPlayArtwork.reset()

      // Leaving Blankie on HomeView keeps its AirPlay stream, so the mix plays on. If
      // that stream drops, the route change pauses as for any lost speaker.
      let wasHomeView = isHomeView
      isHomeView = false
      if !wasHomeView {
        // After a car disconnects the only route left is the phone, where audio must
        // not resume. Pause first so exitQuickMix's restore loop can't start sounds there.
        AudioManager.shared.setGlobalPlaybackState(false)

        if AudioManager.shared.singleSound != nil {
          AudioManager.shared.exitSingleSound()
        }

        if AudioManager.shared.isQuickMix {
          AudioManager.shared.exitQuickMix()
        }
      }

      NotificationCenter.default.post(
        name: NSNotification.Name("CarPlayConnectionChanged"),
        object: nil,
        userInfo: ["isConnected": false]
      )
    }

    // MARK: - App Initialization

    /// Prepares the store and sounds. Runs even while the device is locked.
    @MainActor
    private func initializeCarPlayApp() async {
      Logger.carPlay.debug("CarPlay: Checking initialization state...")
      let isProtectedDataAvailable = UIApplication.shared.isProtectedDataAvailable
      Logger.carPlay.debug("CarPlay: Protected data available: \(isProtectedDataAvailable)")

      if !isProtectedDataAvailable {
        Logger.carPlay.debug(
          "CarPlay: Device is locked, but proceeding anyway for CarPlay functionality")
      }

      if !SharedModelContainer.shared.isInitialized {
        Logger.carPlay.debug("CarPlay: Initializing shared model container...")
        SharedModelContainer.shared.initialize()
      }

      if AudioManager.shared.modelContext == nil {
        Logger.carPlay.debug("CarPlay: Setting up manager contexts...")
        let context = SharedModelContainer.shared.mainContext
        AudioManager.shared.setModelContext(context)
        PresetArtworkManager.shared.setModelContext(context)
      }

      Logger.carPlay.debug("CarPlay: Loading sounds...")
      await AudioManager.shared.loadCustomSoundsWhenReady()

      Logger.carPlay.debug("CarPlay: App initialization complete")
    }

    // MARK: - Interface Setup

    @MainActor
    private func setupTabBarInterface() {
      guard let interfaceController = interfaceController else { return }

      homeTemplate = HomeListTemplate.createTemplate()
      presetsTemplate = PresetListTemplate.createTemplate()
      quickMixTemplate =
        isHomeView
        ? QuickMixShelfTemplate.createTemplate() : QuickMixGridTemplate.createTemplate()
      soundsTemplate = SoundsListTemplate.createTemplate()

      guard let homeTemplate = homeTemplate,
        let presetsTemplate = presetsTemplate,
        let quickMixTemplate = quickMixTemplate,
        let soundsTemplate = soundsTemplate
      else {
        Logger.carPlay.error("CarPlay: Failed to create one or more templates")
        return
      }

      setupNowPlayingTemplate()

      let tabBar = CPTabBarTemplate(templates: [
        homeTemplate,
        presetsTemplate,
        soundsTemplate,
        quickMixTemplate,
      ])

      interfaceController.setRootTemplate(
        tabBar, animated: true,
        completion: { success, error in
          if success {
            Logger.carPlay.debug("CarPlay: Successfully set tab bar interface")
          } else {
            Logger.carPlay.error(
              "CarPlay: Failed to set tab bar interface: \(error?.localizedDescription ?? "unknown error", privacy: .public)"
            )
          }
        })
    }

    // MARK: - Template Updates

    func updateHomeTemplate() {
      guard let homeTemplate = homeTemplate else { return }
      Task { @MainActor in
        HomeListTemplate.updateTemplate(homeTemplate)
      }
    }

    func updatePresetsTemplate() {
      guard let presetsTemplate = presetsTemplate else { return }
      PresetListTemplate.updateTemplate(presetsTemplate)
    }

    func updateQuickMixTemplate() {
      if let grid = quickMixTemplate as? CPGridTemplate {
        QuickMixGridTemplate.updateTemplate(grid)
      } else if let shelf = quickMixTemplate as? CPListTemplate {
        QuickMixShelfTemplate.updateTemplate(shelf)
      }
    }

    func updateSoundsTemplate() {
      guard let soundsTemplate = soundsTemplate else { return }
      Task { @MainActor in
        SoundsListTemplate.updateTemplate(soundsTemplate)
      }
    }

    func updateAllTemplates() {
      if switchToCarIfCarAudio() { return }
      updateHomeTemplate()
      updatePresetsTemplate()
      updateQuickMixTemplate()
      updateSoundsTemplate()
    }

    /// Rebuilds the CarPlay interface if needed (for example, after the app becomes active).
    @MainActor
    func reinitializeIfNeeded() {
      guard isConnected, let interfaceController = interfaceController else { return }

      if interfaceController.rootTemplate is CPTabBarTemplate {
        updateAllTemplates()
      } else {
        Logger.carPlay.debug("CarPlay: Root template is not tab bar, reinitializing interface...")

        Task { @MainActor in
          await initializeCarPlayApp()
          setupTabBarInterface()
        }
      }
    }

    // MARK: - Navigation

    /// Opens Now Playing after a car selection starts playback. HomeView opens it
    /// itself then, so this does nothing there.
    func showNowPlayingAfterStarting() {
      guard !isHomeView else { return }
      showNowPlaying()
    }

    /// Opens Now Playing for a selection that started nothing (it was already playing).
    /// HomeView 27.2 answers this push by expanding the Dynamic Island, the closest it
    /// allows (full screen only follows a new playback start).
    @MainActor
    func showNowPlaying() {
      guard let interfaceController,
        interfaceController.topTemplate !== CPNowPlayingTemplate.shared
      else { return }
      interfaceController.pushTemplate(
        CPNowPlayingTemplate.shared, animated: true,
        completion: Self.logFailure(of: "show Now Playing"))
    }

    /// A completion that logs a failed template change. CarPlay raises an exception
    /// when a change fails and no completion was passed.
    nonisolated static func logFailure(of action: String) -> @Sendable (Bool, (any Error)?) -> Void
    {
      { success, error in
        guard !success else { return }
        Logger.carPlay.error(
          "CarPlay: Failed to \(action, privacy: .public): \(error?.localizedDescription ?? "unknown error", privacy: .public)"
        )
      }
    }

    @MainActor
    func showEditInterface() {
      showEditSoundsInterface()
    }

    // MARK: - Observers

    private func observeAudioManagerChanges() {
      globalPlayingObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ AudioManager.shared.isGloballyPlaying }) {
          self?.updateAllTemplates()
        }
      }

      // Tracks the single sound's id so entering, leaving or switching single sound refreshes.
      singleSoundObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ AudioManager.shared.singleSound?.id }) {
          self?.updateHomeTemplate()
          self?.updateSoundsTemplate()
          self?.updateQuickMixTemplate()
          self?.updateNowPlayingButtons()
          self?.refreshOrDismissEditStack()
        }
      }

      NotificationCenter.default.publisher(for: .soundStateChanged)
        .sink { [weak self] _ in
          self?.updateQuickMixTemplate()
        }
        .store(in: &cancellables)

      // Mirrors phone-side changes to each sound's playback state, title, icon and
      // preset-use-only flag, which post no `.soundStateChanged` like CarPlay taps do.
      playbackStateObservation = Task { @MainActor [weak self] in
        for await _ in Observations({
          AudioManager.shared.sounds.map {
            (
              $0.playbackState == .playing, $0.isPresetUseOnly, $0.localizedTitle,
              $0.systemIconName
            )
          }
        }) {
          self?.updateSoundsTemplate()
          self?.updateQuickMixTemplate()
        }
      }

      // Refresh the Quick Mix tab when its membership or order changes on the phone.
      quickMixObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ GlobalSettings.shared.quickMixSoundFileNames }) {
          self?.updateQuickMixTemplate()
        }
      }

      // Sound icons and fallback artwork are drawn in the accent, so re-tint them.
      accentObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ GlobalSettings.shared.customAccentColor }) {
          self?.updateAllTemplates()
          self?.refreshOrDismissEditStack()
        }
      }

      // Swap the Now Playing timer glyph and refresh an open picker when a timer
      // starts or ends. Tracks only `isTimerActive`, not the 1 Hz remainingTime tick.
      timerActiveObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ TimerManager.shared.isTimerActive }) {
          guard let self else { return }
          self.updateNowPlayingButtons()
          if let timerTemplate = self.currentTimerTemplate {
            TimerOptionsTemplate.updateTemplate(timerTemplate)
          }
        }
      }
    }

    private func observePresetManagerChanges() {
      // Tracks the whole preset value so edits to the current preset refresh too.
      currentPresetObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ PresetManager.shared.currentPreset }) {
          self?.updateHomeTemplate()
          self?.updatePresetsTemplate()
          self?.updateNowPlayingButtons()
          self?.refreshOrDismissEditStack()
        }
      }

      presetsObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ PresetManager.shared.presets }) {
          self?.updateHomeTemplate()
          self?.updatePresetsTemplate()
        }
      }

      // Refresh the Home favorites and every star, including phone-side changes.
      starredItemsObservation = Task { @MainActor [weak self] in
        for await _ in Observations({ GlobalSettings.shared.starredItems }) {
          self?.updateHomeTemplate()
          self?.updateNowPlayingButtons()
          self?.refreshOrDismissEditStack()
        }
      }

      // Thumbnail re-caching finishes after the presets-driven rebuild, so refresh again.
      NotificationCenter.default.publisher(for: .presetThumbnailUpdated)
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _ in
          self?.updateHomeTemplate()
          self?.updatePresetsTemplate()
        }
        .store(in: &cancellables)
    }

    // MARK: - CPNowPlayingTemplateObserver

    func nowPlayingTemplateUpNextButtonTapped(_: CPNowPlayingTemplate) {
      // Unused because the template uses custom buttons.
    }

    func nowPlayingTemplateAlbumArtistButtonTapped(_: CPNowPlayingTemplate) {
      // The album line surfaces the running sleep timer ("N Minute Timer").
      // Tapping it opens the timer picker to set, restart, or cancel.
      Task { @MainActor in
        showTimerOptions()
      }
    }
  }

  // MARK: - Notification Names

  extension Notification.Name {
    static let soundStateChanged = Notification.Name("soundStateChanged")
  }

#endif
