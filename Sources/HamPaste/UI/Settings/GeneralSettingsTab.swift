import SwiftUI

struct GeneralSettingsTab: View {
    @Bindable var settings: AppSettings
    let store: ClipboardStore?

    var body: some View {
        Form {
            Section {
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppAppearance.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section {
                Toggle("Launch HamPaste at login", isOn: $settings.launchAtLogin)
                Toggle("Play a sound when something is copied", isOn: $settings.playSoundOnCopy)
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("History limit")
                        Spacer()
                        Text("\(settings.historyLimit) items")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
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
                .padding(.vertical, 4)
            } footer: {
                Text("Pinned items don't count toward this limit — they stick around no matter how much you copy.")
            }
        }
        .formStyle(.grouped)
        .onChange(of: settings.historyLimit) { _, newValue in
            store?.historyLimit = newValue
        }
    }
}
