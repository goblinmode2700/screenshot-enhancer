import Foundation
import AppKit

enum ScreenshotError: Error {
    case cancelled
    case captureFailure(String)
    case directoryCreationFailed(String)
}

class ScreenshotManager {
    /// Returns the directory to save screenshots in.
    /// Uses the configured directory, or falls back to ~/Desktop.
    func getScreenshotDirectory() -> URL {
        let dir = UserDefaults.standard.string(forKey: "screenshotDirectory") ?? ""
        if !dir.isEmpty {
            return URL(fileURLWithPath: dir)
        }
        // Fall back to Desktop
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
    }

    /// Generates a filename matching macOS screenshot convention with timestamp.
    func generateFilename() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' h.mm.ss a"
        let timestamp = formatter.string(from: Date())
        return "Screenshot \(timestamp).png"
    }

    /// Runs `screencapture -i` interactively and calls completion with the result.
    /// Runs on a background thread; completion is called on the background thread.
    func captureInteractive(completion: @escaping (Result<URL, ScreenshotError>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }

            let directory = self.getScreenshotDirectory()

            // Ensure directory exists
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            } catch {
                completion(.failure(.directoryCreationFailed(error.localizedDescription)))
                return
            }

            let filename = self.generateFilename()
            let fileURL = directory.appendingPathComponent(filename)

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", "-x", fileURL.path]

            do {
                try process.run()
            } catch {
                completion(.failure(.captureFailure(error.localizedDescription)))
                return
            }

            process.waitUntilExit()

            if process.terminationStatus == 0 {
                // Verify the file was actually created
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    completion(.success(fileURL))
                } else {
                    completion(.failure(.cancelled))
                }
            } else {
                completion(.failure(.cancelled))
            }
        }
    }
}
