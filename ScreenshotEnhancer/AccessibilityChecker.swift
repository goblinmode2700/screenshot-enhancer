import Cocoa
import ApplicationServices

enum AccessibilityChecker {
    /// Returns true if the app has Accessibility permission.
    static var hasPermission: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts the system to show the Accessibility permission dialog.
    static func requestPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// Opens System Settings directly to Privacy & Security > Accessibility.
    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    /// Opens System Settings directly to Privacy & Security > Screen Recording.
    static func openScreenRecordingSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }

    /// Checks if Screen Recording permission has been granted.
    /// Uses a lightweight test: tries to get window list info which requires screen recording.
    static var hasScreenRecordingPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Requests Screen Recording permission via the system prompt.
    static func requestScreenRecordingPermission() {
        CGRequestScreenCaptureAccess()
    }
}
