import SwiftUI

@main
struct PawKeysApp: App {
    var body: some Scene {
        WindowGroup { SetupView() }
    }
}

/// The app itself is a setup guide; the keyboard lives in the PawKeys keyboard extension.
struct SetupView: View {
    @State private var test = ""
    private let accent = Color(red: 0.851, green: 0.467, blue: 0.227)

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Try PawKeys Flex here", text: $test, axis: .vertical)
                        .lineLimit(2...5)
                } footer: {
                    Text("Tap the globe key 🌐 on your keyboard to switch to PawKeys Flex.")
                }

                Section("Get started") {
                    step(1, "Open Settings", "Tap the button below. It opens PawKeys Flex in the Settings app.")
                    step(2, "Keyboards → turn on PawKeys Flex Keyboard", "Then turn on Allow Full Access for sounds, Clipboard, stickers and paste.")
                    step(3, "Switch to PawKeys Flex", "In any text box, hold the globe key 🌐 and pick PawKeys Flex Keyboard.")
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    } label: {
                        Label("Open Settings", systemImage: "gearshape")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                }

                Section("Why Full Access?") {
                    Text("Without it, iPhone keyboards can't play sounds, read what you copied (clipboard), or put stickers on the clipboard. PawKeys never sends what you type anywhere.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Settings") {
                    Text("All settings are inside the keyboard: tap the paw 🐾, then Settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("About") {
                    Link("Privacy policy", destination: URL(string: "https://ttmmsplit.in/apps/pawkeys/privacy")!)
                    Link("Help and support", destination: URL(string: "https://ttmmsplit.in/apps/pawkeys/support")!)
                }
            }
            .navigationTitle("PawKeys Flex")
        }
        .tint(accent)
    }

    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(accent))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
