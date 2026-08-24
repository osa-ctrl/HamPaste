import KeyboardShortcuts
import SwiftUI

struct ShortcutsSettingsTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                LabeledContent("Toggle history panel") {
                    KeyboardShortcuts.Recorder(for: .togglePanel)
                }
            } footer: {
                Text("Press this anywhere to bring up your clipboard history.")
            }

            Section {
                Toggle("Enable ⌘1–⌘9 quick paste", isOn: $settings.numberHotkeysEnabled)
            } footer: {
                Text("When enabled, ⌘1 through ⌘9 paste the corresponding slot from the history ribbon directly, without opening the panel.")
            }
        }
        .formStyle(.grouped)
    }
}
