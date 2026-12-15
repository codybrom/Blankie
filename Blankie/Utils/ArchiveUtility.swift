//
//  ArchiveUtility.swift
//  Blankie
//
//  Created by Cody Bromley on 6/26/25.
//

import Foundation
import ZIPFoundation
import os

/// ZIP archive utility using ZIPFoundation
nonisolated struct ArchiveUtility {

  enum ArchiveError: Error {
    case limitExceeded
  }

  // Caps for untrusted .blankie archives. Custom sounds have no size limit, so output
  // is capped relative to the archive's size on disk: exports store entries
  // uncompressed and stay near 1x, while a zip bomb inflates far past it.
  private static let maxEntryCount = 512
  private static let maxExpansionRatio: Int64 = 10
  // Room for small, compressible archives (a manifest and artwork).
  private static let minOutputAllowance: Int64 = 64 << 20

  static func extract(from archiveURL: URL, to destinationURL: URL) throws {
    try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true)

    let archive = try Archive(url: archiveURL, accessMode: .read)
    let archiveBytes =
      (try FileManager.default.attributesOfItem(atPath: archiveURL.path)[.size] as? Int64) ?? 0
    let maxOutputBytes = max(archiveBytes * maxExpansionRatio, minOutputAllowance)

    // .blankie archives are untrusted shared input. Resolve each entry path and
    // confirm it stays inside the extraction directory so a crafted entry like
    // "../../foo" can't write outside it (zip-slip).
    let root = destinationURL.standardizedFileURL
    let rootPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"

    var entryCount = 0
    var totalBytes: Int64 = 0

    for entry in archive {
      entryCount += 1
      guard entryCount <= maxEntryCount else {
        throw ArchiveError.limitExceeded
      }
      // A symlink could redirect later entries' writes outside the destination.
      guard entry.type != .symlink else { continue }
      // appending(path:directoryHint:) skips filesystem access. appendingPathComponent
      // canonicalizes the base (/var to /private/var), which breaks the `rootPrefix` check.
      let path = root.appending(path: entry.path, directoryHint: .inferFromPath)
        .standardizedFileURL
      guard path.path.hasPrefix(rootPrefix) else {
        Logger.app.error(
          "ArchiveUtility: Skipping archive entry escaping destination: \(entry.path)"
        )
        continue
      }
      if entry.type == .directory {
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
      } else {
        let parent = path.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        // Count decompressed bytes as they're written: header-declared sizes
        // can lie, so the zip-bomb cap is enforced on actual output.
        FileManager.default.createFile(atPath: path.path, contents: nil)
        let handle = try FileHandle(forWritingTo: path)
        defer { try? handle.close() }
        _ = try archive.extract(entry) { data in
          totalBytes += Int64(data.count)
          guard totalBytes <= maxOutputBytes else {
            throw ArchiveError.limitExceeded
          }
          try handle.write(contentsOf: data)
        }
      }
    }
  }

  static func create(from sourceURL: URL, to archiveURL: URL) throws {
    Logger.app.debug(
      "ArchiveUtility: Creating archive from \(sourceURL.path) to \(archiveURL.path)")

    try removeExistingArchive(at: archiveURL)

    Logger.app.debug("ArchiveUtility: Creating new archive...")
    let archive = try Archive(url: archiveURL, accessMode: .create)
    Logger.app.debug("ArchiveUtility: Archive created successfully")

    let fileCount = try addFilesToArchive(archive, from: sourceURL)

    Logger.app.debug("ArchiveUtility: Archive creation completed with \(fileCount) files")
  }

  private static func removeExistingArchive(at archiveURL: URL) throws {
    if FileManager.default.fileExists(atPath: archiveURL.path) {
      try FileManager.default.removeItem(at: archiveURL)
      Logger.app.debug("ArchiveUtility: Removed existing archive")
    }
  }

  private static func addFilesToArchive(_ archive: Archive, from sourceURL: URL) throws -> Int {
    let fileManager = FileManager.default
    guard
      let enumerator = fileManager.enumerator(
        at: sourceURL, includingPropertiesForKeys: [.isDirectoryKey])
    else {
      throw NSError(
        domain: "ArchiveUtility", code: 3,
        userInfo: [NSLocalizedDescriptionKey: "Cannot enumerate source directory"])
    }

    Logger.app.debug("ArchiveUtility: Starting to enumerate files...")
    var fileCount = 0

    for case let fileURL as URL in enumerator {
      let relativePath = fileURL.path.replacingOccurrences(of: sourceURL.path + "/", with: "")

      if relativePath.isEmpty {
        continue
      }

      Logger.app.debug("ArchiveUtility: Processing \(relativePath)")

      var isDirectory: ObjCBool = false
      fileManager.fileExists(atPath: fileURL.path, isDirectory: &isDirectory)

      if isDirectory.boolValue {
        try addDirectoryEntry(to: archive, relativePath: relativePath)
      } else {
        try addFileEntry(to: archive, fileURL: fileURL, relativePath: relativePath)
        fileCount += 1
      }
    }

    return fileCount
  }

  private static func addDirectoryEntry(to archive: Archive, relativePath: String) throws {
    try archive.addEntry(
      with: relativePath + "/",
      type: .directory,
      uncompressedSize: Int64(0),
      compressionMethod: .none
    ) { _, _ in return Data() }
    Logger.app.debug("ArchiveUtility: Added directory: \(relativePath)/")
  }

  private static func addFileEntry(to archive: Archive, fileURL: URL, relativePath: String) throws {
    // Get file size without loading into memory
    let fileAttributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
    let fileSize = fileAttributes[.size] as? Int64 ?? 0

    try archive.addEntry(
      with: relativePath,
      type: .file,
      uncompressedSize: fileSize,
      compressionMethod: .none
    ) { position, size in
      // Stream file data in chunks
      let fileHandle = try FileHandle(forReadingFrom: fileURL)
      defer { try? fileHandle.close() }

      try fileHandle.seek(toOffset: UInt64(position))
      let data = fileHandle.readData(ofLength: size)
      return data
    }
    Logger.app.debug("ArchiveUtility: Added file: \(relativePath) (\(fileSize) bytes)")
  }
}
