import SwiftUI

struct GalleryPreviewView: View {
    let record: ScreenshotRecord?
    @ObservedObject var viewModel: GalleryViewModel
    @State private var showDeleteConfirmation = false

    var body: some View {
        if let record = record, let image = viewModel.fullImage(for: record) {
            ScrollView([.horizontal, .vertical]) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(16)
                    .contextMenu {
                        screenshotContextMenu(record: record)
                    }
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .alert("Delete Screenshot?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    viewModel.delete(record: record)
                }
            } message: {
                Text("This will permanently delete \"\(record.displayName)\". This cannot be undone.")
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 48))
                    .foregroundColor(.secondary.opacity(0.5))
                Text("Select a screenshot to preview")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    @ViewBuilder
    private func screenshotContextMenu(record: ScreenshotRecord) -> some View {
        Button {
            viewModel.copyToClipboard(record: record)
        } label: {
            Label("Copy Image", systemImage: "doc.on.clipboard")
        }

        Button {
            let path = record.symlinkPath ?? viewModel.storageManager.internalFileURL(for: record).path
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(path, forType: .string)
        } label: {
            Label("Copy File Path", systemImage: "link")
        }

        Divider()

        Button {
            viewModel.openInPreview(record: record)
        } label: {
            Label("Open in Preview", systemImage: "eye")
        }

        Button {
            // Open with... uses NSWorkspace
            let url = viewModel.storageManager.internalFileURL(for: record)
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowedContentTypes = [.application]
            panel.prompt = "Open With"
            panel.message = "Choose an application to open this screenshot"
            if panel.runModal() == .OK, let appURL = panel.url {
                NSWorkspace.shared.open(
                    [url],
                    withApplicationAt: appURL,
                    configuration: NSWorkspace.OpenConfiguration()
                )
            }
        } label: {
            Label("Open With…", systemImage: "arrow.up.forward.app")
        }

        Divider()

        Button {
            viewModel.revealInFinder(record: record)
        } label: {
            Label("Reveal in Finder", systemImage: "folder")
        }

        Button {
            // Share via NSSharingServicePicker
            let url = viewModel.storageManager.internalFileURL(for: record)
            if let image = NSImage(contentsOf: url) {
                let picker = NSSharingServicePicker(items: [image])
                // Show from the mouse location
                if let window = NSApp.keyWindow, let contentView = window.contentView {
                    let mouseLocation = contentView.convert(window.mouseLocationOutsideOfEventStream, from: nil)
                    picker.show(relativeTo: NSRect(origin: mouseLocation, size: .zero), of: contentView, preferredEdge: .minY)
                }
            }
        } label: {
            Label("Share…", systemImage: "square.and.arrow.up")
        }

        Divider()

        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Move to Trash", systemImage: "trash")
        }
    }
}
