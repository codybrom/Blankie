//
//  AudioSchemaIntents.swift
//  Blankie
//
//  Created by Cody Bromley on 11/28/26.
//
//  OS 27's audio App Intents schema, so Siri can find and play Blankie's sounds and
//  mixes from plain requests ("Play rain on Blankie"). The Shortcuts intents beside
//  this file still serve OS 26.

#if canImport(MediaIntents)
  import AppIntents
  import MediaIntents
  import os

  // MARK: - Entities

  /// A sound that plays on its own: built-in, imported or a Kaleidoscope. Keyed by
  /// `fileName`, like `SoundEntity`.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEntity(schema: .audio.ambientSound)
  struct AmbientSoundEntity {
    static let defaultQuery = AmbientSoundEntityQuery()

    let id: String
    var title: String

    var displayRepresentation: DisplayRepresentation {
      DisplayRepresentation(title: "\(title)")
    }

    @MainActor
    init(sound: Sound) {
      id = sound.fileName
      title = sound.localizedTitle
    }

    struct AmbientSoundEntityQuery: EntityQuery {
      @MainActor
      func entities(for identifiers: [AmbientSoundEntity.ID]) async throws -> [AmbientSoundEntity] {
        await AppSetup.ensureManagersReadyForIntents()
        return identifiers.compactMap { fileName in
          AudioManager.shared.sound(fileName: fileName).map(AmbientSoundEntity.init)
        }
      }
    }
  }

  /// A preset or All Sounds, as a playlist the user made. Keyed by its `starredItems`
  /// token.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEntity(schema: .audio.playlist)
  struct MixPlaylistEntity {
    static let defaultQuery = MixPlaylistEntityQuery()

    let id: String
    var title: String
    var owner: MixOwner?
    var createdByMe: Bool?
    var curatedForMe: Bool?

    var displayRepresentation: DisplayRepresentation {
      DisplayRepresentation(title: "\(title)")
    }

    init(token: String, title: String) {
      id = token
      self.title = title
      createdByMe = true
    }

    struct MixPlaylistEntityQuery: EntityQuery {
      @MainActor
      func entities(for identifiers: [MixPlaylistEntity.ID]) async throws -> [MixPlaylistEntity] {
        await AppSetup.ensureManagersReadyForIntents()
        return identifiers.compactMap(AudioSchemaCatalog.playlist(token:))
      }
    }
  }

  /// A playlist's owner. Blankie's mixes are the user's own, so it's never set.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @UnionValue
  enum MixOwner {
    case name(String)
  }

  /// What the audio intents act on: a single sound or a mix.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @UnionValue
  enum BlankieAudioItem {
    case ambientSound(AmbientSoundEntity)
    case playlist(MixPlaylistEntity)
  }

  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEnum(schema: .audio.playbackAttributes)
  enum BlankiePlaybackAttributes: String {
    case shuffle
    case `repeat`

    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
      .shuffle: "Shuffle",
      .repeat: "Repeat",
    ]
  }

  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEnum(schema: .audio.affinityState)
  enum BlankieAffinityState: String {
    case like
    case dislike
    case unset

    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
      .like: "Add to Favorites",
      .dislike: "Remove from Favorites",
      .unset: "Remove from Favorites",
    ]
  }

  /// Where to queue audio. Blankie has no queue, so a request always plays now.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEnum(schema: .audio.queueInsertionLocation)
  enum BlankieQueueLocation: String {
    case next
    case tail

    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
      .next: "Play Next",
      .tail: "Play Last",
    ]
  }

  /// The schema's result for preparing playback ahead of time. Blankie starts
  /// instantly, so it never prepares one.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppEntity(schema: .audio.warmupAudioQueueResult)
  struct BlankieWarmupResult {
    static let defaultQuery = BlankieWarmupResultQuery()

    let id: String

    var displayRepresentation: DisplayRepresentation {
      DisplayRepresentation(title: "\(id)")
    }

    struct BlankieWarmupResultQuery: EntityStringQuery {
      func entities(for identifiers: [BlankieWarmupResult.ID]) async throws -> [BlankieWarmupResult]
      {
        identifiers.map(BlankieWarmupResult.init(id:))
      }

      func entities(matching string: String) async throws -> [BlankieWarmupResult] { [] }
    }
  }

  // MARK: - Search

  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  extension AmbientSoundEntity.AmbientSoundEntityQuery: IntentValueQuery {
    @MainActor
    func values(for search: AudioSearch) async throws -> [AmbientSoundEntity] {
      await AppSetup.ensureManagersReadyForIntents()
      let playable = AudioManager.shared.sounds.filter { !$0.isPresetUseOnly }
      switch search.criteria {
      case .searchQuery(let query):
        let matches = playable.filter { $0.localizedTitle.localizedCaseInsensitiveContains(query) }
        Logger.intents.notice(
          "Intents: Siri sound search matched \(matches.count) for \(query, privacy: .private)")
        return matches.map(AmbientSoundEntity.init)
      case .unspecified:
        // Starred sounds, in the user's order.
        return GlobalSettings.shared.starredItems.compactMap { token in
          guard case .single(let fileName) = PlayableItem(token: token) else { return nil }
          return playable.first { $0.fileName == fileName }.map(AmbientSoundEntity.init)
        }
      case .url:
        return []
      @unknown default:
        return []
      }
    }
  }

  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  extension MixPlaylistEntity.MixPlaylistEntityQuery: IntentValueQuery {
    @MainActor
    func values(for search: AudioSearch) async throws -> [MixPlaylistEntity] {
      await AppSetup.ensureManagersReadyForIntents()
      switch search.criteria {
      case .searchQuery(let query):
        let matches = AudioSchemaCatalog.allPlaylists().filter {
          $0.title.localizedCaseInsensitiveContains(query)
        }
        Logger.intents.notice(
          "Intents: Siri mix search matched \(matches.count) for \(query, privacy: .private)")
        return matches
      case .unspecified:
        // Starred mixes in the user's order, then the current one.
        var tokens = GlobalSettings.shared.starredItems
        if let current = AudioManager.shared.currentFavoriteToken, !tokens.contains(current) {
          tokens.append(current)
        }
        return tokens.compactMap(AudioSchemaCatalog.playlist(token:))
      case .url:
        return []
      @unknown default:
        return []
      }
    }
  }

  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @MainActor
  enum AudioSchemaCatalog {
    /// Every mix Siri can start: All Sounds and the named presets. Quick Mix starts
    /// empty from outside the app, so it isn't offered.
    static func allPlaylists() -> [MixPlaylistEntity] {
      PresetManager.shared.presets.compactMap {
        playlist(token: $0.isDefault ? GlobalSettings.allSoundsToken : $0.id.uuidString)
      }
    }

    /// The mix a token names, or nil if it's gone (or names a single sound or Quick Mix).
    static func playlist(token: String) -> MixPlaylistEntity? {
      switch PlayableItem(token: token) {
      case .allSounds:
        return PresetManager.shared.presets.first(where: \.isDefault).map {
          MixPlaylistEntity(token: token, title: $0.displayName)
        }
      case .preset(let id):
        return PresetManager.shared.presets.first { $0.id == id }.map {
          MixPlaylistEntity(token: token, title: $0.displayName)
        }
      case .quickMix, .single, .none:
        return nil
      }
    }

    /// The token to play for an item. A saved request can name a sound that has since
    /// been set to preset use only, and that never plays on its own.
    static func playableToken(for item: BlankieAudioItem) throws -> String {
      if case .ambientSound(let entity) = item,
        let sound = AudioManager.shared.sound(fileName: entity.id), sound.isPresetUseOnly
      {
        throw BlankieIntentError.presetUseOnly(sound.localizedTitle)
      }
      return token(for: item)
    }

    static func token(for item: BlankieAudioItem) -> String {
      switch item {
      case .ambientSound(let sound): PlayableItem.single(fileName: sound.id).token
      case .playlist(let mix): mix.id
      }
    }
  }

  // MARK: - Intents

  /// Plays a sound or mix Siri found. Same rules as the Favorites widget's play.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppIntent(schema: .audio.playAudio)
  struct AudioSchemaPlayIntent: AudioPlaybackIntent {
    var audioEntity: BlankieAudioItem
    var playbackAttributes: Set<BlankiePlaybackAttributes>
    var warmupAudioQueueResult: BlankieWarmupResult?
    var queueLocation: BlankieQueueLocation?

    @MainActor
    func perform() async throws -> some IntentResult {
      await AppSetup.ensureManagersReadyForIntents()
      try await PlayableItemPlayer.play(token: AudioSchemaCatalog.playableToken(for: audioEntity))
      return .result()
    }
  }

  /// "Favorite this" from Siri. Idempotent, unlike the toggle in the app.
  @available(iOS 27.0, macOS 27.0, visionOS 27.0, *)
  @AppIntent(schema: .audio.updateAudioAffinity)
  struct AudioSchemaAffinityIntent {
    var affinityState: BlankieAffinityState
    var target: BlankieAudioItem

    @MainActor
    func perform() async throws -> some IntentResult {
      await AppSetup.ensureManagersReadyForIntents()
      let token = AudioSchemaCatalog.token(for: target)
      let wantsStarred = affinityState == .like
      if GlobalSettings.shared.isStarred(token) != wantsStarred {
        GlobalSettings.shared.toggleStarred(token)
      }
      return .result()
    }
  }
#endif
