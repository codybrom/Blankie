//
//  MixSoundsPicker.swift
//  Blankie
//
//  Created by Cody Bromley on 10/29/26.
//
//  The + button's checklist of sounds in the unsaved mix. Tapping a sound adds it and
//  tapping it again removes it, right away. A sheet on iOS, and a popover from the toolbar on macOS.
//

import SwiftUI

struct MixSoundsPicker: View {
  private let audioManager = AudioManager.shared
  @Environment(\.dismiss) private var dismiss

  /// Sounds that can join a mix, by title.
  static func candidates(from sounds: [Sound]) -> [Sound] {
    sounds.filter { !$0.isPresetUseOnly }.sortedByLocalizedTitle()
  }

  private var selection: Binding<Set<String>> {
    Binding(
      get: { audioManager.soundsInCurrentMix },
      // The mix keeps at least one sound, so unchecking the last one does nothing.
      set: { if !$0.isEmpty { audioManager.setMixSounds($0) } })
  }

  /// The mix keeps at least one sound, so its last one can't be unchecked.
  private func isLastSound(_ sound: Sound) -> Bool {
    audioManager.soundsInCurrentMix == [sound.fileName]
  }

  /// A mix holds one music sound, so adding another music sound replaces it.
  private func replacesMusic(_ sound: Sound) -> Bool {
    guard sound.isMusic else { return false }
    let mix = audioManager.soundsInCurrentMix
    return !mix.contains(sound.fileName)
      && audioManager.sounds.contains { $0.isMusic && mix.contains($0.fileName) }
  }

  var body: some View {
    #if os(iOS) || os(visionOS)
      NavigationStack {
        List(Self.candidates(from: audioManager.sounds), id: \.fileName) { sound in
          checklistRow(sound)
        }
        .navigationTitle("Sounds")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          // Each tap applies, so there's nothing to confirm. A leading Close, like Timer.
          ToolbarItem(placement: .topBarLeading) {
            Button {
              dismiss()
            } label: {
              Image(systemName: "xmark")
            }
            .tint(Color.primary)
            .accessibilityLabel(Text("Close"))
          }
        }
      }
      .presentationDetents([.medium, .large])
    #else
      List(Self.candidates(from: audioManager.sounds), id: \.fileName) { sound in
        Toggle(
          isOn: Binding(
            get: { selection.wrappedValue.contains(sound.fileName) },
            set: { isOn in
              var fileNames = selection.wrappedValue
              if isOn {
                fileNames.insert(sound.fileName)
              } else {
                fileNames.remove(sound.fileName)
              }
              selection.wrappedValue = fileNames
            })
        ) {
          row(sound)
        }
        .toggleStyle(.checkbox)
        .disabled(isLastSound(sound))
      }
      .frame(width: 280, height: 380)
    #endif
  }

  #if os(iOS) || os(visionOS)
    /// A checklist row drawn by hand, so the last sound can stay checked and dimmed
    /// (a mix keeps at least one), which the list's own selection can't show.
    private func checklistRow(_ sound: Sound) -> some View {
      let inMix = audioManager.soundsInCurrentMix.contains(sound.fileName)
      let replaces = replacesMusic(sound)
      let symbol = inMix ? "checkmark.circle.fill" : "circle"
      return Button {
        var fileNames = selection.wrappedValue
        if inMix { fileNames.remove(sound.fileName) } else { fileNames.insert(sound.fileName) }
        selection.wrappedValue = fileNames
      } label: {
        HStack(spacing: 12) {
          Image(systemName: symbol)
            .font(.title2)
            .foregroundStyle(inMix ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .accessibilityHidden(true)
          row(sound)
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      // Plain, so the row keeps its own colors instead of the button's tint.
      .buttonStyle(.plain)
      .disabled(isLastSound(sound))
      .accessibilityAddTraits(inMix ? .isSelected : [])
      .accessibilityHint(replaces ? Text("Replaces the music that’s playing") : Text(verbatim: ""))
    }
  #endif

  private func row(_ sound: Sound) -> some View {
    Label {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          Text(sound.localizedTitle)
          if sound.isMusic {
            Image(systemName: "music.note")
              .font(.caption)
              .foregroundStyle(.secondary)
              .accessibilityHidden(true)
          }
        }
        if let subtitle = sound.localizedSubtitle {
          Text(subtitle)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    } icon: {
      Image(systemName: sound.systemIconName)
    }
    .foregroundStyle(.primary)
  }
}
