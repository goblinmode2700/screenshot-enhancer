import Foundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

enum MetadataManager {
    static let xmpNamespace = "http://ns.goblinmode2700.com/screenshot-enhancer/1.0/" as CFString
    static let xmpPrefix = "SE" as CFString

    /// Writes a UUID into the PNG file's XMP metadata.
    static func writeMetadata(uuid: UUID, to fileURL: URL) throws {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
            throw MetadataError.cannotOpenSource
        }

        let mutableMeta = CGImageMetadataCreateMutable()

        var nsError: Unmanaged<CFError>?
        let registered = CGImageMetadataRegisterNamespaceForPrefix(
            mutableMeta, xmpNamespace, xmpPrefix, &nsError
        )
        if !registered {
            throw MetadataError.namespaceRegistrationFailed
        }

        CGImageMetadataSetValueWithPath(
            mutableMeta, nil, "SE:managed" as CFString, "true" as CFTypeRef
        )
        CGImageMetadataSetValueWithPath(
            mutableMeta, nil, "SE:uuid" as CFString, uuid.uuidString as CFTypeRef
        )

        let tempURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent("._se_tmp_\(UUID().uuidString).png")

        guard let dest = CGImageDestinationCreateWithURL(
            tempURL as CFURL,
            UTType.png.identifier as CFString,
            CGImageSourceGetCount(source),
            nil
        ) else {
            throw MetadataError.cannotCreateDestination
        }

        let options: [String: Any] = [
            kCGImageDestinationMetadata as String: mutableMeta
        ]

        for i in 0..<CGImageSourceGetCount(source) {
            CGImageDestinationAddImageFromSource(dest, source, i, options as CFDictionary)
        }

        guard CGImageDestinationFinalize(dest) else {
            try? FileManager.default.removeItem(at: tempURL)
            throw MetadataError.finalizeFailed
        }

        _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: tempURL)
    }

    /// Reads the UUID from a PNG file's XMP metadata, or nil if not managed by us.
    static func readUUID(from fileURL: URL) -> UUID? {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
            return nil
        }
        guard let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil) else {
            return nil
        }

        // Try to find SE:uuid tag
        guard let tag = CGImageMetadataCopyTagWithPath(metadata, nil, "SE:uuid" as CFString) else {
            return nil
        }
        guard let value = CGImageMetadataTagCopyValue(tag) as? String else {
            return nil
        }
        return UUID(uuidString: value)
    }

    /// Returns true if the file has our XMP metadata.
    static func isManaged(fileURL: URL) -> Bool {
        return readUUID(from: fileURL) != nil
    }
}

enum MetadataError: Error, LocalizedError {
    case cannotOpenSource
    case namespaceRegistrationFailed
    case cannotCreateDestination
    case finalizeFailed

    var errorDescription: String? {
        switch self {
        case .cannotOpenSource: return "Cannot open image file"
        case .namespaceRegistrationFailed: return "Failed to register XMP namespace"
        case .cannotCreateDestination: return "Cannot create image destination"
        case .finalizeFailed: return "Failed to write image metadata"
        }
    }
}
