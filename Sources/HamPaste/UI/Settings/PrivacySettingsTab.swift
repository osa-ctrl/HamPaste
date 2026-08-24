import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PrivacySettingsTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section("Blacklisted apps") {
                if settings.blacklistedBundleIDs.isEmpty {
                    Text("No apps excluded.").foregroundStyle(.secondary)
                } else {
                    ForEach(settings.blacklistedBundleIDs, id: \.self) { bundleID in
                        HStack {
                            Text(displayName(for: bundleID))
                            Spacer()
                            Button {
                                settings.blacklistedBundleIDs.removeAll { $0 == bundleID }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button("Add App…") { addApp() }
            }

            Section("Ignored content types") {
                ForEach(ClipboardItemType.allCases, id: \.self) { type in
                    Toggle(type.displayName, isOn: excludedBinding(for: type))
                }
            }
        }
        .padding(20)
    }

    private func excludedBinding(for type: ClipboardItemType) -> Binding<Bool> {
        Binding(
            get: { settings.excludedTypes.contains(type) },
            set: { isExcluded in
                if isExcluded {
                    settings.excludedTypes.insert(type)
                } else {
                    settings.excludedTypes.remove(type)
                }
            }
        )
    }

    private func displayName(for bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return bundleID
        }
        return FileManager.default.displayName(atPath: url.path)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url,
              let bundleID = Bundle(url: url)?.bundleIdentifier else { return }

        if !settings.blacklistedBundleIDs.contains(bundleID) {
            settings.blacklistedBundleIDs.append(bundleID)
        }
    }
}

private extension ClipboardItemType {
    var displayName: String {
        switch self {
        case .text: "Plain text"
        case .richText: "Rich text"
        case .image: "Images"
        case .file: "Files"
        case .url: "Links"
        }
    }
}
