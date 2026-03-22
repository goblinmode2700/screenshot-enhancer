import Foundation
import AppKit
import Combine

class GalleryViewModel: ObservableObject {
    @Published var records: [ScreenshotRecord] = []
    @Published var selectedID: UUID?
    @Published var searchText: String = ""
    @Published var pendingStragglers: [URL] = []
    @Published var isImportingStragglers = false
    @Published var importProgress: Double = 0

    let storageManager: StorageManager
    private var cancellable: AnyCancellable?
    private let thumbnailCache = NSCache<NSURL, NSImage>()

    init(storageManager: StorageManager) {
        self.storageManager = storageManager
        thumbnailCache.countLimit = 200

        // Bind to storage manager's records
        cancellable = storageManager.$records
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newRecords in
                self?.records = newRecords.sorted { $0.capturedAt > $1.capturedAt }
            }
    }

    var selectedRecord: ScreenshotRecord? {
        guard let id = selectedID else { return nil }
        return filteredRecords.first { $0.id == id } ?? records.first { $0.id == id }
    }

    var filteredRecords: [ScreenshotRecord] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return records }

        return records.filter { record in
            // Match display name
            if record.displayName.lowercased().contains(query) { return true }
            // Match tags
            if record.tags.contains(where: { $0.lowercased().contains(query) }) { return true }
            // Match date (rough)
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            if formatter.string(from: record.capturedAt).lowercased().contains(query) { return true }
            return false
        }
    }

    // MARK: - Thumbnails

    func thumbnail(for record: ScreenshotRecord) -> NSImage? {
        let fileURL = storageManager.internalFileURL(for: record) as NSURL

        if let cached = thumbnailCache.object(forKey: fileURL) {
            return cached
        }

        // Load on background, caller should handle async update
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let image = NSImage(contentsOf: fileURL as URL) else { return }

            // Create a thumbnail-sized version
            let thumbSize = NSSize(width: 96, height: 96)
            let thumb = NSImage(size: thumbSize)
            thumb.lockFocus()
            let aspect = image.size.width / image.size.height
            let drawRect: NSRect
            if aspect > 1 {
                let h = thumbSize.width / aspect
                drawRect = NSRect(x: 0, y: (thumbSize.height - h) / 2, width: thumbSize.width, height: h)
            } else {
                let w = thumbSize.height * aspect
                drawRect = NSRect(x: (thumbSize.width - w) / 2, y: 0, width: w, height: thumbSize.height)
            }
            image.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            thumb.unlockFocus()

            self?.thumbnailCache.setObject(thumb, forKey: fileURL)

            DispatchQueue.main.async {
                // Trigger a UI refresh
                self?.objectWillChange.send()
            }
        }

        return nil
    }

    func fullImage(for record: ScreenshotRecord) -> NSImage? {
        let fileURL = storageManager.internalFileURL(for: record)
        return NSImage(contentsOf: fileURL)
    }

    // MARK: - Actions

    func rename(record: ScreenshotRecord, to newName: String) {
        do {
            try storageManager.rename(recordID: record.id, to: newName)
        } catch {
            print("Rename failed: \(error)")
        }
    }

    func setTags(record: ScreenshotRecord, tags: [String]) {
        do {
            try storageManager.setTags(recordID: record.id, tags: tags)
        } catch {
            print("Set tags failed: \(error)")
        }
    }

    func delete(record: ScreenshotRecord) {
        do {
            try storageManager.delete(recordID: record.id)
            if selectedID == record.id {
                selectedID = nil
            }
        } catch {
            print("Delete failed: \(error)")
        }
    }

    func openInPreview(record: ScreenshotRecord) {
        let url = storageManager.internalFileURL(for: record)
        NSWorkspace.shared.open(url)
    }

    func revealInFinder(record: ScreenshotRecord) {
        if let symlinkPath = record.symlinkPath {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: symlinkPath)])
        } else {
            let url = storageManager.internalFileURL(for: record)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func removeSymlink(record: ScreenshotRecord) {
        do {
            try storageManager.removeSymlink(recordID: record.id)
        } catch {
            print("Remove symlink failed: \(error)")
        }
    }

    func createSymlink(record: ScreenshotRecord) {
        do {
            try storageManager.createSymlink(recordID: record.id, in: symlinkDirectory)
        } catch {
            print("Create symlink failed: \(error)")
        }
    }

    private var symlinkDirectory: URL {
        let stored = UserDefaults.standard.string(forKey: "screenshotDirectory") ?? ""
        if !stored.isEmpty { return URL(fileURLWithPath: stored) }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
    }

    func copyToClipboard(record: ScreenshotRecord) {
        let url = storageManager.internalFileURL(for: record)
        ClipboardManager.copyImage(from: url)
    }

    // MARK: - Bulk Symlink Operations

    func bulkRemoveSymlinks(for recordIDs: Set<UUID>) {
        storageManager.removeSymlinks(for: recordIDs)
    }

    func bulkCreateSymlinks(for recordIDs: Set<UUID>) {
        storageManager.createSymlinks(for: recordIDs, in: symlinkDirectory)
    }

    // MARK: - Stragglers

    func scanForStragglers() {
        let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let stragglers = self.storageManager.findStragglers(in: desktopURL)
            DispatchQueue.main.async {
                self.pendingStragglers = stragglers
            }
        }
    }

    func importStragglers(_ urls: [URL], keepSymlinks: Bool = false) {
        guard !urls.isEmpty else { return }
        isImportingStragglers = true
        importProgress = 0

        let symlinkDir = symlinkDirectory

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            for (index, url) in urls.enumerated() {
                do {
                    _ = try self?.storageManager.importStraggler(
                        at: url,
                        symlinkDirectory: symlinkDir,
                        createSymlink: keepSymlinks
                    )
                } catch {
                    print("Failed to import straggler \(url.lastPathComponent): \(error)")
                }

                DispatchQueue.main.async {
                    self?.importProgress = Double(index + 1) / Double(urls.count)
                }
            }

            DispatchQueue.main.async {
                self?.isImportingStragglers = false
                self?.pendingStragglers = []
                self?.importProgress = 0
            }
        }
    }
}
