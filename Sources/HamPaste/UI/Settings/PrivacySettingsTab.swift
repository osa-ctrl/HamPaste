import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PrivacySettingsTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                if settings.blacklistedBundleIDs.isEmpty {
                    Text("No apps excluded — HamPaste records copies from everywhere.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(settings.blacklistedBundleIDs, id: \.self) { bundleID in
                        HStack(spacing: 8) {
                            appIcon(for: bundleID)
                            Text(displayName(for: bundleID))
                            Spacer()
                            Button {
                                settings.blacklistedBundleIDs.removeAll { $0 == bundleID }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button {
                    addApp()
                } label: {
                    Label("Add App…", systemImage: "plus")
                }
            } header: {
                Text("Blacklisted apps")
            } footer: {
                Text("Copies made while one of these apps is frontmost are never recorded.")
            }

            Section {
                ForEach(ClipboardItemType.allCases, id: \.self) { type in
                    Toggle(type.displayName, isOn: excludedBinding(for: type))
                }
            } header: {
                Text("Ignored content types")
            } footer: {
                Text("Turn off a type to stop HamPaste from saving it, even from apps you haven't blacklisted.")
            }
        }
        .formStyle(.grouped)
    }

    private func appIcon(for bundleID: String) -> some View {
        let icon: NSImage
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            icon = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            icon = NSWorkspace.shared.icon(for: .application)
        }
        return Image(nsImage: icon)
            .resizable()
            .frame(width: 18, height: 18)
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
