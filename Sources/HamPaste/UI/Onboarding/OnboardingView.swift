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
        ZStack(alignment: .bottomTrailing) {
            HamPastePalette.backgroundGradient

            // A big, softly faded mascot peeking from the corner — ties the
            // background to the brand instead of a flat system color.
            Mascot.sitting.image
                .resizable()
                .scaledToFit()
                .frame(width: 320, height: 320)
                .opacity(0.12)
                .offset(x: 70, y: 70)

            VStack(spacing: 20) {
                Spacer()
                content
                Spacer()

                pageDots

                HStack {
                    if page > 0 {
                        Button("Back") { page -= 1 }
                            .buttonStyle(.bordered)
                            .tint(HamPastePalette.leather)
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
                    .buttonStyle(.borderedProminent)
                    .tint(HamPastePalette.leather)
                    .controlSize(.large)
                }
            }
            .padding(28)
        }
        .frame(width: 480, height: 440)
        .onAppear { startPollingAccessibilityIfNeeded() }
        .onDisappear { pollTimer?.invalidate() }
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0 ..< totalPages, id: \.self) { index in
                Circle()
                    .fill(index == page ? HamPastePalette.leather : HamPastePalette.gold.opacity(0.4))
                    .frame(width: index == page ? 8 : 6, height: index == page ? 8 : 6)
                    .animation(.easeInOut(duration: 0.2), value: page)
            }
        }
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
            Text("Welcome to HamPaste")
                .font(.title.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("Your clipboard history, one hotkey away.")
                .foregroundStyle(HamPastePalette.leather)
                .multilineTextAlignment(.center)
        }
    }

    private var accessibilityPage: some View {
        VStack(spacing: 12) {
            iconBadge("hand.raised.fill")
            Text("Enable Accessibility")
                .font(.title2.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("HamPaste needs Accessibility permission to paste directly into whatever app you were using. It's only used to simulate ⌘V after you pick something from your history.")
                .foregroundStyle(HamPastePalette.leather)
                .multilineTextAlignment(.center)

            if accessibilityGranted {
                Label("Permission granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Open System Settings…") { requestAccessibilityPermission() }
                    .buttonStyle(.bordered)
                    .tint(HamPastePalette.leather)
            }
        }
    }

    private var hotkeyPage: some View {
        VStack(spacing: 12) {
            iconBadge("keyboard.fill")
            Text("Your Shortcut")
                .font(.title2.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("Press ⌘⇧V anywhere to bring up your clipboard history. You can change this later in Settings → Shortcuts.")
                .foregroundStyle(HamPastePalette.leather)
                .multilineTextAlignment(.center)
            Text("⌘⇧V")
                .font(.system(size: 28, weight: .bold, design: .monospaced))
                .foregroundStyle(HamPastePalette.espresso)
        }
    }

    private var donePage: some View {
        VStack(spacing: 12) {
            Mascot.thumbsUp.image
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
            Text("You're all set")
                .font(.title.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("Copy something to start building your history.")
                .foregroundStyle(HamPastePalette.leather)
        }
    }

    /// Soft circular badge behind an SF Symbol, so pages without mascot
    /// artwork still feel warm instead of a bare system-gray glyph.
    private func iconBadge(_ systemName: String) -> some View {
        ZStack {
            Circle()
                .fill(HamPastePalette.sand)
                .frame(width: 88, height: 88)
            Image(systemName: systemName)
                .font(.system(size: 34))
                .foregroundStyle(HamPastePalette.leather)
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
