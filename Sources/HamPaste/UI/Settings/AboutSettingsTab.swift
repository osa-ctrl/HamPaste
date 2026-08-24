import SwiftUI

struct AboutSettingsTab: View {
    var body: some View {
        VStack(spacing: 12) {
            Mascot.sitting.image
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)

            Text("HamPaste")
                .font(.title2.bold())

            if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                Text("Version \(version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Your clipboard history, one hotkey away.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
