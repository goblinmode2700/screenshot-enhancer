import Cocoa
import SwiftUI

class GalleryTabState: ObservableObject {
    @Published var selectedTab: GalleryTab = .library
}

class GalleryWindowController {
    private var window: NSWindow?
    private let storageManager: StorageManager
    private let viewModel: GalleryViewModel
    private let tabState = GalleryTabState()

    init(storageManager: StorageManager) {
        self.storageManager = storageManager
        self.viewModel = GalleryViewModel(storageManager: storageManager)
    }

    func showWindow() {
        if let window = window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let galleryView = GalleryView(
            viewModel: viewModel,
            tabState: tabState
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 650),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Screenshot Enhancer"
        window.subtitle = "\(viewModel.records.count) screenshots"
        window.contentView = NSHostingView(rootView: galleryView)
        window.setContentSize(NSSize(width: 1000, height: 650))
        window.minSize = NSSize(width: 800, height: 500)
        window.center()
        window.isReleasedWhenClosed = false

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
    }

    func showManage() {
        tabState.selectedTab = .manage
        showWindow()
    }

    func closeWindow() {
        window?.close()
        window = nil
    }
}
