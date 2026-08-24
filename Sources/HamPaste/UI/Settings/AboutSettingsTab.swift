import SwiftUI

struct AboutSettingsTab: View {
    var body: some View {
        VStack(spacing: 12) {
            Mascot.badge.image
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)

            Text("HamPaste")
                .font(.title2.bold())
                .tracking(HamPasteMetrics.displayTracking)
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
        .padding(40)
        .frame(maxWidth: .infinity)
        .background(HamPastePalette.cream)
    }
}
