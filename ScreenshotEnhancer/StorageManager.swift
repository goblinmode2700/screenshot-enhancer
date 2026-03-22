import Foundation
import AppKit

class StorageManager: ObservableObject {
    @Published var records: [ScreenshotRecord] = []

    private let fileManager = FileManager.default
    private let manifestFilename = "manifest.json"

    /// The root app support directory.
    var appSupportURL: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("com.goblinmode2700.screenshot-enhancer")
    }

    /// Where internal screenshot files live.
    var internalStorageURL: URL {
        appSupportURL.appendingPathComponent("screenshots")
    }

    /// Path to the manifest JSON file.
    private var manifestURL: URL {
        appSupportURL.appendingPathComponent(manifestFilename)
    }

    init() {
        ensureDirectoriesExist()
        loadManifest()
    }

    // MARK: - Directory Setup

    private func ensureDirectoriesExist() {
        try? fileManager.createDirectory(at: internalStorageURL, withIntermediateDirectories: true)
    }

    // MARK: - Manifest Persistence

    private func loadManifest() {
        guard fileManager.fileExists(atPath: manifestURL.path) else {
            records = []
            return
        }
        do {
            let data = try Data(contentsOf: manifestURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            records = try decoder.decode([ScreenshotRecord].self, from: data)
        } catch {
            print("Failed to load manifest: \(error)")
            records = []
        }
    }

    private func saveManifest() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(records)
            try data.write(to: manifestURL, options: .atomic)
        } catch {
            print("Failed to save manifest: \(error)")
        }
    }

    // MARK: - Internal File Access

    func internalFileURL(for record: ScreenshotRecord) -> URL {
        internalStorageURL.appendingPathComponent(record.internalFilename)
    }

    // MARK: - Import Captured File

    /// Imports a freshly captured screenshot into internal storage.
    /// - Parameters:
    ///   - fileURL: The path where screencapture wrote the file
    ///   - symlinkDirectory: The directory where the symlink should be placed
    /// - Returns: The created ScreenshotRecord
    @discardableResult
    func importCapturedFile(at fileURL: URL, symlinkDirectory: URL, createSymlink: Bool = true) throws -> ScreenshotRecord {
        let uuid = UUID()
        let ext = fileURL.pathExtension
        let internalFilename = "\(uuid.uuidString).\(ext)"
        let internalURL = internalStorageURL.appendingPathComponent(internalFilename)
        let displayName = (fileURL.lastPathComponent as NSString).deletingPathExtension

        // 1. Write XMP metadata into the file
        try MetadataManager.writeMetadata(uuid: uuid, to: fileURL)

        // 2. Move file to internal storage
        try fileManager.moveItem(at: fileURL, to: internalURL)

        // 3. Optionally create symlink at original location
        var symlinkPath: String? = nil
        if createSymlink {
            let symlinkURL = symlinkDirectory.appendingPathComponent("\(displayName).\(ext)")
            try? fileManager.removeItem(at: symlinkURL) // Remove if exists
            try fileManager.createSymbolicLink(at: symlinkURL, withDestinationURL: internalURL)
            symlinkPath = symlinkURL.path
        }

        // 4. Create record
        let record = ScreenshotRecord(
            id: uuid,
            internalFilename: internalFilename,
            displayName: displayName,
            capturedAt: Date(),
            tags: [],
            symlinkPath: symlinkPath
        )

        // 5. Update manifest
        DispatchQueue.main.async {
            self.records.append(record)
            self.saveManifest()
        }

        return record
    }

    // MARK: - Import Straggler

    /// Imports an existing screenshot (straggler) into internal storage.
    /// - Parameters:
    ///   - fileURL: The straggler file to import
    ///   - symlinkDirectory: Where to place the symlink (if createSymlink is true)
    ///   - createSymlink: If true, leaves a symlink at the original location. If false, file just moves to internal storage (cleans Desktop).
    func importStraggler(at fileURL: URL, symlinkDirectory: URL, createSymlink: Bool = true) throws -> ScreenshotRecord {
        // Read creation date before moving
        let resourceValues = try fileURL.resourceValues(forKeys: [.creationDateKey])
        let creationDate = resourceValues.creationDate ?? Date()

        let uuid = UUID()
        let ext = fileURL.pathExtension
        let internalFilename = "\(uuid.uuidString).\(ext)"
        let internalURL = internalStorageURL.appendingPathComponent(internalFilename)
        let displayName = (fileURL.lastPathComponent as NSString).deletingPathExtension

        // 1. Write XMP metadata
        try MetadataManager.writeMetadata(uuid: uuid, to: fileURL)

        // 2. Move to internal storage
        try fileManager.moveItem(at: fileURL, to: internalURL)

        // 3. Optionally create symlink at original location
        var symlinkPath: String? = nil
        if createSymlink {
            let symlinkURL = fileURL // Same path the file was at
            try fileManager.createSymbolicLink(at: symlinkURL, withDestinationURL: internalURL)
            symlinkPath = symlinkURL.path
        }

        // 4. Create record
        let record = ScreenshotRecord(
            id: uuid,
            internalFilename: internalFilename,
            displayName: displayName,
            capturedAt: creationDate,
            tags: [],
            symlinkPath: symlinkPath
        )

        // 5. Update manifest on main thread
        DispatchQueue.main.async {
            self.records.append(record)
            self.saveManifest()
        }

        return record
    }

    // MARK: - Find Stragglers

    /// Scans a directory for screenshot files not managed by this tool.
    func findStragglers(in directory: URL) -> [URL] {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return contents.filter { url in
            // Must be a PNG file
            guard url.pathExtension.lowercased() == "png" else { return false }

            // Must match screenshot naming pattern
            guard url.lastPathComponent.hasPrefix("Screenshot ") else { return false }

            // Must not be a symlink (symlinks are already managed)
            let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey])
            if values?.isSymbolicLink == true { return false }

            // Must not already have our XMP metadata
            if MetadataManager.isManaged(fileURL: url) { return false }

            return true
        }
    }

    // MARK: - Rename

    func rename(recordID: UUID, to newDisplayName: String) throws {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else {
            throw StorageError.recordNotFound
        }

        let record = records[index]
        let sanitized = newDisplayName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespaces)

        guard !sanitized.isEmpty else { throw StorageError.invalidName }

        let internalURL = internalFileURL(for: record)
        let ext = internalURL.pathExtension

        // Update symlink only if the record has one
        if let oldSymlinkPath = record.symlinkPath {
            try? fileManager.removeItem(atPath: oldSymlinkPath)

            let symlinkDir = URL(fileURLWithPath: oldSymlinkPath).deletingLastPathComponent()
            let newSymlinkURL = symlinkDir.appendingPathComponent("\(sanitized).\(ext)")
            try? fileManager.removeItem(at: newSymlinkURL) // In case it exists
            try fileManager.createSymbolicLink(at: newSymlinkURL, withDestinationURL: internalURL)

            records[index].symlinkPath = newSymlinkURL.path
        }

        records[index].displayName = sanitized
        saveManifest()
    }

    // MARK: - Symlink Management

    /// Removes the symlink for a record, keeping the internal file.
    func removeSymlink(recordID: UUID) throws {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else {
            throw StorageError.recordNotFound
        }

        if let symlinkPath = records[index].symlinkPath {
            try? fileManager.removeItem(atPath: symlinkPath)
        }

        records[index].symlinkPath = nil
        saveManifest()
    }

    /// Creates a symlink for a record that doesn't have one.
    func createSymlink(recordID: UUID, in directory: URL) throws {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else {
            throw StorageError.recordNotFound
        }

        let record = records[index]
        let internalURL = internalFileURL(for: record)
        let ext = internalURL.pathExtension
        let symlinkURL = directory.appendingPathComponent("\(record.displayName).\(ext)")

        // Remove if something already exists at that path
        try? fileManager.removeItem(at: symlinkURL)
        try fileManager.createSymbolicLink(at: symlinkURL, withDestinationURL: internalURL)

        records[index].symlinkPath = symlinkURL.path
        saveManifest()
    }

    /// Removes symlinks for all records except those in the keep set.
    func removeAllSymlinks(except keepIDs: Set<UUID>) {
        for index in records.indices {
            guard records[index].symlinkPath != nil, !keepIDs.contains(records[index].id) else { continue }
            try? fileManager.removeItem(atPath: records[index].symlinkPath!)
            records[index].symlinkPath = nil
        }
        saveManifest()
    }

    /// Removes symlinks for the specified records.
    func removeSymlinks(for recordIDs: Set<UUID>) {
        for index in records.indices {
            guard recordIDs.contains(records[index].id),
                  records[index].symlinkPath != nil else { continue }
            try? fileManager.removeItem(atPath: records[index].symlinkPath!)
            records[index].symlinkPath = nil
        }
        saveManifest()
    }

    /// Creates symlinks for multiple records at once.
    func createSymlinks(for recordIDs: Set<UUID>, in directory: URL) {
        for index in records.indices {
            guard recordIDs.contains(records[index].id), records[index].symlinkPath == nil else { continue }
            let record = records[index]
            let internalURL = internalFileURL(for: record)
            let ext = internalURL.pathExtension
            let symlinkURL = directory.appendingPathComponent("\(record.displayName).\(ext)")
            try? fileManager.removeItem(at: symlinkURL)
            do {
                try fileManager.createSymbolicLink(at: symlinkURL, withDestinationURL: internalURL)
                records[index].symlinkPath = symlinkURL.path
            } catch {
                print("Failed to create symlink for \(record.displayName): \(error)")
            }
        }
        saveManifest()
    }

    // MARK: - Set Tags

    func setTags(recordID: UUID, tags: [String]) throws {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else {
            throw StorageError.recordNotFound
        }

        let internalURL = internalFileURL(for: records[index])
        try FinderTagManager.setTags(tags, for: internalURL)

        records[index].tags = tags
        saveManifest()
    }

    // MARK: - Delete

    func delete(recordID: UUID) throws {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else {
            throw StorageError.recordNotFound
        }

        let record = records[index]

        // Remove symlink
        if let symlinkPath = record.symlinkPath {
            try? fileManager.removeItem(atPath: symlinkPath)
        }

        // Remove internal file
        let internalURL = internalFileURL(for: record)
        try? fileManager.removeItem(at: internalURL)

        // Remove from manifest
        records.remove(at: index)
        saveManifest()
    }

    // MARK: - Lookup

    func record(forSymlinkPath path: String) -> ScreenshotRecord? {
        records.first { $0.symlinkPath == path }
    }

    func record(forID id: UUID) -> ScreenshotRecord? {
        records.first { $0.id == id }
    }
}

enum StorageError: Error, LocalizedError {
    case recordNotFound
    case invalidName

    var errorDescription: String? {
        switch self {
        case .recordNotFound: return "Screenshot record not found"
        case .invalidName: return "Invalid filename"
        }
    }
}
