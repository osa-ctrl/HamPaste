import SwiftUI

struct AboutSettingsTab: View {
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(HamPastePalette.sand)
                    .frame(width: 120, height: 120)
                Mascot.sitting.image
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
            }

            Text("HamPaste")
                .font(.title2.bold())
                .foregroundStyle(HamPastePalette.espresso)

            if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                Text("Version \(version)")
                    .font(.caption)
                    .foregroundStyle(HamPastePalette.leather)
            }

            Text("Your clipboard history, one hotkey away.")
                .font(.callout)
                .foregroundStyle(HamPastePalette.leather)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(HamPastePalette.cream)
    }
}
