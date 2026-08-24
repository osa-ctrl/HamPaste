import ApplicationServices
import AppKit
import SwiftUI

/// Four-page first-launch flow: welcome, Accessibility permission (needed
/// for auto-paste's CGEvent-simulated ⌘V), the default hotkey, done.
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var page = 0
    @State private var accessibilityGranted = AXIsProcessTrusted()
    @State private var pollTimer: Timer?

    private let totalPages = 4

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            content
            Spacer()

            HStack {
                if page > 0 {
                    Button("Back") { page -= 1 }
                }
                Spacer()
                Button(page == totalPages - 1 ? "Get Started" : "Continue") {
                    if page == totalPages - 1 {
                        onFinish()
                    } else {
                        page += 1
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480, height: 420)
        .onAppear { startPollingAccessibilityIfNeeded() }
        .onDisappear { pollTimer?.invalidate() }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case 0: welcomePage
        case 1: accessibilityPage
        case 2: hotkeyPage
        default: donePage
        }
    }

    private var welcomePage: some View {
        VStack(spacing: 12) {
            Mascot.celebrating.image
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
            Text("Welcome to HamPaste").font(.title.bold())
            Text("Your clipboard history, one hotkey away.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var accessibilityPage: some View {
        VStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").font(.system(size: 48))
            Text("Enable Accessibility").font(.title2.bold())
            Text("HamPaste needs Accessibility permission to paste directly into whatever app you were using. It's only used to simulate ⌘V after you pick something from your history.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if accessibilityGranted {
                Label("Permission granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Open System Settings…") { requestAccessibilityPermission() }
            }
        }
    }

    private var hotkeyPage: some View {
        VStack(spacing: 12) {
            Image(systemName: "keyboard").font(.system(size: 48))
            Text("Your Shortcut").font(.title2.bold())
            Text("Press ⌘⇧V anywhere to bring up your clipboard history. You can change this later in Settings → Shortcuts.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text("⌘⇧V").font(.system(size: 28, weight: .bold, design: .monospaced))
        }
    }

    private var donePage: some View {
        VStack(spacing: 12) {
            Mascot.thumbsUp.image
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
            Text("You're all set").font(.title.bold())
            Text("Copy something to start building your history.")
                .foregroundStyle(.secondary)
        }
    }

    /// `AXIsProcessTrusted()` alone never registers the app in System
    /// Settings → Accessibility — it only reads current status. Calling
    /// *WithOptions* with the prompt flag is what actually adds HamPaste to
    /// that list (unchecked) and shows the native system prompt, which has
    /// its own "Open System Settings" button.
    private func requestAccessibilityPermission() {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
    }

    private func startPollingAccessibilityIfNeeded() {
        guard !accessibilityGranted else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            guard AXIsProcessTrusted() else { return }
            accessibilityGranted = true
            pollTimer?.invalidate()
        }
    }
}
