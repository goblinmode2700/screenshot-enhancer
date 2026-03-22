import SwiftUI

struct SettingsView: View {
    @AppStorage("isEnabled") private var isEnabled = true
    @AppStorage("showToast") private var showToast = true
    @AppStorage("toastDuration") private var toastDuration = 8.0

    var body: some View {
        Form {
            Section {
                Toggle("Enable Screenshot Enhancer", isOn: $isEnabled)
                    .toggleStyle(.switch)

                Text(isEnabled
                    ? "⌘⇧4 is intercepted by Screenshot Enhancer"
                    : "⌘⇧4 uses default macOS behavior"
                )
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Section {
                Toggle("Show toast after capture", isOn: $showToast)
                    .toggleStyle(.switch)
                    .disabled(!isEnabled)

                HStack {
                    Text("Toast duration")
                    Spacer()
                    Text("\(toastDuration, specifier: "%.0f")s")
                        .foregroundColor(.secondary)
                        .frame(width: 30)
                    Slider(value: $toastDuration, in: 2...10, step: 1)
                        .frame(width: 150)
                }
                .disabled(!isEnabled || !showToast)
            }

            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Toast Actions")
                        .font(.headline)
                    Text("Click the buttons in the toast, or use these while the toast is visible:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack {
                        KeyboardShortcutLabel(label: "Copy to clipboard", keys: ["Click Copy"])
                    }
                    HStack {
                        KeyboardShortcutLabel(label: "Reveal in Finder", keys: ["Click Reveal"])
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380, height: 280)
        .onChange(of: isEnabled) { newValue in
            if let appDelegate = NSApp.delegate as? AppDelegate {
                appDelegate.setupHotkeyManagerIfNeeded()
                appDelegate.rebuildMenu()
            }
        }
    }
}

struct KeyboardShortcutLabel: View {
    let label: String
    let keys: [String]

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
            Spacer()
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 11, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.secondary.opacity(0.15))
                    )
            }
        }
    }
}
