import SwiftUI

struct GalleryActionsView: View {
    let record: ScreenshotRecord?
    @ObservedObject var viewModel: GalleryViewModel
    @State private var editingName = ""
    @State private var newTag = ""
    @State private var showDeleteConfirmation = false

    var body: some View {
        if let record = record {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Name section — always editable
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Name")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        TextField("Screenshot name", text: $editingName)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 13))
                            .onSubmit {
                                commitRename(record: record)
                            }
                            .onAppear {
                                editingName = record.displayName
                            }
                            .onChange(of: viewModel.selectedID) { _ in
                                if let r = viewModel.selectedRecord {
                                    editingName = r.displayName
                                }
                            }

                        if editingName != record.displayName &&
                            !editingName.trimmingCharacters(in: .whitespaces).isEmpty {
                            HStack(spacing: 8) {
                                Button("Save") {
                                    commitRename(record: record)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)

                                Button("Cancel") {
                                    editingName = record.displayName
                                }
                                .controlSize(.small)
                            }
                        }
                    }

                    Divider()

                    // Directory section
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Directory")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        if let path = record.symlinkPath {
                            let dir = abbreviatePath((path as NSString).deletingLastPathComponent)
                            Text(dir)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        } else {
                            Text("Internal storage only")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }

                    // File path section
                    VStack(alignment: .leading, spacing: 6) {
                        Text("File Path")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        if let path = record.symlinkPath {
                            HStack(alignment: .top) {
                                Text(abbreviatePath(path))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .lineLimit(3)
                                    .textSelection(.enabled)

                                Spacer()

                                Button(action: {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(path, forType: .string)
                                }) {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(.plain)
                                .help("Copy file path")
                            }
                        } else {
                            let internalPath = viewModel.storageManager.internalFileURL(for: record).path
                            HStack(alignment: .top) {
                                Text(abbreviatePath(internalPath))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .lineLimit(3)
                                    .textSelection(.enabled)

                                Spacer()

                                Button(action: {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(internalPath, forType: .string)
                                }) {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(.plain)
                                .help("Copy file path")
                            }
                        }
                    }

                    Divider()

                    // Tags section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Finder Tags")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        // Existing tags
                        FlowLayout(spacing: 4) {
                            ForEach(record.tags, id: \.self) { tag in
                                TagChipView(tag: tag) {
                                    removeTag(tag, from: record)
                                }
                            }
                        }

                        // Add tag field
                        HStack {
                            TextField("Add tag…", text: $newTag)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12))
                                .onSubmit {
                                    addTag(to: record)
                                }
                            Button(action: { addTag(to: record) }) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(.accentColor)
                            }
                            .buttonStyle(.plain)
                            .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }

                    Divider()

                    // Date
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Captured")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        Text(record.capturedAt, style: .date)
                            .font(.system(size: 12))
                        Text(record.capturedAt, style: .time)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    Divider()

                    // Status
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Status")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.green)
                            Text("Tracked")
                                .font(.system(size: 12))
                        }

                        HStack(spacing: 6) {
                            Image(systemName: record.symlinkPath != nil ? "link" : "link.badge.plus")
                                .font(.system(size: 12))
                                .foregroundColor(record.symlinkPath != nil ? .accentColor : .secondary)
                            Text(record.symlinkPath != nil ? "Symlink active" : "No symlink")
                                .font(.system(size: 12))
                                .foregroundColor(record.symlinkPath != nil ? .primary : .secondary)

                            Spacer()

                            if record.symlinkPath != nil {
                                Button("Remove") {
                                    viewModel.removeSymlink(record: record)
                                }
                                .controlSize(.mini)
                                .foregroundColor(.secondary)
                            } else {
                                Button("Create") {
                                    viewModel.createSymlink(record: record)
                                }
                                .controlSize(.mini)
                            }
                        }
                    }

                    Divider()

                    // Actions
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Actions")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        ActionButton(title: "Copy to Clipboard", systemImage: "doc.on.clipboard") {
                            viewModel.copyToClipboard(record: record)
                        }

                        ActionButton(title: "Open in Preview", systemImage: "eye") {
                            viewModel.openInPreview(record: record)
                        }

                        ActionButton(title: "Reveal in Finder", systemImage: "folder") {
                            viewModel.revealInFinder(record: record)
                        }

                        ActionButton(title: "Delete Screenshot", systemImage: "trash", isDestructive: true) {
                            showDeleteConfirmation = true
                        }
                    }
                }
                .padding(16)
            }
            .frame(minWidth: 220, idealWidth: 260)
            .alert("Delete Screenshot?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    viewModel.delete(record: record)
                }
            } message: {
                Text("This will permanently delete \"\(record.displayName)\" and its symlink. This cannot be undone.")
            }
            .onChange(of: viewModel.selectedID) { _ in
                newTag = ""
            }
        } else {
            VStack {
                Text("No selection")
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 220, idealWidth: 260, maxHeight: .infinity)
        }
    }

    private func commitRename(record: ScreenshotRecord) {
        let trimmed = editingName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && trimmed != record.displayName {
            viewModel.rename(record: record, to: trimmed)
            editingName = trimmed
        }
    }

    private func addTag(to record: ScreenshotRecord) {
        let tag = newTag.trimmingCharacters(in: .whitespaces)
        guard !tag.isEmpty, !record.tags.contains(tag) else { return }
        var tags = record.tags
        tags.append(tag)
        viewModel.setTags(record: record, tags: tags)
        newTag = ""
    }

    private func removeTag(_ tag: String, from record: ScreenshotRecord) {
        var tags = record.tags
        tags.removeAll { $0 == tag }
        viewModel.setTags(record: record, tags: tags)
    }

    private func abbreviatePath(_ path: String) -> String {
        if let home = ProcessInfo.processInfo.environment["HOME"], path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

struct ActionButton: View {
    let title: String
    let systemImage: String
    var isDestructive: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 12))
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovering
                        ? (isDestructive ? Color.red.opacity(0.1) : Color.accentColor.opacity(0.1))
                        : Color.clear)
            )
            .foregroundColor(isDestructive ? .red : .primary)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

struct TagChipView: View {
    let tag: String
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(tag)
                .font(.system(size: 11))
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.accentColor.opacity(0.12))
        )
    }
}

/// A simple wrapping horizontal layout for tags.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            totalHeight = y + rowHeight
        }

        return (CGSize(width: maxWidth, height: totalHeight), positions)
    }
}
