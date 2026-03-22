import Cocoa
import SwiftUI

/// A non-activating floating panel for the screenshot toast.
class ToastPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        self.isMovableByWindowBackground = false
        self.animationBehavior = .utilityWindow
    }
}

class ToastManager {
    private var panel: ToastPanel?
    private var dismissTimer: Timer?
    private var currentFileURL: URL?
    private let storageManager: StorageManager

    init(storageManager: StorageManager) {
        self.storageManager = storageManager
    }

    func showToast(for fileURL: URL, duration: TimeInterval) {
        dismissExistingToast()

        // Resolve symlink to load the actual image
        let resolvedURL = fileURL.resolvingSymlinksInPath()
        guard let image = NSImage(contentsOf: resolvedURL) else { return }
        guard let screen = NSScreen.main else { return }

        currentFileURL = fileURL

        let toastWidth: CGFloat = 380
        let toastHeight: CGFloat = 280
        let padding: CGFloat = 16

        let x = screen.visibleFrame.maxX - toastWidth - padding
        let y = screen.visibleFrame.minY + padding

        let panel = ToastPanel(contentRect: NSRect(x: x, y: y, width: toastWidth, height: toastHeight))

        let toastView = ToastView(
            screenshot: image,
            filename: fileURL.lastPathComponent,
            onCopyToClipboard: { [weak self] in
                ClipboardManager.copyImage(from: resolvedURL)
                self?.dismissWithAnimation()
            },
            onRevealInFinder: { [weak self] in
                let url = self?.currentFileURL ?? fileURL
                NSWorkspace.shared.activateFileViewerSelecting([url])
                self?.dismissWithAnimation()
            },
            onDismiss: { [weak self] in
                self?.dismissWithAnimation()
            },
            onRename: { [weak self] newName in
                self?.renameScreenshot(newName: newName)
            },
            onMoveTo: { [weak self] in
                self?.moveScreenshotWithSavePanel()
            }
        )

        panel.contentView = NSHostingView(rootView: toastView)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        // Fade in
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = 1.0
        }

        self.panel = panel

        // Auto-dismiss timer
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            self?.dismissWithAnimation()
        }
    }

    func dismissWithAnimation() {
        dismissTimer?.invalidate()
        dismissTimer = nil

        guard let panel = panel else { return }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            panel.orderOut(nil)
            self?.panel = nil
        })
    }

    private func moveScreenshotWithSavePanel() {
        guard let currentURL = currentFileURL else { return }

        // Find the record to update through StorageManager
        if let record = storageManager.record(forSymlinkPath: currentURL.path) {
            let savePanel = NSSavePanel()
            savePanel.nameFieldStringValue = currentURL.lastPathComponent
            savePanel.directoryURL = currentURL.deletingLastPathComponent()
            savePanel.canCreateDirectories = true
            savePanel.title = "Save Screenshot As"
            savePanel.prompt = "Save"

            NSApp.activate(ignoringOtherApps: true)

            let response = savePanel.runModal()
            if response == .OK, let destinationURL = savePanel.url {
                let newName = (destinationURL.lastPathComponent as NSString).deletingPathExtension
                do {
                    try storageManager.rename(recordID: record.id, to: newName)
                    currentFileURL = destinationURL
                } catch {
                    print("Failed to move screenshot: \(error)")
                }
            }
        }
        dismissWithAnimation()
    }

    private func renameScreenshot(newName: String) {
        guard let currentURL = currentFileURL else { return }

        if let record = storageManager.record(forSymlinkPath: currentURL.path) {
            do {
                try storageManager.rename(recordID: record.id, to: newName)
                dismissWithAnimation()
            } catch {
                print("Failed to rename screenshot: \(error)")
            }
        }
    }

    private func dismissExistingToast() {
        dismissTimer?.invalidate()
        dismissTimer = nil
        panel?.orderOut(nil)
        panel = nil
        currentFileURL = nil
    }
}
