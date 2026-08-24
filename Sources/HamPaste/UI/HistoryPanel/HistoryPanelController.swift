import AppKit
import QuartzCore
import SwiftUI

/// Borderless panels return NO from `canBecomeKeyWindow` by default, which
/// both breaks keyboard input (the search field can never focus) and makes
/// AppKit order the panel *beneath* the active app's windows when shown from
/// a non-activated (accessory) app — confirmed via Console: "-[NSWindow
/// makeKeyWindow] called on <NSPanel> which returned NO from
/// -[NSWindow canBecomeKeyWindow]". Overriding it is what lets a
/// non-activating panel behave like Spotlight/Raycast's launcher.
private final class KeyableBorderlessPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Owns the borderless, non-activating history panel: shows it bottom-center
/// on the active screen without stealing focus from whatever app the user
/// was just in, and routes paste selections back through `PasteEngine`.
final class HistoryPanelController {
    private var panel: NSPanel?
    private let store: ClipboardStore
    private let pasteEngine = PasteEngine()
    private var previouslyActiveApp: NSRunningApplication?
    /// Guards the slide-out animation against being restarted mid-flight.
    private var isHiding = false
    /// True while the panel is parked below the screen for an in-flight drag.
    /// The window is still ordered in (so the drag isn't cancelled), so
    /// `isVisible` alone can't tell "on screen" from "hidden under the edge".
    private var isSlidOutForDrag = false
    private var dragEndTimer: Timer?
    private let session = PanelSession()

    init(store: ClipboardStore) {
        self.store = store
    }

    func toggle() {
        if let panel, panel.isVisible, !isSlidOutForDrag {
            dismiss()
        } else {
            show()
        }
    }

