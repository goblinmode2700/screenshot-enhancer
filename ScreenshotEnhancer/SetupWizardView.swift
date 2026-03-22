import SwiftUI

struct SetupWizardView: View {
    enum WizardState {
        case notRequested
        case waiting
        case granted
    }

    @State private var state: WizardState = .notRequested
    @State private var pollTimer: Timer?
    let onComplete: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "camera.viewfinder")
                .font(.system(size: 56))
                .foregroundColor(.accentColor)

            Text("Screenshot Enhancer")
                .font(.title)
                .fontWeight(.bold)

            switch state {
            case .granted:
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 36))
                        .foregroundColor(.green)
                    Text("Permission granted!")
                        .font(.headline)
                    Text("Restarting…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .onAppear {
                    pollTimer?.invalidate()
                    pollTimer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        onComplete()
                    }
                }

            case .waiting:
                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.2)

                    Text("Waiting for permission…")
                        .font(.headline)

                    Text("Toggle **Screenshot Enhancer** ON in the\nSystem Settings window that just opened.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    Button("I've enabled it — Restart") {
                        onComplete()
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)

                    Button("Open System Settings Again") {
                        AccessibilityChecker.requestPermission()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }

            case .notRequested:
                VStack(spacing: 16) {
                    Text("Screenshot Enhancer needs Accessibility\npermission to intercept ⌘⇧4.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    Button(action: {
                        AccessibilityChecker.requestPermission()
                        state = .waiting
                        startPolling()
                    }) {
                        Text("Grant Permission")
                            .frame(width: 200)
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                }
            }

            Spacer()

            if state != .granted {
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                .font(.caption)
                .padding(.bottom, 16)
            }
        }
        .frame(width: 380, height: 400)
        .onDisappear {
            pollTimer?.invalidate()
        }
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if AXIsProcessTrusted() {
                state = .granted
            }
        }
    }
}
