import KeyboardShortcuts
import SwiftUI

struct ShortcutsSettingsTab: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            LabeledContent("Toggle history panel:") {
                KeyboardShortcuts.Recorder(for: .togglePanel)
            }

            Toggle("Enable ⌘1–⌘9 quick paste", isOn: $settings.numberHotkeysEnabled)

            Text("When enabled, ⌘1 through ⌘9 paste the corresponding slot from the history ribbon directly, without opening the panel.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
    }
}
