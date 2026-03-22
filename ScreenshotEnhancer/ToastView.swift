import SwiftUI

struct ToastView: View {
    let screenshot: NSImage
    let filename: String
    let onCopyToClipboard: () -> Void
    let onRevealInFinder: () -> Void
    let onDismiss: () -> Void
    let onRename: (String) -> Void
    let onMoveTo: () -> Void

    @State private var isRenaming = false
    @State private var renameText = ""

    var body: some View {
        VStack(spacing: 0) {
            // Thumbnail
            Image(nsImage: screenshot)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxHeight: 180)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)

            // Filename or rename field
            if isRenaming {
                HStack(spacing: 6) {
                    TextField("New name", text: $renameText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .onSubmit {
                            if !renameText.trimmingCharacters(in: .whitespaces).isEmpty {
                                onRename(renameText)
                            }
                        }

                    Button(action: {
                        if !renameText.trimmingCharacters(in: .whitespaces).isEmpty {
                            onRename(renameText)
                        }
                    }) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.green)
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        isRenaming = false
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            } else {
                Text(filename)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            Divider()
                .padding(.horizontal, 8)

            // Action buttons
            HStack(spacing: 8) {
                ToastButton(
                    title: "Copy",
                    systemImage: "doc.on.clipboard",
                    action: onCopyToClipboard
                )

                ToastButton(
                    title: "Rename",
                    systemImage: "pencil",
                    action: {
                        // Pre-fill with current name minus extension
                        let name = (filename as NSString).deletingPathExtension
                        renameText = name
                        isRenaming = true
                    }
                )

                ToastButton(
                    title: "Move to…",
                    systemImage: "folder.badge.questionmark",
                    action: onMoveTo
                )

                ToastButton(
                    title: "Dismiss",
                    systemImage: "xmark",
                    action: onDismiss
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(width: 380)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
        )
    }
}

struct ToastButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 16))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovering ? Color.white.opacity(0.1) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
