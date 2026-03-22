import SwiftUI

enum GalleryTab: String, CaseIterable {
    case library = "Library"
    case manage = "Manage"
}

struct GalleryView: View {
    @ObservedObject var viewModel: GalleryViewModel
    @ObservedObject var tabState: GalleryTabState

    var body: some View {
        VStack(spacing: 0) {
            // Tab picker in a dedicated bar
            HStack {
                Spacer()
                Picker("", selection: $tabState.selectedTab) {
                    ForEach(GalleryTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
                Spacer()
            }
            .padding(.vertical, 8)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            // Tab content
            switch tabState.selectedTab {
            case .library:
                NavigationSplitView {
                    GallerySidebarView(viewModel: viewModel)
                        .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 350)
                } content: {
                    GalleryPreviewView(record: viewModel.selectedRecord, viewModel: viewModel)
                        .navigationSplitViewColumnWidth(min: 400, ideal: 600)
                } detail: {
                    GalleryActionsView(record: viewModel.selectedRecord, viewModel: viewModel)
                        .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
                }
            case .manage:
                ManageView(viewModel: viewModel)
            }
        }
    }
}
