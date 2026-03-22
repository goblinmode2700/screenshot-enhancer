import Foundation

struct ScreenshotRecord: Codable, Identifiable {
    let id: UUID
    let internalFilename: String
    var displayName: String
    let capturedAt: Date
    var tags: [String]
    var symlinkPath: String?
}
