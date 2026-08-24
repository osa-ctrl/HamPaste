import AppKit
import SwiftUI

/// Hosts the first-launch onboarding flow in a plain titled window (not the
/// history panel's borderless style — this one should feel like a normal
/// app window since it needs full keyboard/mouse interaction and a title).
final class OnboardingWindowController: NSWindowController {
    private let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 440),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "Welcome to HamPaste"
        window.isReleasedWhenClosed = false
        // Let the custom gradient background extend under the title bar
        // instead of showing a plain system-gray strip above it.
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true

        super.init(window: window)

        window.contentView = NSHostingView(
            rootView: OnboardingView(onFinish: { [weak self] in self?.finish() })
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func finish() {
        onFinish()
        close()
    }
}
