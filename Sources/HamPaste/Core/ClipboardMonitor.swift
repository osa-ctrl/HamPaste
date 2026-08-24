import AppKit
import Foundation

/// Polls `NSPasteboard.general.changeCount` on a timer — macOS has no
/// push-based notification for pasteboard changes, so polling is the
/// standard approach (Raycast, Paste, Maccy all do this).
final class ClipboardMonitor {
    private let pasteboard: NSPasteboard
    private let pollInterval: TimeInterval
    private let privacyFilter: () -> PrivacyFilter
    private let excludedTypes: () -> Set<ClipboardItemType>
    private let onCapture: (ClipboardItem) -> Void
    private var lastChangeCount: Int
    private var timer: Timer?

    init(
        pasteboard: NSPasteboard = .general,
        pollInterval: TimeInterval = 0.4,
        privacyFilter: @escaping () -> PrivacyFilter,
        excludedTypes: @escaping () -> Set<ClipboardItemType> = { [] },
        onCapture: @escaping (ClipboardItem) -> Void
    ) {
        self.pasteboard = pasteboard
        self.pollInterval = pollInterval
        self.privacyFilter = privacyFilter
        self.excludedTypes = excludedTypes
        self.onCapture = onCapture
        self.lastChangeCount = pasteboard.changeCount
    }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.pollOnce()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func pollOnce() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount

        let sourceAppBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard privacyFilter().shouldRecord(pasteboard: pasteboard, sourceAppBundleID: sourceAppBundleID) else {
            return
        }
        guard let item = Self.makeItem(from: pasteboard, sourceAppBundleID: sourceAppBundleID) else {
            return
        }
        guard !excludedTypes().contains(item.type) else { return }
        onCapture(item)
    }

    private static func makeItem(from pasteboard: NSPasteboard, sourceAppBundleID: String?) -> ClipboardItem? {
        if let fileURLs = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], let fileURL = fileURLs.first {
            let bookmark = (try? fileURL.bookmarkData()) ?? Data(fileURL.path.utf8)
            return ClipboardItem(
                type: .file,
                content: bookmark,
                previewText: fileURL.lastPathComponent,
                sourceAppBundleID: sourceAppBundleID
            )
        }

        if let image = pasteboard.data(forType: .tiff) ?? pasteboard.data(forType: .png) {
            return ClipboardItem(
                type: .image,
                content: image,
                previewText: "Image",
                sourceAppBundleID: sourceAppBundleID
            )
        }

        if let urlString = pasteboard.string(forType: .URL),
           let url = URL(string: urlString), url.scheme != nil, url.host != nil {
            return ClipboardItem(
                type: .url,
                content: Data(urlString.utf8),
                previewText: urlString,
                sourceAppBundleID: sourceAppBundleID
            )
        }

        if let rtf = pasteboard.data(forType: .rtf) {
            let preview = pasteboard.string(forType: .string) ?? ""
            return ClipboardItem(
                type: .richText,
                content: rtf,
                previewText: String(preview.prefix(200)),
                sourceAppBundleID: sourceAppBundleID
            )
        }

        if let text = pasteboard.string(forType: .string), !text.isEmpty {
            return ClipboardItem(
                type: .text,
                content: Data(text.utf8),
                previewText: String(text.prefix(200)),
                sourceAppBundleID: sourceAppBundleID
            )
        }

        return nil
    }
}
