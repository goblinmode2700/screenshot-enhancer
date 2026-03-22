import SwiftUI

@main
struct ScreenshotEnhancerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var hotkeyManager: HotkeyManager?
    private var screenshotManager: ScreenshotManager!
    private var storageManager: StorageManager!
    private var toastManager: ToastManager!
    private var galleryWindowController: GalleryWindowController!
    private var settingsWindow: NSWindow?
    private var setupWindow: NSWindow?

    @AppStorage("isEnabled") private var isEnabled = true
    @AppStorage("showToast") private var showToast = true
    @AppStorage("toastDuration") private var toastDuration = 8.0
    @AppStorage("screenshotDirectory") private var screenshotDirectory = ""
    @AppStorage("createSymlinks") private var createSymlinks = true
    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [
            "isEnabled": true,
            "showToast": true,
            "toastDuration": 8.0,
            "screenshotDirectory": "",
            "createSymlinks": true
        ])

        screenshotManager = ScreenshotManager()
        storageManager = StorageManager()
        toastManager = ToastManager(storageManager: storageManager)
        galleryWindowController = GalleryWindowController(storageManager: storageManager)

        setupStatusItem()

        // Try to start — the event tap itself is the permission check.
        // If it works, we have permission. If not, show the wizard.
        if tryStartHotkey() {
            galleryWindowController.showWindow()
        } else {
            showSetupWizard()
        }
    }

    /// Attempts to create the event tap. Returns true if permission is granted.
    private func tryStartHotkey() -> Bool {
        guard isEnabled else { return true } // If disabled, no tap needed
        hotkeyManager?.stop()
        hotkeyManager = nil

        let manager = HotkeyManager { [weak self] in
            self?.handleScreenshotTrigger()
        }
        let success = manager.start()
        if success {
            hotkeyManager = manager
        }
        return success
    }

    static func relaunchApp() {
        let bundleURL = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: config) { _, _ in
            exit(0)
        }
    }

    private func showSetupWizard() {
        let wizardView = SetupWizardView {
            // Permission granted (detected or user clicked manual restart) — relaunch
            AppDelegate.relaunchApp()
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 360),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Screenshot Enhancer"
        window.contentView = NSHostingView(rootView: wizardView)
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        setupWindow = window
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Screenshot Enhancer")
        }

        rebuildMenu()
    }

    func rebuildMenu() {
        let menu = NSMenu()

        let enableItem = NSMenuItem(title: isEnabled ? "Enabled" : "Disabled", action: #selector(toggleEnabled), keyEquivalent: "")
        enableItem.state = isEnabled ? .on : .off
        menu.addItem(enableItem)

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "Gallery…", action: #selector(openGallery), keyEquivalent: "g"))
        menu.addItem(NSMenuItem(title: "Manage Symlinks…", action: #selector(openManage), keyEquivalent: "m"))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    @objc private func toggleEnabled() {
        isEnabled.toggle()
        rebuildMenu()
        setupHotkeyManagerIfNeeded()
    }

    @objc private func openGallery() {
        galleryWindowController.showWindow()
    }

    @objc private func openManage() {
        galleryWindowController.showManage()
    }

    @objc private func openSettings() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let settingsView = SettingsView()
        let hostingView = NSHostingView(rootView: settingsView)
        hostingView.frame = NSRect(x: 0, y: 0, width: 380, height: 280)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Screenshot Enhancer Settings"
        window.contentView = hostingView
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        settingsWindow = window
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    func setupHotkeyManagerIfNeeded() {
        _ = tryStartHotkey()
    }

    private func getSymlinkDirectory() -> URL {
        if !screenshotDirectory.isEmpty {
            return URL(fileURLWithPath: screenshotDirectory)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
    }

    private func handleScreenshotTrigger() {
        screenshotManager.captureInteractive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let fileURL):
                // Import into managed storage
                do {
                    let symlinkDir = self.getSymlinkDirectory()
                    let record = try self.storageManager.importCapturedFile(at: fileURL, symlinkDirectory: symlinkDir, createSymlink: self.createSymlinks)

                    if self.showToast {
                        let toastURL: URL
                        if let symlinkPath = record.symlinkPath {
                            toastURL = URL(fileURLWithPath: symlinkPath)
                        } else {
                            toastURL = self.storageManager.internalFileURL(for: record)
                        }
                        DispatchQueue.main.async {
                            self.toastManager.showToast(for: toastURL, duration: self.toastDuration)
                        }
                    }
                } catch {
                    print("Failed to import screenshot: \(error)")
                    // Fall back to showing toast with original file
                    if self.showToast {
                        DispatchQueue.main.async {
                            self.toastManager.showToast(for: fileURL, duration: self.toastDuration)
                        }
                    }
                }

            case .failure(let error):
                if case ScreenshotError.cancelled = error {
                    // User cancelled
                } else {
                    print("Screenshot error: \(error)")
                }
            }
        }
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if let window = notification.object as? NSWindow, window === settingsWindow {
            settingsWindow = nil
        }
    }
}
