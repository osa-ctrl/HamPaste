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
                            .buttonStyle(.pillSecondary)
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
                    .buttonStyle(.pillPrimary)
                }
            }
            .padding(28)
        }
        .frame(width: 480, height: 440)
        .onAppear { startPollingAccessibilityIfNeeded() }
        .onDisappear { pollTimer?.invalidate() }
    }

    private var pageDots: some View {
        HStack(spacing: HamPasteMetrics.Spacing.sm) {
            ForEach(0 ..< totalPages, id: \.self) { index in
                Capsule()
                    .fill(index == page ? HamPastePalette.leather : HamPastePalette.gold.opacity(0.35))
                    .frame(width: index == page ? 20 : 6, height: 6)
                    .animation(.easeInOut(duration: 0.2), value: page)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case 0: WelcomePage()
        case 1: accessibilityPage
        case 2: hotkeyPage
        default: DonePage()
        }
    }

    private var accessibilityPage: some View {
        VStack(spacing: 12) {
            Mascot.lock.image
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
            Text("Enable Accessibility")
                .font(.title2.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("HamPaste needs Accessibility permission to paste directly into whatever app you were using. It's only used to simulate ⌘V after you pick something from your history.")
                .foregroundStyle(HamPastePalette.leatherText)
                .multilineTextAlignment(.center)

            if accessibilityGranted {
                Label("Permission granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Open System Settings…") { requestAccessibilityPermission() }
                    .buttonStyle(.pillSecondary)
            }
        }
    }

    private var hotkeyPage: some View {
        VStack(spacing: 12) {
            Mascot.keycap.image
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
            Text("Your Shortcut")
                .font(.title2.bold())
                .foregroundStyle(HamPastePalette.espresso)
            Text("Press ⌘⇧V anywhere to bring up your clipboard history. You can change this later in Settings → Shortcuts.")
                .foregroundStyle(HamPastePalette.leatherText)
                .multilineTextAlignment(.center)
            Text("⌘⇧V")
                .font(.system(size: 28, weight: .bold, design: .monospaced))
                .foregroundStyle(HamPastePalette.espresso)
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

/// Onboarding's two emotional bookends (first impression, send-off) get a
/// one-time spring pop-in for the mascot — the accessibility/hotkey pages in
/// between stay static since they're utilitarian, not celebratory. Each is
/// its own view (rather than a computed property on `OnboardingView`) so its
/// `@State` resets — and the animation replays — every time the user pages
/// back to it, not just on first launch.
private struct WelcomePage: View {
    @State private var mascotAppeared = false

    var body: some View {
        VStack(spacing: 12) {
            Mascot.celebrating.image
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
                .scaleEffect(mascotAppeared ? 1 : 0.7)
                .opacity(mascotAppeared ? 1 : 0)
            Text("Welcome to HamPaste")
                .font(.title.bold())
                .tracking(HamPasteMetrics.displayTracking)
                .foregroundStyle(HamPastePalette.espresso)
            Text("Your clipboard history, one hotkey away.")
                .foregroundStyle(HamPastePalette.leatherText)
                .multilineTextAlignment(.center)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                mascotAppeared = true
            }
        }
    }
}

private struct DonePage: View {
    @State private var mascotAppeared = false

    var body: some View {
        VStack(spacing: 12) {
            Mascot.thumbsUp.image
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
                .scaleEffect(mascotAppeared ? 1 : 0.7)
                .opacity(mascotAppeared ? 1 : 0)
            Text("You're all set")
                .font(.title.bold())
                .tracking(HamPasteMetrics.displayTracking)
                .foregroundStyle(HamPastePalette.espresso)
            Text("Copy something to start building your history.")
                .foregroundStyle(HamPastePalette.leatherText)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                mascotAppeared = true
            }
        }
    }
}
