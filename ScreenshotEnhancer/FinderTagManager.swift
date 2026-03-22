import Foundation

enum FinderTagManager {
    /// Reads Finder tags from a file URL. Resolves symlinks first.
    static func getTags(for url: URL) -> [String] {
        let resolved = url.resolvingSymlinksInPath()
        do {
            let values = try resolved.resourceValues(forKeys: [.tagNamesKey])
            return values.tagNames ?? []
        } catch {
            print("Failed to read tags for \(resolved.path): \(error)")
            return []
        }
    }

    /// Sets Finder tags on a file URL. Resolves symlinks first.
    static func setTags(_ tags: [String], for url: URL) throws {
        let resolved = url.resolvingSymlinksInPath() as NSURL
        try resolved.setResourceValue(tags, forKey: .tagNamesKey)
    }
}
