import SwiftUI

struct GeneralSettingsTab: View {
    @Bindable var settings: AppSettings
    let store: ClipboardStore?

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: $settings.launchAtLogin)
            Toggle("Play sound on copy", isOn: $settings.playSoundOnCopy)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("History limit")
                    Spacer()
                    Text("\(settings.historyLimit) items")
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { Double(settings.historyLimit) },
                        set: { settings.historyLimit = Int($0) }
                    ),
                    in: 20 ... 200,
                    step: 5
                )
            }
        }
        .padding(20)
        .onChange(of: settings.historyLimit) { _, newValue in
            store?.historyLimit = newValue
        }
    }
}
