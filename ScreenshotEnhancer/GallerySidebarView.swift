import SwiftUI

struct GallerySidebarView: View {
    @ObservedObject var viewModel: GalleryViewModel

    var body: some View {
        if viewModel.records.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 36))
                    .foregroundColor(.secondary)
                Text("No screenshots yet")
                    .font(.headline)
                    .foregroundColor(.secondary)
                Text("Take a screenshot with ⌘⇧4\nand it will appear here.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search screenshots…", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                    if !viewModel.searchText.isEmpty {
                        Button(action: { viewModel.searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(nsColor: .controlBackgroundColor))

                Divider()

                if !viewModel.searchText.isEmpty {
                    HStack {
                        Text("\(viewModel.filteredRecords.count) of \(viewModel.records.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                }

            List(viewModel.filteredRecords, selection: $viewModel.selectedID) { record in
                GalleryRowView(record: record, viewModel: viewModel)
                    .tag(record.id)
                    .contextMenu {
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
                            viewModel.revealInFinder(record: record)
                        } label: {
                            Label("Reveal in Finder", systemImage: "folder")
                        }

                        Divider()

                        Button(role: .destructive) {
                            viewModel.delete(record: record)
                        } label: {
                            Label("Move to Trash", systemImage: "trash")
                        }
                    }
            }
            .listStyle(.sidebar)
            } // end VStack
        }
    }
}

struct GalleryRowView: View {
    let record: ScreenshotRecord
    @ObservedObject var viewModel: GalleryViewModel

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack(spacing: 10) {
            // Thumbnail
            Group {
                if let thumb = viewModel.thumbnail(for: record) {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.1))
                        .overlay(
                            Image(systemName: "photo")
                                .foregroundColor(.secondary)
                        )
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 4))

            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(record.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)

                Text(Self.dateFormatter.string(from: record.capturedAt))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                if !record.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(record.tags.prefix(3), id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 9))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color.accentColor.opacity(0.15))
                                )
                        }
                        if record.tags.count > 3 {
                            Text("+\(record.tags.count - 3)")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
