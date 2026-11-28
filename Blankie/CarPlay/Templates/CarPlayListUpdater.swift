//
//  CarPlayListUpdater.swift
//  Blankie
//
//  Created by Cody Bromley on 11/28/26.
//

#if CARPLAY_ENABLED && canImport(CarPlay)

  import CarPlay
  import UIKit

  /// One list row as plain values. Handlers resolve their target by id when tapped,
  /// so a row kept across refreshes never acts on stale state.
  @MainActor
  struct CarPlayRow {
    let id: String
    var text: String
    var detailText: String? = nil
    /// Changes whenever the image does. The image itself renders only when it changes.
    var imageKey: String? = nil
    var image: () -> UIImage? = { nil }
    /// The row's item is live and playing. Selecting it opens Now Playing.
    var isPlaying = false
    var isPlayable = false
    var isEnabled = true
    var accessoryType: CPListItemAccessoryType = .none
    var handler: (@MainActor (@escaping () -> Void) -> Void)? = nil
  }

  @MainActor
  struct CarPlaySection {
    var header: String? = nil
    var headerSubtitle: String? = nil
    var indexTitle: String? = nil
    var rows: [CarPlayRow] = []
    /// An item the template builds and updates itself (a tile shelf), keyed so a
    /// different one rebuilds the section.
    var customItem: (id: String, item: any CPListTemplateItem)? = nil
  }

  /// Applies sections to one list template. When the row ids, headers and order are
  /// unchanged it updates the existing items in place, which HomeView sends as small
  /// per-row reloads. Otherwise it rebuilds the sections.
  @MainActor
  final class CarPlayListUpdater {
    private struct Shown {
      let item: CPListItem
      var row: CarPlayRow
    }

    private var shape: [String] = []
    private var shown: [String: Shown] = [:]

    func apply(_ sections: [CarPlaySection], to template: CPListTemplate) {
      let newShape = sections.map { section in
        let ids = section.rows.map(\.id) + [section.customItem?.id].compactMap { $0 }
        return [section.header ?? "", section.headerSubtitle ?? "", section.indexTitle ?? ""]
          .joined(separator: "|") + "#" + ids.joined(separator: ",")
      }

      if newShape == shape {
        for row in sections.flatMap(\.rows) {
          guard var entry = shown[row.id] else { continue }
          update(entry.item, from: entry.row, to: row)
          entry.row = row
          shown[row.id] = entry
        }
        return
      }

      shape = newShape
      shown = [:]
      let built = sections.map { section -> CPListSection in
        var items: [any CPListTemplateItem] = section.rows.map { row in
          let item = makeItem(row)
          shown[row.id] = Shown(item: item, row: row)
          return item
        }
        if let custom = section.customItem { items.append(custom.item) }
        if section.headerSubtitle != nil {
          return CPListSection(
            items: items, header: section.header ?? "", headerSubtitle: section.headerSubtitle,
            headerImage: nil, headerButton: nil, sectionIndexTitle: section.indexTitle)
        }
        return CPListSection(
          items: items, header: section.header, sectionIndexTitle: section.indexTitle)
      }
      template.updateSections(built)
    }

    private func makeItem(_ row: CarPlayRow) -> CPListItem {
      let item = CPListItem(text: row.text, detailText: row.detailText, image: row.image())
      item.playingIndicatorLocation = .leading
      item.isPlaying = row.isPlaying
      item.isEnabled = row.isEnabled
      item.accessoryType = row.accessoryType
      if row.isPlayable {
        item.playbackConfiguration = CarPlayArtwork.playbackConfiguration(
          alreadyPlaying: row.isPlaying)
      }
      if let handler = row.handler {
        item.handler = { _, completion in
          Task { @MainActor in handler(completion) }
        }
      }
      return item
    }

    private func update(_ item: CPListItem, from old: CarPlayRow, to new: CarPlayRow) {
      if old.text != new.text { item.setText(new.text) }
      if old.detailText != new.detailText { item.setDetailText(new.detailText) }
      if old.imageKey != new.imageKey { item.setImage(new.image()) }
      if old.isPlaying != new.isPlaying {
        item.isPlaying = new.isPlaying
        if new.isPlayable {
          item.playbackConfiguration = CarPlayArtwork.playbackConfiguration(
            alreadyPlaying: new.isPlaying)
        }
      }
      if old.isEnabled != new.isEnabled { item.isEnabled = new.isEnabled }
      if old.accessoryType != new.accessoryType { item.accessoryType = new.accessoryType }
    }
  }

#endif
