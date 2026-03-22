import SwiftUI

struct ManageView: View {
    @ObservedObject var viewModel: GalleryViewModel
    @AppStorage("createSymlinks") private var createSymlinks = true
    @AppStorage("screenshotDirectory") private var screenshotDirectory = ""

    @State private var selectedIDs: Set<UUID> = []
    @State private var selectedStragglers: Set<URL> = []
    @State private var keepStragglerSymlinks = false

    private var symlinkedRecords: [ScreenshotRecord] {
        viewModel.records.filter { $0.symlinkPath != nil }
    }

    private var internalOnlyRecords: [ScreenshotRecord] {
        viewModel.records.filter { $0.symlinkPath == nil }
    }

    private var selectedSymlinked: Set<UUID> {
        selectedIDs.filter { id in viewModel.records.first { $0.id == id }?.symlinkPath != nil }
    }

    private var selectedInternalOnly: Set<UUID> {
        selectedIDs.filter { id in viewModel.records.first { $0.id == id }?.symlinkPath == nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Stats Banner
            statsBanner
                .padding(16)

            Divider()

            // MARK: - Straggler Import
            stragglerSection
                .padding(16)

            Divider()

            // MARK: - Settings Row
            settingsRow
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            Divider()

            // MARK: - Bulk Actions Bar
            bulkActionsBar
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

            Divider()

            // MARK: - Screenshot Table
            screenshotTable
        }
        .onChange(of: viewModel.records.count) { _ in
            let validIDs = Set(viewModel.records.map(\.id))
            selectedIDs = selectedIDs.intersection(validIDs)
        }
    }

    // MARK: - Stats Banner

    private var statsBanner: some View {
        HStack(spacing: 0) {
            statCard(
                count: viewModel.records.count,
                label: "Total",
                color: .primary
            )
            Divider().frame(height: 36)
            statCard(
                count: symlinkedRecords.count,
                label: "Symlinked",
                color: .accentColor
            )
            Divider().frame(height: 36)
            statCard(
                count: internalOnlyRecords.count,
                label: "Internal only",
                color: .secondary
            )
        }
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }

    private func statCard(count: Int, label: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.title2.weight(.semibold).monospacedDigit())
                .foregroundColor(color)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Straggler Import

    private var stragglerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Straggler Import", systemImage: "photo.stack")
                    .font(.headline)

                Spacer()

                if viewModel.isImportingStragglers {
                    ProgressView(value: viewModel.importProgress)
                        .frame(width: 120)
                    Text("\(Int(viewModel.importProgress * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                } else {
                    Button("Scan Desktop") {
                        viewModel.scanForStragglers()
                    }
                    .controlSize(.small)
                }
            }