    func show() {
        previouslyActiveApp = NSWorkspace.shared.frontmostApplication
        HamPasteLog.paste.info(
            "panel show: captured previouslyActiveApp=\(self.previouslyActiveApp?.bundleIdentifier ?? "nil", privacy: .public)"
        )

        let panel = self.panel ?? makePanel()
        self.panel = panel

        // The panel is only ordered in and out, so its content view never
        // leaves the hierarchy and `onAppear` won't fire again — this is what
        // tells the view to reload history for this open. See `PanelSession`
        // for why it's a token rather than a fresh hosting view.
        session.markOpened()

        // A non-activating panel CAN become key without its owning app being
        // the active one in theory, but in practice that's unstable: the
        // panel would grab key status for an instant and immediately resign
        // it again (confirmed via Console — repeated order/resign cycles
        // every poll), which made the panel look like it never opened at
        // all. Briefly activating here — same pattern Spotlight/Raycast/
        // Alfred use — and restoring focus afterward (see `dismiss()` and
        // `PasteEngine`) fixes that without permanently stealing focus.
        NSApp.activate()

        isHiding = false
        isSlidOutForDrag = false
        panel.alphaValue = 1

        // The panel lives at the bottom edge of the screen, so it enters and
        // leaves along that edge like a drawer: up into view, back down out
        // of it. Entrances get ease-out (arrive fast, settle gently); the
        // matching exit in `hide()` uses ease-in, and both travel the same
        // path so the motion reads as one object rather than two effects.
        let finalOrigin = bottomCenterOrigin(for: panel)
        guard !Self.reduceMotion else {
            panel.setFrameOrigin(finalOrigin)
            panel.makeKeyAndOrderFront(nil)
            return
        }

        panel.setFrameOrigin(Self.offscreenOrigin(from: finalOrigin, panel: panel))
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.28
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(
                NSRect(origin: finalOrigin, size: panel.frame.size),
                display: false
            )
        }
    }

    /// Hides the panel without touching focus — used when something else
    /// (another app the user clicked into) already took over, which is
    /// exactly when `didResignKeyNotification` fires.
    func hide() {
        guard let panel, panel.isVisible else { return }

        guard !Self.reduceMotion else {
            panel.orderOut(nil)
            return
        }

        // `didResignKeyNotification` can fire again while the slide-out is
        // still running (and `select()` hides the panel right before the
        // paste lands), so without this guard the animation restarts from a
        // half-lowered position and the panel appears to stutter downward.
        guard !isHiding else { return }
        isHiding = true

        let origin = panel.frame.origin
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(
                NSRect(
                    origin: Self.offscreenOrigin(from: origin, panel: panel),
                    size: panel.frame.size
                ),
                display: false
            )
        }, completionHandler: { [weak self] in
            panel.orderOut(nil)
            self?.isHiding = false
            self?.isSlidOutForDrag = false
        })
    }

    /// Slides the panel out of the way when a card starts being dragged, so
    /// it stops covering whatever the user is dragging *onto*. The window is
    /// deliberately left ordered-in (just moved off-screen) rather than
    /// ordered out — tearing down the drag source's window mid-session is
    /// what cancels an in-flight drag.
    func slideOutForDrag() {
        guard let panel, panel.isVisible, !isHiding, !isSlidOutForDrag else { return }
        guard !Self.reduceMotion else { return }
        isSlidOutForDrag = true
        HamPasteLog.paste.info("drag started — sliding panel out of the way")

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(
                NSRect(
                    origin: Self.offscreenOrigin(from: panel.frame.origin, panel: panel),
                    size: panel.frame.size
                ),
                display: false
            )
        }

        startWatchingForDragEnd()
    }

    /// Brings the panel back up once the drag finishes.
    ///
    /// A drag runs inside AppKit's own event-tracking loop, so neither a local
    /// nor a global `NSEvent` monitor reliably sees the mouse-up that ends it.
    /// Polling the button state does, and at 60ms the delay before the panel
    /// returns isn't perceptible.
    private func startWatchingForDragEnd() {
        dragEndTimer?.invalidate()
        dragEndTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] timer in
            guard NSEvent.pressedMouseButtons & 0x1 == 0 else { return }
            timer.invalidate()
            self?.dragEndTimer = nil
            self?.finishDrag()
        }
    }

    /// Closes the panel once the drag finishes. Dropping an item is a
    /// completed action, same as clicking a card to paste — so the panel goes
    /// away entirely rather than sliding back up over the app the user just
    /// dropped into.
    private func finishDrag() {
        guard isSlidOutForDrag, let panel else { return }
        isSlidOutForDrag = false

        let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil"
        HamPasteLog.paste.info("drag ended — frontmost app is now \(frontmost, privacy: .public)")

        panel.orderOut(nil)
    }

    private static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// One panel-height below the given origin — far enough that the whole
    /// window, shadow included, clears the bottom of the screen.
    private static func offscreenOrigin(from origin: NSPoint, panel: NSPanel) -> NSPoint {
        NSPoint(x: origin.x, y: origin.y - panel.frame.height - 24)
    }

    /// Hides the panel *and* restores focus to whatever was active before it
    /// opened — used when the user backs out without picking anything
    /// (Escape, clicking the same toggle hotkey again).
    private func dismiss() {
        hide()
        previouslyActiveApp?.activate()
    }

    /// Pastes directly without ever showing the panel — used by the ⌘1-9
    /// quick-paste hotkeys.
    func pasteFromHotkey(_ item: ClipboardItem) {
        pasteEngine.paste(item, restoringFocusTo: NSWorkspace.shared.frontmostApplication)
    }

    private func makePanel() -> NSPanel {
        // Tall enough for the board-tabs row + search field + a card (now
        // with a timestamp/character-count footer) — this is a fixed-size
        // borderless panel, nothing resizes it to fit content automatically,
        // so this constant has to be kept in sync by hand whenever the
        // SwiftUI content's height changes.
        let panel = KeyableBorderlessPanel(
            contentRect: NSRect(x: 0, y: 0, width: 950, height: 315),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = makeHostingView()

        // Dismiss when the user clicks outside the panel (another app's
        // window, or the desktop) — that's exactly when this panel resigns
        // key, now that it can actually become key at all.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            // A drop hands focus to the receiving app, which makes the panel
            // resign key *while the drag is still finishing*. Letting the
            // auto-hide run here would order the drag's source window out
            // from under an in-flight session; `finishDrag()` owns the
            // put-away in that case instead.
            guard self?.isSlidOutForDrag != true else { return }
            self?.hide()
        }

        return panel
    }

    /// Wraps the SwiftUI content in a hosting view that paints nothing of its
    /// own.
    ///
    /// `NSHostingView` inherits `NSView`'s opaque backing, so on a borderless
    /// `.clear`-background panel every part of the window the SwiftUI content
    /// doesn't cover — the margin around the rounded card, and its cut
    /// corners — rendered as a solid dark rectangle instead of showing
    /// through. Clearing the layer's background makes the window actually
    /// transparent where the glass shape isn't.
    private func makeHostingView() -> NSHostingView<HistoryPanelView> {
        let hostingView = NSHostingView(rootView: makeRootView())
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = .clear
        return hostingView
    }

    private func makeRootView() -> HistoryPanelView {
        HistoryPanelView(
            store: store,
            session: session,
            onSelect: { [weak self] item in self?.select(item) },
            onDismiss: { [weak self] in self?.dismiss() },
            onDragStart: { [weak self] in self?.slideOutForDrag() }
        )
    }

    private func bottomCenterOrigin(for panel: NSPanel) -> NSPoint {
        guard let screen = NSScreen.main else { return panel.frame.origin }
        let screenFrame = screen.visibleFrame
        let panelSize = panel.frame.size
        return NSPoint(
            x: screenFrame.midX - panelSize.width / 2,
            y: screenFrame.minY - 6
        )
    }

    private func select(_ item: ClipboardItem) {
        HamPasteLog.paste.info("card tapped: item id=\(item.id.uuidString, privacy: .public)")
        hide()
        pasteEngine.paste(item, restoringFocusTo: previouslyActiveApp)
    }
}
