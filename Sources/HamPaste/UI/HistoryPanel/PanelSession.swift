import Observation

/// Shared state between `HistoryPanelController` and the SwiftUI content it
/// hosts.
///
/// The panel used to get a brand-new `NSHostingView` on every open, purely so
/// that `onAppear` would fire and reload history — the panel window is only
/// ordered in and out, so its content view never leaves the hierarchy and
/// would otherwise have loaded once and gone stale. Rebuilding the whole
/// SwiftUI tree (glass material and all) on the exact frame the open animation
/// starts is what made the panel hitch as it slid up.
///
/// Bumping `openToken` instead gives the view the same "we just opened" signal
/// for a single integer's worth of work, so the hosting view can be built once
/// and kept.
@Observable
final class PanelSession {
    private(set) var openToken = 0

    func markOpened() {
        openToken += 1
    }
}