            if !viewModel.pendingStragglers.isEmpty && !viewModel.isImportingStragglers {
                stragglerResults
            } else if viewModel.pendingStragglers.isEmpty && !viewModel.isImportingStragglers {
                Text("Scan your Desktop for unmanaged screenshots to import them into Screenshot Enhancer.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var stragglerResults: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Found \(viewModel.pendingStragglers.count) unmanaged screenshot\(viewModel.pendingStragglers.count == 1 ? "" : "s").")
                .font(.callout)
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(viewModel.pendingStragglers, id: \.self) { url in
                        stragglerChip(url: url)
                    }
                }
            }
            .frame(maxHeight: 32)

            HStack(spacing: 12) {
                Toggle("Keep symlinks on Desktop", isOn: $keepStragglerSymlinks)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))

                Spacer()

                Button("Select All") {
                    selectedStragglers = Set(viewModel.pendingStragglers)
                }
                .controlSize(.mini)

                Button("Import \(selectedStragglers.count)") {
                    viewModel.importStragglers(Array(selectedStragglers), keepSymlinks: keepStragglerSymlinks)
                    selectedStragglers.removeAll()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(selectedStragglers.isEmpty)
            }
        }
        .onAppear {
            selectedStragglers = Set(viewModel.pendingStragglers)
        }
        .onChange(of: viewModel.pendingStragglers) { newValue in
            selectedStragglers = Set(newValue)
        }
    }

    private func stragglerChip(url: URL) -> some View {
        let isSelected = selectedStragglers.contains(url)
        return Button {
            if isSelected {
                selectedStragglers.remove(url)
            } else {
                selectedStragglers.insert(url)
            }
        } label: {
            Text(url.lastPathComponent)
                .font(.system(size: 11))
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.1))
                )
                .foregroundColor(isSelected ? .accentColor : .secondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Settings Row

    private var settingsRow: some View {
        HStack(spacing: 16) {
            Toggle("Create symlinks for new captures", isOn: $createSymlinks)
                .toggleStyle(.switch)

            Divider().frame(height: 20)

            HStack(spacing: 6) {
                Text("Directory:")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Text(screenshotDirectory.isEmpty ? "Desktop" : abbreviatePath(screenshotDirectory))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                Button("Choose...") {
                    chooseDirectory()
                }
                .controlSize(.mini)
                if !screenshotDirectory.isEmpty {
                    Button("Reset") {
                        screenshotDirectory = ""
                    }
                    .controlSize(.mini)
                    .foregroundColor(.secondary)
                }
            }
            .disabled(!createSymlinks)
            .opacity(createSymlinks ? 1 : 0.5)
        }
    }

    // MARK: - Bulk Actions Bar

    private var bulkActionsBar: some View {
        HStack(spacing: 8) {
            // Selection controls
            Button(selectedIDs.count == viewModel.records.count ? "Deselect All" : "Select All") {
                if selectedIDs.count == viewModel.records.count {
                    selectedIDs.removeAll()
                } else {
                    selectedIDs = Set(viewModel.records.map(\.id))
                }
            }
            .controlSize(.small)

            if !selectedIDs.isEmpty {
                Text("\(selectedIDs.count) selected")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Bulk actions
            if !selectedInternalOnly.isEmpty {
                Button("Create Symlinks (\(selectedInternalOnly.count))") {
                    viewModel.bulkCreateSymlinks(for: selectedInternalOnly)
                    selectedIDs.removeAll()
                }
                .controlSize(.small)
            }

            if !selectedSymlinked.isEmpty {
                Button("Remove Symlinks (\(selectedSymlinked.count))") {
                    viewModel.bulkRemoveSymlinks(for: selectedSymlinked)
                    selectedIDs.removeAll()
                }
                .controlSize(.small)
                .foregroundColor(.red)
            }
        }
    }

    // MARK: - Screenshot Table

    private var screenshotTable: some View {
        List {
            ForEach(viewModel.records) { record in
                HStack(spacing: 10) {
                    Toggle(isOn: Binding(
                        get: { selectedIDs.contains(record.id) },
                        set: { checked in
                            if checked {
                                selectedIDs.insert(record.id)
                            } else {
                                selectedIDs.remove(record.id)
                            }
                        }
                    )) {
                        EmptyView()
                    }
                    .toggleStyle(.checkbox)
                    .labelsHidden()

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
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                )
                        }
                    }
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 3))

                    // Name
                    Text(record.displayName)
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Symlink status
                    if let path = record.symlinkPath {
                        HStack(spacing: 4) {
                            Image(systemName: "link")
                                .font(.system(size: 10))
                                .foregroundColor(.accentColor)
                            Text(abbreviatePath(path))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .frame(maxWidth: 300, alignment: .leading)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            Text("Internal only")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: 300, alignment: .leading)
                    }

                    // Per-row action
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
                .padding(.vertical, 2)
            }
        }
        .listStyle(.inset)
    }

    // MARK: - Helpers

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.message = "Choose where to save symlinks"

        if panel.runModal() == .OK, let url = panel.url {
            screenshotDirectory = url.path
        }
    }

    private func abbreviatePath(_ path: String) -> String {
        if let home = ProcessInfo.processInfo.environment["HOME"], path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
